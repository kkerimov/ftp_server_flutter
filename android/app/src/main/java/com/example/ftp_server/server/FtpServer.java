package com.example.ftp_server.server;

import com.example.ftp_server.FtpService;
import com.example.ftp_server.config.IpRules;
import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.events.NativeEvents;
import com.example.ftp_server.storage.DbHelper;

import android.content.Context;
import android.net.Uri;

import java.io.InputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.SocketException;
import java.security.KeyStore;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Semaphore;

import javax.net.ssl.KeyManagerFactory;
import javax.net.ssl.SSLContext;

/**
 * Standalone native backend: no Flutter engine or activity is required after startup.
 */
public final class FtpServer implements AutoCloseable {
    public final Context context;
    public final ServerConfig config;
    public final DbHelper db;
    public final SafVfs fs;
    public final Semaphore transfers;
    public final ConcurrentHashMap<String, FtpSession> clients = new ConcurrentHashMap<>();
    final ConcurrentHashMap<String, Attempt> failedLogins = new ConcurrentHashMap<>();
    public final Set<String> sessionUploads = ConcurrentHashMap.newKeySet();
    private final java.util.concurrent.atomic.AtomicLong totalUploaded = new java.util.concurrent.atomic.AtomicLong();
    private final java.util.concurrent.atomic.AtomicLong totalDownloaded = new java.util.concurrent.atomic.AtomicLong();
    private final ExecutorService worker = Executors.newCachedThreadPool();
    private final Runnable changed;
    private volatile boolean running;
    private long startedAt;
    private long sessionCutoffMs;
    private ServerSocket listener;
    private SSLContext tls;
    private Thread acceptThread;
    public FtpServer(Context context, ServerConfig config, DbHelper db, Runnable changed) throws Exception {
        this.context = context.getApplicationContext();
        this.config = config;
        this.db = db;
        this.fs = new SafVfs(this.context, config, this);
        this.transfers = new Semaphore(config.maxTransfers, true);
        this.changed = changed;
        if (config.ftps) tls = makeTlsContext();
    }

    public void addUploaded(long bytes) {
        totalUploaded.addAndGet(bytes);
    }

    public void addDownloaded(long bytes) {
        totalDownloaded.addAndGet(bytes);
    }

    private SSLContext makeTlsContext() throws Exception {
        KeyStore ks = KeyStore.getInstance("PKCS12");
        boolean useDefault = config.pkcs12Uri == null || config.pkcs12Uri.isBlank();
        char[] pass = (useDefault ? "ftpserver" : config.pkcs12Password).toCharArray();
        try (InputStream in = useDefault
                ? context.getAssets().open("default_ftps.p12")
                : context.getContentResolver().openInputStream(Uri.parse(config.pkcs12Uri))) {
            if (in == null) throw new Exception("Unable to read TLS certificate");
            ks.load(in, pass);
        }
        KeyManagerFactory f = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm());
        f.init(ks, pass);
        java.util.Arrays.fill(pass, '\0');
        SSLContext result = SSLContext.getInstance("TLS");
        result.init(f.getKeyManagers(), null, null);
        return result;
    }

    public SSLContext tlsContext() {
        return tls;
    }

    public synchronized void start() throws Exception {
        if (running) return;
        db.closeAllActiveSessions();
        listener = new ServerSocket(config.port, 50);
        listener.setReuseAddress(true);
        running = true;
        startedAt = System.currentTimeMillis();
        sessionCutoffMs = (startedAt / 1000L) * 1000L;
        sessionUploads.clear();
        acceptThread = new Thread(this::accept, "ftp-accept");
        acceptThread.start();
        db.log(DbHelper.LOG_SERVER_STARTED, null, null, null, "ok", "Port " + config.port);
        changed.run();
    }

    public void recordSessionUpload(String virtualPath) {
        if (virtualPath != null) sessionUploads.add(virtualPath);
    }

    public boolean isVisibleInUploads(String virtualPath, long fileLastModified) {
        if (config.includePreviousUploadFiles) return true;
        if (sessionUploads.contains(virtualPath)) return true;
        return fileLastModified >= sessionCutoffMs;
    }

    private void accept() {
        while (running) {
            try {
                Socket s = listener.accept();
                s.setSoTimeout(config.idleSeconds * 1000);
                String ip = s.getInetAddress().getHostAddress();
                if (!lanAddress(s.getInetAddress())) {
                    s.close();
                    db.log(DbHelper.LOG_CONNECTION_REJECTED, ip, null, null, "denied", "Rejected non-local IP: " + ip);
                    continue;
                }
                if (IpRules.isBlocked(s.getInetAddress(), config.blockedCidrs)) {
                    s.close();
                    db.log(DbHelper.LOG_CONNECTION_REJECTED, ip, null, null, "denied", "Blocked IP denied: " + ip);
                    continue;
                }
                if (!IpRules.isAllowed(s.getInetAddress(), config.allowedCidrs)) {
                    s.close();
                    db.log(DbHelper.LOG_CONNECTION_REJECTED, ip, null, null, "denied", "IP not in allowed list: " + ip);
                    continue;
                }
                if (isBlocked(ip) || clients.size() >= config.maxClients) {
                    try {
                        s.getOutputStream().write("421 Connection temporarily refused\r\n".getBytes(java.nio.charset.StandardCharsets.US_ASCII));
                    } catch (Exception ignored) {
                    }
                    s.close();
                    continue;
                }
                FtpSession session = new FtpSession(this, s);
                clients.put(session.id, session);
                changed.run();
                worker.execute(() -> {
                    try {
                        session.run();
                    } finally {
                        clients.remove(session.id);
                        changed.run();
                    }
                });
            } catch (SocketException e) {
                if (running) error("Socket error: " + e.getMessage());
                break;
            } catch (Exception e) {
                if (running) error(e.getMessage());
            }
        }
    }

    /**
     * Conservative default: refuse public/mobile WAN peers.
     */
    private boolean lanAddress(InetAddress addr) {
        if (addr.isSiteLocalAddress() || addr.isLinkLocalAddress() || addr.isLoopbackAddress()) return true;
        byte[] b = addr.getAddress();
        // Unique-local IPv6 fc00::/7, used on many Wi-Fi networks.
        return b.length == 16 && ((b[0] & 0xfe) == 0xfc);
    }

    public boolean isBlocked(String ip) {
        Attempt a = failedLogins.get(ip);
        return a != null && a.blockedUntil > System.currentTimeMillis();
    }

    public void failed(String ip) {
        failedLogins.compute(ip, (k, v) -> {
            if (v == null) v = new Attempt();
            if (v.blockedUntil < System.currentTimeMillis() && v.count >= 5) v.count = 0;
            if (++v.count >= 5) {
                v.blockedUntil = System.currentTimeMillis() + 300000L;
                v.count = 0;
            }
            return v;
        });
    }

    public void succeeded(String ip) {
        failedLogins.remove(ip);
    }

    public void error(String message) {
        db.log(DbHelper.LOG_SERVER_ERROR, null, null, null, "error", message);
        event("error", Map.of("message", message));
    }

    public void event(String type, Map<String, Object> payload) {
        Map<String, Object> m = new HashMap<>(payload);
        m.put("type", type);
        NativeEvents.send(m);
    }

    public void changed() {
        changed.run();
    }

    public Map<String, Object> summary() {
        List<Map<String, Object>> list = new ArrayList<>();
        for (FtpSession c : clients.values()) list.add(c.summary());
        Map<String, Object> m = new HashMap<>();
        m.put("running", running);
        m.put("clients", list);
        m.put("clientCount", list.size());
        m.put("totalUploaded", totalUploaded.get());
        m.put("totalDownloaded", totalDownloaded.get());
        long ms = Math.max(1, System.currentTimeMillis() - startedAt);
        m.put("sessionElapsedMs", ms);
        m.put("averageUploadSpeed", totalUploaded.get() * 1000L / ms);
        m.put("averageDownloadSpeed", totalDownloaded.get() * 1000L / ms);
        m.put("port", config.port);
        m.put("ftps", config.ftps);
        m.put("ip", FtpService.ipAddress());
        m.put("ips", FtpService.availableIpAddresses());
        return m;
    }

    public void updateUploadFolder(String json) throws Exception {
        config.setUploadFolder(json);
        changed.run();
    }

    public void updateShares(String json) throws Exception {
        config.replaceShares(new org.json.JSONArray(json));
        changed.run();
    }

    public void disconnect(String id) {
        FtpSession s = clients.get(id);
        if (s != null) s.close();
    }

    public void cancelTransfer(String id) {
        FtpSession s = clients.get(id);
        if (s != null) s.cancelTransfer();
    }

    @Override
    public synchronized void close() {
        if (!running) return;
        running = false;
        try {
            listener.close();
        } catch (Exception ignored) {
        }
        for (FtpSession s : clients.values()) s.close();
        worker.shutdownNow();
        db.closeAllActiveSessions();
        db.log(DbHelper.LOG_SERVER_STOPPED, null, null, null, "ok", "Server stopped");
        changed.run();
    }

    public static final class Attempt {
        public int count;
        public long blockedUntil;
    }
}
