package com.example.ftp_server;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;

import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.NetworkInterface;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

public final class FtpService extends Service {
    static final String ACTION_START = "com.example.ftp_server.START";
    static final String ACTION_STOP = "com.example.ftp_server.STOP";
    static final String CONFIG = "config";
    private static final String CHANNEL = "ftp_running";
    private static final String STATE_PREF = "ftp_service_state";
    private static volatile FtpService instance;
    private static volatile boolean starting = false;
    private final Handler main = new Handler(Looper.getMainLooper());
    private FtpServer server;
    private DbHelper db;
    private String lastIp = "";
    private final Runnable networkMonitor = new Runnable() {
        @Override
        public void run() {
            if (server != null) {
                String ip = ipAddress();
                if (!ip.equals(lastIp)) {
                    lastIp = ip;
                    server.db.log(DbHelper.LOG_NETWORK_CHANGED, null, null, null, "info", "IP changed");
                    broadcast();
                }
                main.postDelayed(this, 10000);
            }
        }
    };

    static Map<String, Object> stopped() {
        Map<String, Object> m = new HashMap<>();
        m.put("running", false);
        m.put("clients", Collections.emptyList());
        m.put("clientCount", 0);
        m.put("port", 2121);
        m.put("totalUploaded", 0);
        m.put("totalDownloaded", 0);
        m.put("ip", ipAddress());
        m.put("ips", availableIpAddresses());
        m.put("ftps", false);
        return m;
    }

    static boolean isRunning() {
        FtpService i = instance;
        return i != null && i.server != null;
    }

    static boolean isStarting() {
        return starting;
    }

    static void setStarting(boolean value) {
        starting = value;
    }

    static Map<String, Object> snapshot() {
        FtpService i = instance;
        return i != null && i.server != null ? i.server.summary() : stopped();
    }

    static void updateUploadFolder(String json) throws Exception {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.updateUploadFolder(json);
    }

    static void updateShares(String json) throws Exception {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.updateShares(json);
    }

    static void disconnect(String id) {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.disconnect(id);
    }

    static void cancelTransfer(String id) {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.cancelTransfer(id);
    }

    private static boolean isCellularOrTunnel(String name) {
        return name.startsWith("rmnet") || name.startsWith("ccmni") || name.startsWith("pdp") || name.startsWith("wwan")
                || name.startsWith("tun") || name.startsWith("ppp") || name.startsWith("clat") || name.startsWith("v4-")
                || name.startsWith("dummy");
    }

    private static int interfacePriority(String name) {
        if (name.startsWith("wlan") || name.startsWith("wifi")) return 1;
        if (name.startsWith("ap") || name.startsWith("swlan") || name.startsWith("softap")) return 2;
        if (name.startsWith("eth")) return 3;
        if (name.startsWith("rndis") || name.startsWith("usb")) return 4;
        if (isCellularOrTunnel(name)) return 99;
        return 10;
    }

    private static String interfaceLabel(String name) {
        if (name.startsWith("ap") || name.startsWith("swlan") || name.startsWith("softap")) return "Hotspot (" + name + ")";
        if (name.startsWith("wlan") || name.startsWith("wifi")) return "Wi-Fi (" + name + ")";
        if (name.startsWith("eth")) return "Ethernet (" + name + ")";
        if (name.startsWith("rndis") || name.startsWith("usb")) return "USB Tethering (" + name + ")";
        return name;
    }

    static java.util.List<Map<String, String>> availableIpAddresses() {
        java.util.List<Map<String, String>> results = new java.util.ArrayList<>();
        try {
            java.util.List<Object[]> candidates = new java.util.ArrayList<>();
            for (NetworkInterface ni : Collections.list(NetworkInterface.getNetworkInterfaces())) {
                if (!ni.isUp() || ni.isLoopback()) continue;
                String name = ni.getName().toLowerCase(java.util.Locale.ROOT);
                if (isCellularOrTunnel(name)) continue;
                int prio = interfacePriority(name);
                for (InetAddress a : Collections.list(ni.getInetAddresses())) {
                    if (a.isLoopbackAddress() || !(a instanceof Inet4Address) || !a.isSiteLocalAddress()) continue;
                    candidates.add(new Object[]{prio, interfaceLabel(name), a.getHostAddress(), name});
                }
            }
            candidates.sort((a, b) -> Integer.compare((Integer) a[0], (Integer) b[0]));
            for (Object[] c : candidates) {
                Map<String, String> item = new HashMap<>();
                item.put("label", (String) c[1]);
                item.put("ip", (String) c[2]);
                item.put("interface", (String) c[3]);
                results.add(item);
            }
        } catch (Exception ignored) {
        }
        return results;
    }

    static String ipAddress() {
        java.util.List<Map<String, String>> ips = availableIpAddresses();
        if (!ips.isEmpty()) return ips.get(0).get("ip");
        return "Unavailable (join Wi-Fi/hotspot)";
    }

    @Override
    public void onCreate() {
        super.onCreate();
        instance = this;
        db = new DbHelper(this);
        db.retention(30);
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "FTP & FTPS Server", NotificationManager.IMPORTANCE_LOW);
            ((NotificationManager) getSystemService(NOTIFICATION_SERVICE)).createNotificationChannel(ch);
        }
    }

    private void setRunningState(boolean running) {
        getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).edit().putBoolean("wasRunning", running).apply();
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : "";
        if (ACTION_STOP.equals(action)) {
            starting = false;
            setRunningState(false);
            if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE);
            else stopForeground(true);
            stopSelf();
            FtpWidgetProvider.updateAll(this);
            return START_NOT_STICKY;
        }
        if (!ACTION_START.equals(action)) {
            stopSelf();
            return START_NOT_STICKY;
        }
        try {
            // Promote the service immediately, before performing disk/network work.
            if (Build.VERSION.SDK_INT >= 29)
                startForeground(1001, notification("Starting", 0), ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE);
            else startForeground(1001, notification("Starting", 0));
            if (server != null) {
                setRunningState(true);
                broadcast();
                return START_REDELIVER_INTENT;
            }
            String json = intent.getStringExtra(CONFIG);
            ServerConfig c = ServerConfig.parse(json == null ? "{}" : json);
            server = new FtpServer(this, c, db, this::broadcast);
            server.start();
            starting = false;
            setRunningState(true);
            new Thread(() -> {
                try {
                    server.fs.cleanupStaleUploads(System.currentTimeMillis() - 86400000L);
                } catch (Exception ignored) {
                }
            }, "ftp-cleanup").start();
            lastIp = ipAddress();
            main.postDelayed(networkMonitor, 10000);
            broadcast();
            refreshNotification();
        } catch (Exception e) {
            starting = false;
            setRunningState(false);
            db.log(DbHelper.LOG_SERVER_ERROR, null, null, null, "error", e.getMessage());
            NativeEvents.send(Map.of("type", "error", "message", e.getMessage() == null ? "Startup failed" : e.getMessage()));
            stopSelf();
            return START_NOT_STICKY;
        }
        return START_REDELIVER_INTENT;
    }

    @Override
    public void onTaskRemoved(Intent rootIntent) {
        // Keep the connectedDevice foreground service running even when the app is removed from recent apps.
        super.onTaskRemoved(rootIntent);
    }

    private Notification notification(String status, int clients) {
        Intent stop = new Intent(this, FtpService.class).setAction(ACTION_STOP);
        PendingIntent stopAction = PendingIntent.getService(this, 1, stop, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Intent open = new Intent(this, MainActivity.class);
        PendingIntent content = PendingIntent.getActivity(this, 2, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        return (Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, CHANNEL) : new Notification.Builder(this))
                .setSmallIcon(com.example.ftp_server.R.mipmap.ic_launcher)
                .setContentTitle("FTP & FTPS Server · " + status).setContentText(clients + " connected client(s)")
                .setContentIntent(content).setOngoing(true).setOnlyAlertOnce(true)
                .addAction(new Notification.Action.Builder(null, "Stop Server", stopAction).build()).build();
    }

    void refreshNotification() {
        FtpServer s = server;
        ((NotificationManager) getSystemService(NOTIFICATION_SERVICE)).notify(1001, notification(s == null ? "Stopped" : "Running", s == null ? 0 : s.clients.size()));
    }

    void broadcast() {
        FtpServer s = server;
        Map<String, Object> m = s == null ? stopped() : s.summary();
        m.put("type", "snapshot");
        NativeEvents.send(m);
        refreshNotification();
        FtpWidgetProvider.updateAll(this);
    }

    @Override
    public void onDestroy() {
        starting = false;
        main.removeCallbacks(networkMonitor);
        setRunningState(false);
        if (server != null) {
            server.close();
            server = null;
        }
        if (db != null) db.close();
        instance = null;
        NativeEvents.send(Map.of("type", "snapshot", "running", false,
                "clients", Collections.emptyList(), "clientCount", 0, "ip", ipAddress(), "port", 2121, "ftps", false, "totalUploaded", 0, "totalDownloaded", 0));
        FtpWidgetProvider.updateAll(this);
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent i) {
        return null;
    }
}
