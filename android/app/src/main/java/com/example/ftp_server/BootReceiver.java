package com.example.ftp_server;

import com.example.ftp_server.network.NetworkWatcher;
import com.example.ftp_server.storage.BootConfigStore;
import com.example.ftp_server.storage.ReconnectStore;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.Build;

import androidx.core.content.ContextCompat;

/**
 * Best-effort opted-in restart; Android may refuse foreground startup.
 */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        String action = intent != null ? intent.getAction() : null;
        if (!Intent.ACTION_BOOT_COMPLETED.equals(action)
                && !Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)
                && !"com.example.ftp_server.QUICKBOOT_POWERON".equals(action)) {
            return;
        }
        ScheduleReceiver.restore(context);
        if (!BootConfigStore.enabled(context)) return;
        try {
            String config = BootConfigStore.load(context);
            if (config == null) return;
            // No retry loop: boot receivers have short execution windows.
            if (Build.VERSION.SDK_INT >= 37 && context.checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK")
                    != android.content.pm.PackageManager.PERMISSION_GRANTED) return;
            ReconnectStore.resetFlag(context);
            NetworkWatcher.stopWaiting();
            if (ReconnectStore.isEnabled(context)) ReconnectStore.saveConfig(context, config);
            Intent start = new Intent(context, FtpService.class).setAction(FtpService.ACTION_START).putExtra(FtpService.CONFIG, config);
            ContextCompat.startForegroundService(context, start);
        } catch (Exception e) {
            android.util.Log.w("FtpBoot", "Boot start not allowed", e);
        }
    }
}
