package com.example.ftp_server;

import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.events.NativeEvents;
import com.example.ftp_server.network.NetworkWatcher;
import com.example.ftp_server.server.FtpServer;
import com.example.ftp_server.storage.DbHelper;
import com.example.ftp_server.storage.ReconnectStore;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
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
    public static final String ACTION_START = "com.example.ftp_server.START";
    public static final String ACTION_STOP = "com.example.ftp_server.STOP";
    public static final String CONFIG = "config";
    private static final String CHANNEL = "ftp_running";
    private static final String REMINDER_CHANNEL = "ftp_reminders";
    private static final int REMINDER_NOTIF_ID = 1002;
    private static final long HOUR_MS = 60L * 60L * 1000L;
    private static final String STATE_PREF = "ftp_service_state";
    private static final String PREF_NOTIFICATIONS_ENABLED = "notificationsEnabled";
    private static final String PREF_HOURLY_REMINDER = "hourlyReminder";
    private static volatile FtpService instance;
    private static volatile boolean starting = false;
    private final Handler main = new Handler(Looper.getMainLooper());
    private FtpServer server;
    private DbHelper db;
    private static final String ACTION_WIFI_AP_STATE_CHANGED = "android.net.wifi.WIFI_AP_STATE_CHANGED";
    private String lastIp = "";
    private long serverStartedAtMs = 0L;
    private final Runnable hourlyReminderTask = new Runnable() {
        @Override
        public void run() {
            if (stopping || server == null) return;
            if (isNotificationsEnabled(FtpService.this) && isHourlyReminderEnabled(FtpService.this) && hasNotificationPermission(FtpService.this)) {
                long elapsedMs = Math.max(HOUR_MS, System.currentTimeMillis() - serverStartedAtMs);
                long hours = Math.max(1L, Math.round(elapsedMs / (double) HOUR_MS));
                postHourlyReminder(hours);
            }
            main.postDelayed(this, HOUR_MS);
        }
    };
    private String currentConfigJson = "";
    private ConnectivityManager.NetworkCallback networkCallback;
    private BroadcastReceiver networkReceiver;
    private volatile boolean stopping = false;
    private boolean networkLossCheckPending = false;
    private final Runnable confirmNetworkLoss = new Runnable() {
        @Override
        public void run() {
            networkLossCheckPending = false;
            if (server != null && availableIpAddresses().isEmpty()) {
                stopDueToNetworkLoss();
            }
        }
    };
    private final Runnable networkMonitor = new Runnable() {
        @Override
        public void run() {
            if (server != null) {
                handleNetworkStateChange();
                main.postDelayed(this, 2500);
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

    public static boolean isRunning() {
        FtpService i = instance;
        return i != null && i.server != null;
    }

    public static boolean isStarting() {
        return starting;
    }

    public static void setStarting(boolean value) {
        starting = value;
    }

    public static String currentConfig() {
        FtpService i = instance;
        return i != null ? i.currentConfigJson : null;
    }

    public static boolean hasNotificationPermission(Context ctx) {
        return Build.VERSION.SDK_INT < 33 ||
                ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED;
    }

    public static boolean isNotificationsEnabled(Context ctx) {
        if (!hasNotificationPermission(ctx)) return false;
        return ctx.getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).getBoolean(PREF_NOTIFICATIONS_ENABLED, true);
    }

    public static void setNotificationsEnabled(Context ctx, boolean enabled) {
        ctx.getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).edit()
                .putBoolean(PREF_NOTIFICATIONS_ENABLED, enabled)
                .apply();
        FtpService i = instance;
        if (i != null) {
            i.main.post(() -> {
                if (!enabled || !hasNotificationPermission(i) || !isHourlyReminderEnabled(i)) {
                    i.main.removeCallbacks(i.hourlyReminderTask);
                    NotificationManager nm = (NotificationManager) i.getSystemService(NOTIFICATION_SERVICE);
                    if (nm != null) nm.cancel(REMINDER_NOTIF_ID);
                } else if (!i.stopping && i.server != null) {
                    i.main.removeCallbacks(i.hourlyReminderTask);
                    i.main.postDelayed(i.hourlyReminderTask, HOUR_MS);
                }
            });
        }
    }

    public static boolean isHourlyReminderEnabled(Context ctx) {
        if (!isNotificationsEnabled(ctx)) return false;
        return ctx.getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).getBoolean(PREF_HOURLY_REMINDER, true);
    }

    public static void setHourlyReminderEnabled(Context ctx, boolean enabled) {
        ctx.getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).edit()
                .putBoolean(PREF_HOURLY_REMINDER, enabled)
                .apply();
        FtpService i = instance;
        if (i != null) {
            i.main.post(() -> {
                if (!enabled || !isNotificationsEnabled(i)) {
                    i.main.removeCallbacks(i.hourlyReminderTask);
                    NotificationManager nm = (NotificationManager) i.getSystemService(NOTIFICATION_SERVICE);
                    if (nm != null) nm.cancel(REMINDER_NOTIF_ID);
                } else if (!i.stopping && i.server != null) {
                    i.main.removeCallbacks(i.hourlyReminderTask);
                    i.main.postDelayed(i.hourlyReminderTask, HOUR_MS);
                }
            });
        }
    }

    static Map<String, Object> snapshot() {
        FtpService i = instance;
        return i != null && i.server != null ? i.server.summary() : stopped();
    }

    public static void updateUploadFolder(String json) throws Exception {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.updateUploadFolder(json);
    }

    public static void updateShares(String json) throws Exception {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.updateShares(json);
    }

    public static void disconnect(String id) {
        FtpService i = instance;
        if (i != null && i.server != null) i.server.disconnect(id);
    }

    public static void cancelTransfer(String id) {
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

    public static java.util.List<Map<String, String>> availableIpAddresses() {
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

    public static String ipAddress() {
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
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) {
                nm.createNotificationChannel(new NotificationChannel(CHANNEL, "FTP & FTPS Server", NotificationManager.IMPORTANCE_LOW));
                nm.createNotificationChannel(new NotificationChannel(REMINDER_CHANNEL, "Hourly Reminders", NotificationManager.IMPORTANCE_DEFAULT));
            }
        }
    }

    private void setRunningState(boolean running) {
        getSharedPreferences(STATE_PREF, Context.MODE_PRIVATE).edit().putBoolean("wasRunning", running).apply();
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : "";
        if (ACTION_STOP.equals(action)) {
            stopping = true;
            starting = false;
            ReconnectStore.resetFlag(this);
            NetworkWatcher.stopWaiting();
            main.removeCallbacks(hourlyReminderTask);
            unregisterNetworkListeners();
            setRunningState(false);
            cancelNotification();
            stopSelf();
            FtpWidgetProvider.updateAll(this);
            return START_NOT_STICKY;
        }
        if (!ACTION_START.equals(action)) {
            stopSelf();
            return START_NOT_STICKY;
        }
        stopping = false;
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
            currentConfigJson = json == null ? "{}" : json;
            ReconnectStore.resetFlag(this);
            NetworkWatcher.stopWaiting();
            if (ReconnectStore.isEnabled(this)) {
                ReconnectStore.saveConfig(this, currentConfigJson);
            }
            ServerConfig c = ServerConfig.parse(currentConfigJson);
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
            registerNetworkListeners();
            serverStartedAtMs = System.currentTimeMillis();
            main.removeCallbacks(hourlyReminderTask);
            if (isNotificationsEnabled(this) && isHourlyReminderEnabled(this)) {
                main.postDelayed(hourlyReminderTask, HOUR_MS);
            }
            main.postDelayed(networkMonitor, 2500);
            broadcast();
            refreshNotification();
        } catch (Exception e) {
            stopping = true;
            starting = false;
            setRunningState(false);
            cancelNotification();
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

    private void postHourlyReminder(long hours) {
        if (stopping || server == null || !hasNotificationPermission(this)) return;
        Intent stop = new Intent(this, FtpService.class).setAction(ACTION_STOP);
        PendingIntent stopAction = PendingIntent.getService(this, 3, stop, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Intent open = new Intent(this, MainActivity.class);
        PendingIntent content = PendingIntent.getActivity(this, 4, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        String label = hours == 1L ? "1 hour" : hours + " hours";
        Notification n = (Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, REMINDER_CHANNEL) : new Notification.Builder(this))
                .setSmallIcon(com.example.ftp_server.R.mipmap.ic_launcher)
                .setContentTitle("FTP Server still running")
                .setContentText("Running for " + label + ". Remember to stop it on public networks.")
                .setContentIntent(content)
                .setAutoCancel(true)
                .addAction(new Notification.Action.Builder(null, "Stop Server", stopAction).build())
                .build();
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (nm != null) nm.notify(REMINDER_NOTIF_ID, n);
    }

    private void cancelNotification() {
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE);
        else stopForeground(true);
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (nm != null) {
            nm.cancel(1001);
            nm.cancel(REMINDER_NOTIF_ID);
        }
    }

    public void refreshNotification() {
        FtpServer s = server;
        if (stopping || s == null) {
            cancelNotification();
            return;
        }
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (nm != null) {
            nm.notify(1001, notification("Running", s.clients.size()));
        }
    }

    public void broadcast() {
        FtpServer s = server;
        boolean running = !stopping && s != null;
        Map<String, Object> m = running ? s.summary() : stopped();
        m.put("type", "snapshot");
        NativeEvents.send(m);
        if (running) {
            refreshNotification();
        } else {
            cancelNotification();
        }
        FtpWidgetProvider.updateAll(this);
    }

    private void handleNetworkStateChange() {
        if (server == null) return;
        java.util.List<Map<String, String>> ips = availableIpAddresses();
        if (ips.isEmpty()) {
            if (!networkLossCheckPending) {
                networkLossCheckPending = true;
                main.postDelayed(confirmNetworkLoss, 1500);
            }
            return;
        }
        if (networkLossCheckPending) {
            networkLossCheckPending = false;
            main.removeCallbacks(confirmNetworkLoss);
        }
        String ip = ips.get(0).get("ip");
        if (ip != null && !ip.equals(lastIp)) {
            lastIp = ip;
            server.db.log(DbHelper.LOG_NETWORK_CHANGED, null, null, null, "info", "IP changed");
            broadcast();
        }
    }

    private void stopDueToNetworkLoss() {
        if (server == null) return;
        stopping = true;
        starting = false;
        server.db.log(DbHelper.LOG_NETWORK_CHANGED, null, null, null, "info", "Network disconnected; stopping server");
        if (ReconnectStore.isEnabled(this)) {
            if (currentConfigJson != null && !currentConfigJson.isEmpty()) {
                ReconnectStore.saveConfig(this, currentConfigJson);
            }
            ReconnectStore.setStoppedByNetworkLoss(this, true);
            NetworkWatcher.startWaiting(this);
        } else {
            ReconnectStore.resetFlag(this);
        }
        unregisterNetworkListeners();
        setRunningState(false);
        cancelNotification();
        stopSelf();
        FtpWidgetProvider.updateAll(this);
    }

    private void registerNetworkListeners() {
        unregisterNetworkListeners();
        try {
            ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
            if (cm != null) {
                NetworkRequest request = new NetworkRequest.Builder()
                        .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                        .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET)
                        .build();
                networkCallback = new ConnectivityManager.NetworkCallback() {
                    @Override
                    public void onLost(Network network) {
                        main.post(() -> handleNetworkStateChange());
                    }

                    @Override
                    public void onAvailable(Network network) {
                        main.post(() -> handleNetworkStateChange());
                    }

                    @Override
                    public void onCapabilitiesChanged(Network network, NetworkCapabilities caps) {
                        main.post(() -> handleNetworkStateChange());
                    }
                };
                cm.registerNetworkCallback(request, networkCallback);
            }
        } catch (Exception ignored) {
        }
        try {
            IntentFilter filter = new IntentFilter();
            filter.addAction(ACTION_WIFI_AP_STATE_CHANGED);
            filter.addAction(ConnectivityManager.CONNECTIVITY_ACTION);
            networkReceiver = new BroadcastReceiver() {
                @Override
                public void onReceive(Context context, Intent intent) {
                    main.post(() -> handleNetworkStateChange());
                }
            };
            if (Build.VERSION.SDK_INT >= 33) {
                registerReceiver(networkReceiver, filter, Context.RECEIVER_NOT_EXPORTED);
            } else {
                registerReceiver(networkReceiver, filter);
            }
        } catch (Exception ignored) {
        }
    }

    private void unregisterNetworkListeners() {
        networkLossCheckPending = false;
        main.removeCallbacks(confirmNetworkLoss);
        if (networkCallback != null) {
            try {
                ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
                if (cm != null) cm.unregisterNetworkCallback(networkCallback);
            } catch (Exception ignored) {
            }
            networkCallback = null;
        }
        if (networkReceiver != null) {
            try {
                unregisterReceiver(networkReceiver);
            } catch (Exception ignored) {
            }
            networkReceiver = null;
        }
    }

    @Override
    public void onDestroy() {
        stopping = true;
        starting = false;
        main.removeCallbacksAndMessages(null);
        unregisterNetworkListeners();
        setRunningState(false);
        if (server != null) {
            server.close();
            server = null;
        }
        cancelNotification();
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
