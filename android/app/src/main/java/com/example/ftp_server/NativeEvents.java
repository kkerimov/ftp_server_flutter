package com.example.ftp_server;

import android.os.Handler;
import android.os.Looper;

import java.util.Map;

import io.flutter.plugin.common.EventChannel;

final class NativeEvents {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile EventChannel.EventSink sink;

    static void attach(EventChannel.EventSink s) {
        sink = s;
    }

    static void detach() {
        sink = null;
    }

    static void send(Map<String, Object> value) {
        MAIN.post(() -> {
            EventChannel.EventSink s = sink;
            if (s != null) s.success(value);
        });
    }
}
