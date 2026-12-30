package com.example.ftp_server;

import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.network.NetworkWatcher;
import com.example.ftp_server.storage.ReconnectStore;
import com.example.ftp_server.storage.WidgetConfigStore;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.UriPermission;
import android.content.pm.PackageManager;
import android.os.Build;
import android.view.View;
import android.widget.RemoteViews;
import android.widget.Toast;

import androidx.core.content.ContextCompat;

import java.util.List;
import java.util.Map;

public class FtpWidgetProvider extends AppWidgetProvider {
    public static final String ACTION_TOGGLE = "com.example.ftp_server.WIDGET_TOGGLE";
    public static final String ACTION_COPY = "com.example.ftp_server.WIDGET_COPY";
    public static final String ACTION_UPDATE = "com.example.ftp_server.WIDGET_UPDATE";

    public static void updateAll(Context context) {
        try {
            AppWidgetManager manager = AppWidgetManager.getInstance(context);
            ComponentName cn = new ComponentName(context, FtpWidgetProvider.class);
            int[] ids = manager.getAppWidgetIds(cn);
            if (ids != null && ids.length > 0) {
                for (int id : ids) {
                    updateWidget(context, manager, id);
                }
            }
        } catch (Exception ignored) {
        }
    }

    @Override
    public void onUpdate(Context context, AppWidgetManager appWidgetManager, int[] appWidgetIds) {
        for (int id : appWidgetIds) {
            updateWidget(context, appWidgetManager, id);
        }
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        if (intent == null || intent.getAction() == null) return;
        String action = intent.getAction();
        if (ACTION_TOGGLE.equals(action)) {
            handleToggle(context);
        } else if (ACTION_COPY.equals(action)) {
            handleCopy(context);
        } else if (ACTION_UPDATE.equals(action)) {
            updateAll(context);
        }
    }

    private static void handleToggle(Context context) {
        if (FtpService.isStarting()) {
            return;
        }

        if (FtpService.isRunning()) {
            ReconnectStore.resetFlag(context);
            NetworkWatcher.stopWaiting();
            Intent stop = new Intent(context, FtpService.class).setAction(FtpService.ACTION_STOP);
            context.startService(stop);
            return;
        }

        if (!WidgetConfigStore.isPro(context)) {
            Toast.makeText(context, "Cannot start in free version", Toast.LENGTH_SHORT).show();
            updateAll(context);
            return;
        }

        boolean setupComplete = WidgetConfigStore.isSetupComplete(context);
        boolean hasUploadFolder = WidgetConfigStore.hasUploadFolder(context);
        String configJson = WidgetConfigStore.loadConfig(context);

        if (!setupComplete || !hasUploadFolder || configJson == null || configJson.isEmpty()) {
            String msg = !hasUploadFolder
                    ? "Upload folder is not specified. Complete setup in app."
                    : "Setup is incomplete. Open app to finish setup.";
            Toast.makeText(context, msg, Toast.LENGTH_LONG).show();
            updateAll(context);
            return;
        }

        ServerConfig parsed;
        try {
            parsed = ServerConfig.parse(configJson);
        } catch (Exception e) {
            Toast.makeText(context, "Setup is incomplete. Open app to check settings.", Toast.LENGTH_LONG).show();
            updateAll(context);
            return;
        }

        if (parsed.uploadFolder == null || parsed.uploadFolder.uri == null || parsed.uploadFolder.uri.isEmpty()) {
            Toast.makeText(context, "Upload folder is not specified. Complete setup in app.", Toast.LENGTH_LONG).show();
            updateAll(context);
            return;
        }

        if (!hasPersistedGrant(context, parsed.uploadFolder.uri, true)) {
            Toast.makeText(context, "Upload folder access revoked. Re-select in app.", Toast.LENGTH_LONG).show();
            updateAll(context);
            return;
        }

        if (FtpService.availableIpAddresses().isEmpty()) {
            Toast.makeText(context, "Wi-Fi or Hotspot is not connected", Toast.LENGTH_SHORT).show();
            updateAll(context);
            return;
        }

        if (Build.VERSION.SDK_INT >= 37 &&
                context.checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK") != PackageManager.PERMISSION_GRANTED) {
            Toast.makeText(context, "Open app to grant local network permission", Toast.LENGTH_LONG).show();
            updateAll(context);
            return;
        }

        try {
            ReconnectStore.resetFlag(context);
            NetworkWatcher.stopWaiting();
            if (ReconnectStore.isEnabled(context)) {
                ReconnectStore.saveConfig(context, configJson);
            }
            FtpService.setStarting(true);
            updateAll(context);
            Intent start = new Intent(context, FtpService.class)
                    .setAction(FtpService.ACTION_START)
                    .putExtra(FtpService.CONFIG, configJson);
            ContextCompat.startForegroundService(context, start);
        } catch (Exception e) {
            FtpService.setStarting(false);
            Toast.makeText(context, "Could not start server: " + e.getMessage(), Toast.LENGTH_LONG).show();
            updateAll(context);
        }
    }

    private static boolean hasPersistedGrant(Context context, String uri, boolean writeRequired) {
        try {
            List<UriPermission> perms = context.getContentResolver().getPersistedUriPermissions();
            for (UriPermission p : perms) {
                if (p.getUri().toString().equals(uri) && p.isReadPermission() && (!writeRequired || p.isWritePermission())) {
                    return true;
                }
            }
        } catch (Exception ignored) {
        }
        return false;
    }

    private static void handleCopy(Context context) {
        if (!WidgetConfigStore.isPro(context)) {
            Toast.makeText(context, "Cannot start in free version", Toast.LENGTH_SHORT).show();
            return;
        }
        if (!FtpService.isRunning()) {
            Toast.makeText(context, "Server is not running", Toast.LENGTH_SHORT).show();
            return;
        }
        String address = resolveAddress(context);
        if (address == null) {
            Toast.makeText(context, "Connect to Wi-Fi or Hotspot first", Toast.LENGTH_SHORT).show();
            return;
        }
        ClipboardManager cm = (ClipboardManager) context.getSystemService(Context.CLIPBOARD_SERVICE);
        if (cm != null) {
            cm.setPrimaryClip(ClipData.newPlainText("FTP Server Address", address));
            Toast.makeText(context, "Copied: " + address, Toast.LENGTH_SHORT).show();
        }
    }

    private static String resolveAddress(Context context) {
        Map<String, Object> snap = FtpService.snapshot();
        boolean running = Boolean.TRUE.equals(snap.get("running"));
        String ip = running ? (String) snap.get("ip") : FtpService.ipAddress();
        int port = running && snap.get("port") instanceof Number
                ? ((Number) snap.get("port")).intValue()
                : WidgetConfigStore.port(context);
        if (ip == null || ip.isEmpty() || ip.contains(" ") || "Unavailable".equals(ip)) {
            return null;
        }
        String host = ip.contains(":") ? "[" + ip + "]" : ip;
        return "ftp://" + host + ":" + port;
    }

    private static void updateWidget(Context context, AppWidgetManager manager, int widgetId) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.ftp_widget);

        boolean running = FtpService.isRunning();
        boolean starting = FtpService.isStarting() && !running;
        boolean isPro = WidgetConfigStore.isPro(context);

        views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                running ? R.drawable.widget_bg_running : R.drawable.widget_bg
        );

        views.setViewVisibility(R.id.widget_loading, starting ? View.VISIBLE : View.GONE);
        views.setViewVisibility(R.id.widget_copy_btn, running ? View.VISIBLE : View.GONE);

        String serverLabel = WidgetConfigStore.isFtps(context) ? "FTPS Server" : "FTP & FTPS Server";
        views.setTextViewText(R.id.widget_title, serverLabel);

        if (!isPro) {
            views.setTextViewText(R.id.widget_address, "Cannot start in free version");
        } else if (starting) {
            views.setTextViewText(R.id.widget_address, "Starting server...");
        } else if (running) {
            String address = resolveAddress(context);
            views.setTextViewText(
                    R.id.widget_address,
                    address != null ? address : "Server is running"
            );
        } else {
            views.setTextViewText(R.id.widget_address, "Server is not running. Click to start");
        }

        Intent toggleIntent = new Intent(context, FtpWidgetProvider.class).setAction(ACTION_TOGGLE);
        PendingIntent togglePending = PendingIntent.getBroadcast(
                context, 102, toggleIntent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );
        views.setOnClickPendingIntent(R.id.widget_root, togglePending);

        Intent copyIntent = new Intent(context, FtpWidgetProvider.class).setAction(ACTION_COPY);
        PendingIntent copyPending = PendingIntent.getBroadcast(
                context, 101, copyIntent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );
        views.setOnClickPendingIntent(R.id.widget_copy_btn, copyPending);

        manager.updateAppWidget(widgetId, views);
    }
}
