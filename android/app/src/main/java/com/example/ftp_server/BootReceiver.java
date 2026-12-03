package com.example.ftp_server;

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
        if (!Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction())) return;
        ScheduleReceiver.restore(context);
        if (!BootConfigStore.enabled(context)) return;
        try {
            String config = BootConfigStore.load(context);
            if (config == null) return;
            // No retry loop: boot receivers have short execution windows.
            if (Build.VERSION.SDK_INT >= 37 && context.checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK")
                    != android.content.pm.PackageManager.PERMISSION_GRANTED) return;
            Intent start = new Intent(context, FtpService.class).setAction(FtpService.ACTION_START).putExtra(FtpService.CONFIG, config);
            ContextCompat.startForegroundService(context, start);
        } catch (Exception e) {
            android.util.Log.w("FtpBoot", "Boot start not allowed", e);
        }
    }
}
