package com.example.ftp_server.network;

import com.example.ftp_server.FtpService;
import com.example.ftp_server.storage.ReconnectStore;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

import androidx.core.content.ContextCompat;

/**
 * Monitors Wi-Fi and hotspot connectivity changes so the server can reconnect
 * automatically only when it was stopped by a network interruption.
 */
public final class NetworkWatcher {
    private static final String ACTION_WIFI_AP_STATE_CHANGED = "android.net.wifi.WIFI_AP_STATE_CHANGED";
    private static final Handler main = new Handler(Looper.getMainLooper());

    private static volatile boolean registered = false;
    private static Context appContext;
    private static ConnectivityManager.NetworkCallback callback;
    private static BroadcastReceiver receiver;

    private static final Runnable pollRunnable = new Runnable() {
        @Override
        public void run() {
            Context ctx = appContext;
            if (!registered || ctx == null) return;
            if (!ReconnectStore.isEnabled(ctx) || !ReconnectStore.isStoppedByNetworkLoss(ctx)) {
                stopWaiting();
                return;
            }
            if (FtpService.isRunning() || FtpService.isStarting()) {
                ReconnectStore.resetFlag(ctx);
                stopWaiting();
                return;
            }
            if (!FtpService.availableIpAddresses().isEmpty()) {
                attemptReconnect(ctx);
                return;
            }
            main.postDelayed(this, 3000);
        }
    };

    public static synchronized void startWaiting(Context context) {
        if (context == null) return;
        appContext = context.getApplicationContext();
        if (registered) return;
        registered = true;

        try {
            ConnectivityManager cm = (ConnectivityManager) appContext.getSystemService(Context.CONNECTIVITY_SERVICE);
            if (cm != null) {
                NetworkRequest request = new NetworkRequest.Builder()
                        .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                        .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET)
                        .build();
                callback = new ConnectivityManager.NetworkCallback() {
                    @Override
                    public void onAvailable(Network network) {
                        scheduleCheck(800);
                    }

                    @Override
                    public void onCapabilitiesChanged(Network network, NetworkCapabilities caps) {
                        scheduleCheck(800);
                    }
                };
                cm.registerNetworkCallback(request, callback);
            }
        } catch (Exception e) {
            android.util.Log.w("FtpReconnect", "Failed to register network callback", e);
        }

        try {
            IntentFilter filter = new IntentFilter();
            filter.addAction(ACTION_WIFI_AP_STATE_CHANGED);
            filter.addAction(ConnectivityManager.CONNECTIVITY_ACTION);
            receiver = new BroadcastReceiver() {
                @Override
                public void onReceive(Context c, Intent intent) {
                    scheduleCheck(1000);
                }
            };
            if (Build.VERSION.SDK_INT >= 33) {
                appContext.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED);
            } else {
                appContext.registerReceiver(receiver, filter);
            }
        } catch (Exception e) {
            android.util.Log.w("FtpReconnect", "Failed to register hotspot receiver", e);
        }

        main.removeCallbacks(pollRunnable);
        main.postDelayed(pollRunnable, 3000);
    }

    public static synchronized void stopWaiting() {
        registered = false;
        main.removeCallbacks(pollRunnable);
        Context ctx = appContext;
        if (ctx != null) {
            try {
                if (callback != null) {
                    ConnectivityManager cm = (ConnectivityManager) ctx.getSystemService(Context.CONNECTIVITY_SERVICE);
                    if (cm != null) cm.unregisterNetworkCallback(callback);
                }
            } catch (Exception ignored) {
            }
            try {
                if (receiver != null) {
                    ctx.unregisterReceiver(receiver);
                }
            } catch (Exception ignored) {
            }
        }
        callback = null;
        receiver = null;
    }

    private static void scheduleCheck(long delayMs) {
        main.postDelayed(() -> {
            Context ctx = appContext;
            if (!registered || ctx == null) return;
            if (!ReconnectStore.isEnabled(ctx) || !ReconnectStore.isStoppedByNetworkLoss(ctx)) {
                stopWaiting();
                return;
            }
            if (!FtpService.availableIpAddresses().isEmpty()) {
                attemptReconnect(ctx);
            }
        }, delayMs);
    }

    private static void attemptReconnect(Context ctx) {
        if (!ReconnectStore.isEnabled(ctx) || !ReconnectStore.isStoppedByNetworkLoss(ctx)) {
            stopWaiting();
            return;
        }
        if (FtpService.isRunning() || FtpService.isStarting()) {
            ReconnectStore.resetFlag(ctx);
            stopWaiting();
            return;
        }
        if (Build.VERSION.SDK_INT >= 37 &&
                ctx.checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK") != PackageManager.PERMISSION_GRANTED) {
            return;
        }
        String config = ReconnectStore.loadConfig(ctx);
        if (config == null || config.isEmpty()) {
            ReconnectStore.resetFlag(ctx);
            stopWaiting();
            return;
        }
        try {
            ReconnectStore.resetFlag(ctx);
            stopWaiting();
            FtpService.setStarting(true);
            Intent start = new Intent(ctx, FtpService.class)
                    .setAction(FtpService.ACTION_START)
                    .putExtra(FtpService.CONFIG, config);
            ContextCompat.startForegroundService(ctx, start);
        } catch (Exception e) {
            FtpService.setStarting(false);
            android.util.Log.w("FtpReconnect", "Auto reconnect failed", e);
        }
    }
}
