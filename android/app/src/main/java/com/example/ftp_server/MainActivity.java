package com.example.ftp_server;

import com.example.ftp_server.config.IpRules;
import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.events.NativeEvents;
import com.example.ftp_server.network.NetworkWatcher;
import com.example.ftp_server.storage.BootConfigStore;
import com.example.ftp_server.storage.DbHelper;
import com.example.ftp_server.storage.ReconnectStore;
import com.example.ftp_server.storage.WidgetConfigStore;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.content.ClipData;

import androidx.core.content.ContextCompat;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.EventChannel;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class MainActivity extends FlutterActivity {
    private static final String METHODS = "ftp_server/methods", EVENTS = "ftp_server/events";
    private static final int PICK_TREE = 8001, PICK_FILES = 8002, PICK_CERT = 8003, REQUEST_LOCAL = 8010, REQUEST_NOTIF = 8011;
    private MethodChannel.Result pending;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        try {
            ScheduleReceiver.restore(this);
        } catch (Exception ignored) {}
        if (ReconnectStore.isEnabled(this) && ReconnectStore.isStoppedByNetworkLoss(this) && !FtpService.isRunning()) {
            NetworkWatcher.startWaiting(this);
        }
    }

    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new EventChannel(engine.getDartExecutor().getBinaryMessenger(), EVENTS).setStreamHandler(new EventChannel.StreamHandler() {
            @Override
            public void onListen(Object o, EventChannel.EventSink sink) {
                NativeEvents.attach(sink);
                Map<String, Object> s = FtpService.snapshot();
                s.put("type", "snapshot");
                NativeEvents.send(s);
            }

            @Override
            public void onCancel(Object o) {
                NativeEvents.detach();
            }
        });
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), METHODS).setMethodCallHandler((call, result) -> {
            try {
                switch (call.method) {
                    case "startServer": {
                        String config = call.argument("config");
                        if (config == null) throw new IllegalArgumentException("Missing settings");
                        // Validate before attempting a foreground service launch.
                        ServerConfig.parse(config);
                        ReconnectStore.resetFlag(this);
                        NetworkWatcher.stopWaiting();
                        if (ReconnectStore.isEnabled(this)) ReconnectStore.saveConfig(this, config);
                        Intent i = new Intent(this, FtpService.class).setAction(FtpService.ACTION_START).putExtra(FtpService.CONFIG, config);
                        if (BootConfigStore.enabled(this) || BootConfigStore.scheduled(this)) BootConfigStore.save(this, config);
                        ContextCompat.startForegroundService(this, i);
                        result.success(true);
                        break;
                    }
                    case "stopServer": {
                        ReconnectStore.resetFlag(this);
                        NetworkWatcher.stopWaiting();
                        Intent i = new Intent(this, FtpService.class).setAction(FtpService.ACTION_STOP);
                        startService(i);
                        result.success(true);
                        break;
                    }
                    case "snapshot":
                        result.success(FtpService.snapshot());
                        break;
                    case "getIp":
                        result.success(FtpService.ipAddress());
                        break;
                    case "availableIps":
                        result.success(FtpService.availableIpAddresses());
                        break;
                    case "disconnect":
                        FtpService.disconnect(call.argument("id"));
                        result.success(true);
                        break;
                    case "updateShares":
                        FtpService.updateShares(call.argument("shares"));
                        result.success(true);
                        break;
                    case "updateUploadFolder":
                        FtpService.updateUploadFolder(call.argument("folder"));
                        result.success(true);
                        break;
                    case "cancelTransfer":
                        FtpService.cancelTransfer(call.argument("id"));
                        result.success(true);
                        break;
                    case "history": {
                        String table = call.argument("table");
                        Integer limit = call.argument("limit"), offset = call.argument("offset");
                        String search = call.argument("search");
                        String eventType = call.argument("type"), status = call.argument("status");
                        Number from = call.argument("from"), to = call.argument("to");
                        DbHelper db = new DbHelper(this);
                        try {
                            result.success(db.queryFiltered(table, limit == null ? 50 : limit, offset == null ? 0 : offset, search, eventType, status, from == null ? 0 : from.longValue(), to == null ? 0 : to.longValue()).toString());
                        } finally {
                            db.close();
                        }
                        break;
                    }
                    case "clearLogs": {
                        DbHelper db = new DbHelper(this);
                        try {
                            db.clearLogs();
                        } finally {
                            db.close();
                        }
                        result.success(true);
                        break;
                    }
                    case "retention": {
                        Integer days = call.argument("days");
                        DbHelper db = new DbHelper(this);
                        try {
                            db.retention(days == null ? 30 : days);
                        } finally {
                            db.close();
                        }
                        result.success(true);
                        break;
                    }
                    case "validateCidrs": {
                        IpRules.parse(call.argument("rules"));
                        result.success(true);
                        break;
                    }
                    case "checkGrants": {
                        List<String> uris = call.argument("uris");
                        List<Map<String, Object>> shareItems = call.argument("shareItems");
                        Map<String, Boolean> treeByUri = new HashMap<>();
                        if (shareItems != null) {
                            for (Map<String, Object> item : shareItems) {
                                Object u = item.get("uri");
                                if (u != null) treeByUri.put(u.toString(), Boolean.TRUE.equals(item.get("tree")));
                            }
                        }
                        String uploadUri = call.argument("uploadUri");
                        List<String> invalid = new ArrayList<>();
                        if (uris != null) for (String uri : uris) {
                            boolean found = false;
                            for (android.content.UriPermission permission : getContentResolver().getPersistedUriPermissions()) {
                                if (permission.getUri().toString().equals(uri) && permission.isReadPermission()
                                        && (!uri.equals(uploadUri) || permission.isWritePermission())) {
                                    found = true;
                                    break;
                                }
                            }
                            if (found) {
                                try {
                                    Uri parsed = Uri.parse(uri);
                                    boolean isTree = uri.equals(uploadUri) || Boolean.TRUE.equals(treeByUri.get(uri));
                                    androidx.documentfile.provider.DocumentFile doc = isTree
                                            ? androidx.documentfile.provider.DocumentFile.fromTreeUri(this, parsed)
                                            : androidx.documentfile.provider.DocumentFile.fromSingleUri(this, parsed);
                                    if (doc == null || !doc.exists()) found = false;
                                } catch (Exception e) {
                                    found = false;
                                }
                            }
                            if (!found) invalid.add(uri);
                        }
                        result.success(invalid);
                        break;
                    }
                    case "scheduleServer": {
                        String operation = call.argument("operation");
                        Number hour = call.argument("hour"), minute = call.argument("minute");
                        Boolean enabled = call.argument("enabled");
                        String config = call.argument("config");
                        ScheduleReceiver.configure(this, operation, hour.intValue(), minute.intValue(), Boolean.TRUE.equals(enabled));
                        if (Boolean.TRUE.equals(enabled) && "start".equals(operation) && config != null && !config.isEmpty()) {
                            ServerConfig.parse(config);
                            BootConfigStore.save(this, config);
                        }
                        result.success(true);
                        break;
                    }
                    case "bootStart": {
                        Boolean enabled = call.argument("enabled");
                        String config = call.argument("config");
                        BootConfigStore.enable(this, Boolean.TRUE.equals(enabled));
                        if (Boolean.TRUE.equals(enabled) && config != null && !config.isEmpty()) {
                            ServerConfig.parse(config);
                            BootConfigStore.save(this, config);
                        }
                        result.success(true);
                        break;
                    }
                    case "autoReconnect": {
                        boolean enabled = Boolean.TRUE.equals(call.argument("enabled"));
                        ReconnectStore.setEnabled(this, enabled);
                        if (enabled) {
                            String runningConfig = FtpService.currentConfig();
                            if (FtpService.isRunning() && runningConfig != null && !runningConfig.isEmpty()) {
                                ReconnectStore.saveConfig(this, runningConfig);
                            }
                        } else {
                            NetworkWatcher.stopWaiting();
                        }
                        result.success(true);
                        break;
                    }
                    case "notificationsEnabled": {
                        boolean enabled = Boolean.TRUE.equals(call.argument("enabled"));
                        FtpService.setNotificationsEnabled(this, enabled);
                        result.success(true);
                        break;
                    }
                    case "hourlyReminder": {
                        boolean enabled = Boolean.TRUE.equals(call.argument("enabled"));
                        FtpService.setHourlyReminderEnabled(this, enabled);
                        result.success(true);
                        break;
                    }
                    case "syncWidgetConfig": {
                        boolean isPro = Boolean.TRUE.equals(call.argument("isPro"));
                        boolean setupComplete = Boolean.TRUE.equals(call.argument("setupComplete"));
                        boolean hasUploadFolder = Boolean.TRUE.equals(call.argument("hasUploadFolder"));
                        Number portNum = call.argument("port");
                        int port = portNum == null ? 2121 : portNum.intValue();
                        boolean ftps = Boolean.TRUE.equals(call.argument("ftps"));
                        String config = call.argument("config");
                        WidgetConfigStore.save(this, isPro, setupComplete, hasUploadFolder, port, ftps, config);
                        FtpWidgetProvider.updateAll(this);
                        result.success(true);
                        break;
                    }
                    case "pickTree":
                        pick(Intent.ACTION_OPEN_DOCUMENT_TREE, PICK_TREE, result);
                        break;
                    case "pickFiles":
                        pick(Intent.ACTION_OPEN_DOCUMENT, PICK_FILES, result);
                        break;
                    case "pickCertificate":
                        pick(Intent.ACTION_OPEN_DOCUMENT, PICK_CERT, result);
                        break;
                    case "openUploadFolder": {
                        String uriStr = call.argument("uri");
                        if (uriStr == null || uriStr.isEmpty()) throw new IllegalArgumentException("No upload folder selected");
                        Uri treeUri = Uri.parse(uriStr);
                        Uri docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, DocumentsContract.getTreeDocumentId(treeUri));
                        Intent viewIntent = new Intent(Intent.ACTION_VIEW)
                                .setDataAndType(docUri, DocumentsContract.Document.MIME_TYPE_DIR)
                                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                        try {
                            startActivity(viewIntent);
                            result.success(true);
                        } catch (Exception ex) {
                            Intent fallback = new Intent(Intent.ACTION_VIEW)
                                    .setData(docUri)
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                            startActivity(fallback);
                            result.success(true);
                        }
                        break;
                    }
                    case "networkPermission":
                        requestPermission("android.permission.ACCESS_LOCAL_NETWORK", REQUEST_LOCAL, result, 37);
                        break;
                    case "notificationPermission":
                        requestPermission(Manifest.permission.POST_NOTIFICATIONS, REQUEST_NOTIF, result, 33);
                        break;
                    case "permissionStatus": {
                        Map<String, Object> r = new HashMap<>();
                        r.put("network", Build.VERSION.SDK_INT < 37 || checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK") == PackageManager.PERMISSION_GRANTED);
                        r.put("notifications", Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED);
                        r.put("sdkInt", Build.VERSION.SDK_INT);
                        result.success(r);
                        break;
                    }
                    default:
                        result.notImplemented();
                }
            } catch (Exception e) {
                result.error("FTP_ERROR", e.getMessage(), null);
            }
        });
    }

    private void requestPermission(String permission, int code, MethodChannel.Result result, int minSdk) {
        if (Build.VERSION.SDK_INT < minSdk || checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true);
            return;
        }
        if (pending != null) {
            result.error("BUSY", "Another request is in progress", null);
            return;
        }
        pending = result;
        requestPermissions(new String[]{permission}, code);
    }

    private void pick(String action, int code, MethodChannel.Result result) {
        if (pending != null) {
            result.error("BUSY", "Another picker is in progress", null);
            return;
        }
        Intent i = new Intent(action).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION |
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
        if (!action.equals(Intent.ACTION_OPEN_DOCUMENT_TREE)) {
            i.addCategory(Intent.CATEGORY_OPENABLE);
            i.setType(code == PICK_CERT ? "*/*" : "*/*");
            if (code == PICK_FILES) i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        }
        pending = result;
        try {
            startActivityForResult(i, code);
        } catch (Exception e) {
            pending = null;
            result.error("PICKER", e.getMessage(), null);
        }
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] perms, int[] grants) {
        super.onRequestPermissionsResult(code, perms, grants);
        if ((code == REQUEST_LOCAL || code == REQUEST_NOTIF) && pending != null) {
            MethodChannel.Result r = pending;
            pending = null;
            r.success(grants.length > 0 && grants[0] == PackageManager.PERMISSION_GRANTED);
        }
    }

    @Override
    protected void onActivityResult(int request, int resultCode, Intent data) {
        super.onActivityResult(request, resultCode, data);
        if (request != PICK_TREE && request != PICK_FILES && request != PICK_CERT) return;
        MethodChannel.Result r = pending;
        pending = null;
        if (r == null) return;
        if (resultCode != Activity.RESULT_OK || data == null) {
            r.success(new ArrayList<>());
            return;
        }
        try {
            List<Map<String, Object>> items = new ArrayList<>();
            ArrayList<Uri> uris = new ArrayList<>();
            if (data.getData() != null) uris.add(data.getData());
            ClipData clips = data.getClipData();
            if (clips != null) for (int i = 0; i < clips.getItemCount(); i++) {
                Uri u = clips.getItemAt(i).getUri();
                if (!uris.contains(u)) uris.add(u);
            }
            for (Uri uri : uris) {
                int flags = Intent.FLAG_GRANT_READ_URI_PERMISSION;
                if (request != PICK_CERT && (data.getFlags() & Intent.FLAG_GRANT_WRITE_URI_PERMISSION) != 0)
                    flags |= Intent.FLAG_GRANT_WRITE_URI_PERMISSION;
                getContentResolver().takePersistableUriPermission(uri, flags);
                String name = displayName(uri);
                if (name == null || name.isBlank()) name = "Share";
                Map<String, Object> m = new HashMap<>();
                m.put("name", name);
                m.put("uri", uri.toString());
                m.put("tree", request == PICK_TREE);
                items.add(m);
            }
            r.success(items);
        } catch (Exception e) {
            r.error("SAF", e.getMessage(), null);
        }
    }

    private String displayName(Uri uri) {
        try (android.database.Cursor c = getContentResolver().query(uri, new String[]{android.provider.OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (c != null && c.moveToFirst()) return c.getString(0);
        } catch (Exception ignored) {
        }
        try {
            String id = DocumentsContract.getTreeDocumentId(uri).replaceFirst("^.*:", "");
            int idx = id.lastIndexOf('/');
            return idx >= 0 && idx + 1 < id.length() ? id.substring(idx + 1) : id;
        } catch (Exception ignored) {
        }
        return "Shared folder";
    }
}
