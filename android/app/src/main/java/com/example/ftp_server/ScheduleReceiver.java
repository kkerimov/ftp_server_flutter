package com.example.ftp_server;

import com.example.ftp_server.network.NetworkWatcher;
import com.example.ftp_server.storage.BootConfigStore;
import com.example.ftp_server.storage.ReconnectStore;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

import androidx.core.content.ContextCompat;

import java.util.Calendar;

/**
 * Inexact, best-effort daily operations (Android can defer alarms/background FGS).
 */
public final class ScheduleReceiver extends BroadcastReceiver {
    private static final String PREF = "ftp_schedule";

    static void configure(Context c, String operation, int hour, int minute, boolean enabled) {
        if (!operation.equals("start") && !operation.equals("stop")) throw new IllegalArgumentException("Invalid schedule operation");
        if (hour < 0 || hour > 23 || minute < 0 || minute > 59) throw new IllegalArgumentException("Invalid schedule time");
        c.getSharedPreferences(PREF, 0).edit().putBoolean(operation + "Enabled", enabled)
                .putInt(operation + "Hour", hour).putInt(operation + "Minute", minute).apply();
        BootConfigStore.schedule(c, c.getSharedPreferences(PREF, 0).getBoolean("startEnabled", false));
        arm(c, operation);
    }

    static void restore(Context c) {
        arm(c, "start");
        arm(c, "stop");
    }

    private static void arm(Context c, String operation) {
        android.content.SharedPreferences settings = c.getSharedPreferences(PREF, 0);
        AlarmManager alarm = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        if (alarm == null) return;
        Intent intent = new Intent(c, ScheduleReceiver.class).setAction("com.example.ftp_server.SCHEDULE_" + operation);
        PendingIntent pending = PendingIntent.getBroadcast(c, operation.equals("start") ? 31 : 32, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        if (!settings.getBoolean(operation + "Enabled", false)) {
            alarm.cancel(pending);
            return;
        }
        Calendar calendar = Calendar.getInstance();
        calendar.set(Calendar.HOUR_OF_DAY, settings.getInt(operation + "Hour", 0));
        calendar.set(Calendar.MINUTE, settings.getInt(operation + "Minute", 0));
        calendar.set(Calendar.SECOND, 0);
        calendar.set(Calendar.MILLISECOND, 0);
        if (calendar.getTimeInMillis() <= System.currentTimeMillis()) calendar.add(Calendar.DAY_OF_YEAR, 1);
        // setAndAllowWhileIdle is inexact; exact alarms would require special access.
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, calendar.getTimeInMillis(), pending);
    }

    @Override
    public void onReceive(Context c, Intent intent) {
        if (intent == null) return;
        String action = intent.getAction();
        final String operation = "com.example.ftp_server.SCHEDULE_start".equals(action) ? "start" :
                "com.example.ftp_server.SCHEDULE_stop".equals(action) ? "stop" : null;
        if (operation == null) return;
        arm(c, operation); // Schedule the next run before attempting the operation.
        try {
            if (operation.equals("stop")) {
                ReconnectStore.resetFlag(c);
                NetworkWatcher.stopWaiting();
                if (FtpService.isRunning()) {
                    c.startService(new Intent(c, FtpService.class).setAction(FtpService.ACTION_STOP));
                }
                return;
            }
            String config = BootConfigStore.load(c);
            if (config == null) return;
            if (android.os.Build.VERSION.SDK_INT >= 37 &&
                    c.checkSelfPermission("android.permission.ACCESS_LOCAL_NETWORK") != android.content.pm.PackageManager.PERMISSION_GRANTED)
                return;
            ReconnectStore.resetFlag(c);
            NetworkWatcher.stopWaiting();
            if (ReconnectStore.isEnabled(c)) ReconnectStore.saveConfig(c, config);
            ContextCompat.startForegroundService(c, new Intent(c, FtpService.class).setAction(FtpService.ACTION_START)
                    .putExtra(FtpService.CONFIG, config));
        } catch (Exception e) {
            android.util.Log.w("FtpSchedule", "Scheduled action restricted", e);
        }
    }
}
