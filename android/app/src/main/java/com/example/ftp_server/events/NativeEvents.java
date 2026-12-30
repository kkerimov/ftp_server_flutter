package com.example.ftp_server.events;

import android.os.Handler;
import android.os.Looper;

import java.util.Map;

import io.flutter.plugin.common.EventChannel;

public final class NativeEvents {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile EventChannel.EventSink sink;

    public static void attach(EventChannel.EventSink s) {
        sink = s;
    }

    public static void detach() {
        sink = null;
    }

    public static void send(Map<String, Object> value) {
        MAIN.post(() -> {
            EventChannel.EventSink s = sink;
            if (s != null) s.success(value);
        });
    }
}
