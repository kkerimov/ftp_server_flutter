package com.example.ftp_server.config;

import java.net.InetAddress;
import java.util.ArrayList;
import java.util.List;

/**
 * Strict IP/CIDR matcher: never performs DNS lookups.
 */
public final class IpRules {
    public static List<Range> parse(String rules) throws Exception {
        List<Range> result = new ArrayList<>();
        if (rules == null || rules.trim().isEmpty()) return result;
        for (String item : rules.split("[,\\n]")) {
            String rule = item.trim();
            if (rule.isEmpty()) continue;
            String[] parts = rule.split("/", -1);
            if (parts.length > 2) throw new IllegalArgumentException("Invalid CIDR: " + rule);
            String literal = parts[0];
            if (!literal.matches("[0-9a-fA-F:.]+") || (!literal.contains(":") && !literal.matches("[0-9.]+")))
                throw new IllegalArgumentException("IP literal required: " + rule);
            if (!literal.contains(":")) {
                String[] octets = literal.split("\\.", -1);
                if (octets.length != 4) throw new IllegalArgumentException("IPv4 must have four octets: " + rule);
                for (String octet : octets) {
                    if (octet.isEmpty() || octet.length() > 3) throw new IllegalArgumentException("Invalid IPv4: " + rule);
                    int n = Integer.parseInt(octet);
                    if (n < 0 || n > 255) throw new IllegalArgumentException("Invalid IPv4: " + rule);
                }
            }
            InetAddress address = InetAddress.getByName(literal);
            int bits = address.getAddress().length * 8;
            int prefix = parts.length == 1 ? bits : Integer.parseInt(parts[1]);
            if (prefix < 0 || prefix > bits) throw new IllegalArgumentException("Invalid prefix: " + rule);
            result.add(new Range(address.getAddress(), prefix));
        }
        return result;
    }

    public static boolean isBlocked(InetAddress ip, String blocks) throws Exception {
        for (Range r : parse(blocks)) if (r.matches(ip)) return true;
        return false;
    }

    public static boolean isAllowed(InetAddress ip, String allows) throws Exception {
        List<Range> allow = parse(allows);
        if (allow.isEmpty()) return true;
        for (Range r : allow) if (r.matches(ip)) return true;
        return false;
    }

    public static boolean permits(InetAddress ip, String allows, String blocks) throws Exception {
        return !isBlocked(ip, blocks) && isAllowed(ip, allows);
    }

    public static final class Range {
        final byte[] bytes;
        public final int prefix;

        Range(byte[] bytes, int prefix) {
            this.bytes = bytes;
            this.prefix = prefix;
        }

        public boolean matches(InetAddress ip) {
            byte[] a = ip.getAddress();
            if (a.length != bytes.length) return false;
            int full = prefix / 8, rem = prefix % 8;
            for (int i = 0; i < full; i++) if (a[i] != bytes[i]) return false;
            return rem == 0 || (a[full] & (0xff << (8 - rem))) == (bytes[full] & (0xff << (8 - rem)));
        }
    }
}
