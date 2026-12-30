package com.example.ftp_server.config;

import java.util.ArrayList;
import java.util.List;

/**
 * Pure-Java, testable canonicalization of client-visible paths (not filesystem paths).
 */
public final class PathPolicy {
    private PathPolicy() {
    }

    public static String normalize(String cwd, String path) throws Exception {
        if (path == null || path.indexOf('\u0000') >= 0 || path.indexOf('\\') >= 0) throw new Exception("Invalid path");
        String joined = path.startsWith("/") ? path : cwd + "/" + path;
        List<String> parts = new ArrayList<>();
        for (String part : joined.split("/")) {
            if (part.isBlank() || part.equals(".")) continue;
            if (part.equals("..")) {
                if (parts.isEmpty()) throw new Exception("Cannot escape shared root");
                parts.remove(parts.size() - 1);
            } else {
                if (part.length() > 255 || part.indexOf(':') >= 0 || part.startsWith(".ftp-part-"))
                    throw new Exception("Invalid path component");
                parts.add(part);
            }
        }
        return "/" + String.join("/", parts);
    }
}
