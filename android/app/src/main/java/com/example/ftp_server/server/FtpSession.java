package com.example.ftp_server.server;

import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.storage.DbHelper;

import android.os.SystemClock;

import androidx.documentfile.provider.DocumentFile;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.io.OutputStreamWriter;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

import javax.net.ssl.SSLSocket;

/**
 * Minimal interoperable FTP/explicit-FTPS session. All authorization is native.
 */
public final class FtpSession implements Runnable, AutoCloseable {
    public final String id = UUID.randomUUID().toString();
    private final FtpServer server;
    private final long started = System.currentTimeMillis();
    private Socket control;
    private BufferedReader reader;
    private BufferedWriter writer;
    private ServerSocket passive;
    private InetSocketAddress active;
    private volatile Socket data;
    private volatile boolean closed, loggedIn, tlsControl, protectData, cancelled;
    private String attemptedUser = "", user = "", cwd = "/", renameFrom;
    private ServerConfig.UserAccount account;
    private long rest, uploaded, downloaded;
    private volatile String transferFile = "", transferDirection = "";
    private volatile long transferBytes, transferSize;
    private volatile long transferStarted;
    private long lastEvent;

    public FtpSession(FtpServer server, Socket socket) throws Exception {
        this.server = server;
        control = socket;
        initStreams();
    }

    private void initStreams() throws Exception {
        reader = new BufferedReader(new InputStreamReader(control.getInputStream(), StandardCharsets.UTF_8));
        writer = new BufferedWriter(new OutputStreamWriter(control.getOutputStream(), StandardCharsets.UTF_8));
    }

    public String ip() {
        return control.getInetAddress().getHostAddress();
    }

    synchronized Map<String, Object> summary() {
        Map<String, Object> m = new HashMap<>();
        m.put("id", id);
        m.put("ip", ip());
        m.put("port", control.getPort());
        m.put("username", user.isBlank() ? "Not signed in" : user);
        m.put("connectedAt", started);
        m.put("uploaded", uploaded);
        m.put("downloaded", downloaded);
        m.put("transferFile", transferFile);
        m.put("transferDirection", transferDirection);
        m.put("transferStarted", transferStarted);
        m.put("transferBytes", transferBytes);
        m.put("transferSize", transferSize);
        return m;
    }

    private void reply(int code, String message) throws IOException {
        synchronized (writer) {
            writer.write(code + " " + message + "\r\n");
            writer.flush();
        }
    }

    private void raw(String message) throws IOException {
        synchronized (writer) {
            writer.write(message);
            writer.flush();
        }
    }

    private String line() throws Exception {
        StringBuilder b = new StringBuilder();
        int ch;
        while ((ch = reader.read()) != -1) {
            if (ch == '\n') return b.toString().replaceFirst("\\r$", "");
            if (b.length() >= 4096) throw new IOException("FTP command too long");
            b.append((char) ch);
        }
        return null;
    }

    @Override
    public void run() {
        server.db.startSession(id, ip(), control.getPort());
        server.db.log(DbHelper.LOG_CLIENT_CONNECTED, ip(), null, null, "ok", "Connected");
        try {
            reply(220, "Server ready" + (server.config.ftps ? " - explicit TLS required" : " - plaintext FTP"));
            String line;
            while (!closed && (line = line()) != null) {
                if (line.isBlank()) continue;
                String[] p = line.split(" ", 2);
                String cmd = p[0].toUpperCase(Locale.ROOT);
                String arg = p.length > 1 ? p[1].trim() : "";
                try {
                    command(cmd, arg);
                } catch (IOException e) {
                    throw e;
                } catch (Exception e) {
                    server.db.log(DbHelper.LOG_COMMAND_REJECTED, ip(), user, null, "error", cmd + ": " + e.getMessage());
                    reply(550, "Operation failed: " + safeMessage(e.getMessage()));
                }
            }
        } catch (Exception e) {
            if (!closed) server.db.log(DbHelper.LOG_CLIENT_ERROR, ip(), user, null, "error", e.getClass().getSimpleName());
        } finally {
            close();
            server.db.endSession(id, uploaded, downloaded);
            server.db.log(DbHelper.LOG_CLIENT_DISCONNECTED, ip(), user, null, "ok", "Disconnected");
        }
    }

    private String safeMessage(String msg) {
        if (msg == null) return "Unavailable";
        String cleaned = msg.replaceAll("[\\r\\n]", " ");
        return cleaned.substring(0, Math.min(100, cleaned.length()));
    }

    private void command(String cmd, String arg) throws Exception {
        if (server.config.ftps && !tlsControl && !cmd.equals("AUTH") && !cmd.equals("FEAT") && !cmd.equals("QUIT") && !cmd.equals("NOOP") && !cmd.equals("SYST")) {
            reply(534, "TLS required: send AUTH TLS");
            return;
        }
        switch (cmd) {
            case "FEAT":
                raw("211-Features\r\n UTF8\r\n EPSV\r\n EPRT\r\n SIZE\r\n MDTM\r\n REST STREAM\r\n MLSD\r\n" +
                        (server.config.ftps ? " AUTH TLS\r\n PBSZ\r\n PROT\r\n" : "") + "211 End\r\n");
                return;
            case "AUTH":
                authTls(arg);
                return;
            case "PBSZ":
                reply(tlsControl && arg.equals("0") ? 200 : 503, tlsControl && arg.equals("0") ? "PBSZ=0" : "TLS required");
                return;
            case "PROT":
                if (!tlsControl) {
                    reply(503, "TLS required");
                    return;
                }
                if (arg.equalsIgnoreCase("P")) {
                    protectData = true;
                    reply(200, "Data protected");
                } else reply(536, "PROT P is required");
                return;
            case "CCC":
                reply(534, "Downgrading TLS not supported");
                return;
            case "USER":
                attemptedUser = arg;
                loggedIn = false;
                reply(331, "Password required");
                return;
            case "PASS":
                login(arg);
                return;
            case "SYST":
                reply(215, "UNIX Type: L8");
                return;
            case "OPTS":
                reply(arg.toUpperCase(Locale.ROOT).startsWith("UTF8") ? 200 : 501, "UTF8 enabled");
                return;
            case "CLNT":
                reply(200, "OK");
                return;
            case "NOOP":
                reply(200, "OK");
                return;
            case "QUIT":
                reply(221, "Goodbye");
                close();
                return;
        }
        if (!loggedIn) {
            reply(530, "Please login");
            return;
        }
        switch (cmd) {
            case "PWD":
            case "XPWD":
                reply(257, "\"" + cwd.replace("\"", "\"\"") + "\" is current directory");
                break;
            case "CWD":
            case "XCWD":
                changeDir(arg);
                break;
            case "CDUP":
            case "XCUP":
                changeDir("..");
                break;
            case "TYPE":
                reply(arg.equalsIgnoreCase("I") || arg.equalsIgnoreCase("A") ? 200 : 504, "Type set");
                break;
            case "STRU":
                reply(arg.equalsIgnoreCase("F") ? 200 : 504, "File structure");
                break;
            case "MODE":
                reply(arg.equalsIgnoreCase("S") ? 200 : 504, "Stream mode");
                break;
            case "ALLO":
                reply(202, "No allocation necessary");
                break;
            case "PASV":
                enterPassive(false);
                break;
            case "EPSV":
                enterPassive(true);
                break;
            case "PORT":
                enterActive(arg, false);
                break;
            case "EPRT":
                enterActive(arg, true);
                break;
            case "LIST":
            case "NLST":
            case "MLSD":
                listing(cmd, arg);
                break;
            case "SIZE":
                size(arg);
                break;
            case "MDTM":
                modTime(arg);
                break;
            case "REST":
                rest(arg);
                break;
            case "RETR":
                retrieve(arg);
                break;
            case "STOR":
                store(arg);
                break;
            case "APPE":
                reply(502, "Append not supported");
                break;
            case "DELE":
                operation("delete", arg);
                break;
            case "RMD":
            case "XRMD":
                operation("rmdir", arg);
                break;
            case "MKD":
            case "XMKD":
                operation("mkdir", arg);
                break;
            case "RNFR":
                operation("rnfr", arg);
                break;
            case "RNTO":
                operation("rnto", arg);
                break;
            case "STAT":
                reply(211, "Connected; server online");
                break;
            default:
                reply(502, "Command not implemented");
        }
    }

    private void operation(String command, String arg) throws Exception {
        String permAction = command.equals("rnfr") || command.equals("rnto") ? "rename" : command;
        int logCode = DbHelper.LOG_RENAME;
        switch (command) {
            case "delete": logCode = DbHelper.LOG_DELETE; break;
            case "rmdir": logCode = DbHelper.LOG_RMDIR; break;
            case "mkdir": logCode = DbHelper.LOG_MKDIR; break;
            case "rnfr":
            case "rnto": logCode = DbHelper.LOG_RENAME; break;
        }
        String path = arg;
        try {
            path = server.fs.normalize(cwd, arg);
        } catch (Exception ignored) {}

        if (!can(permAction)) {
            server.db.log(logCode, ip(), user, path, "denied", "Operation denied (" + command + ")");
            reply(550, "Operation denied");
            return;
        }

        String logMsg = path;
        try {
            switch (command) {
                case "delete":
                    server.fs.delete(path, false);
                    logMsg = "Deleted file: " + path;
                    break;
                case "rmdir":
                    server.fs.delete(path, true);
                    logMsg = "Removed folder: " + path;
                    break;
                case "mkdir":
                    server.fs.mkdir(path);
                    logMsg = "Created folder: " + path;
                    break;
                case "rnfr":
                    server.fs.resolve(path);
                    renameFrom = path;
                    reply(350, "Rename target accepted");
                    return;
                case "rnto":
                    if (renameFrom == null) {
                        server.db.log(logCode, ip(), user, path, "failed", "RNFR required");
                        reply(503, "RNFR required");
                        return;
                    }
                    String oldPath = renameFrom;
                    server.fs.rename(renameFrom, path);
                    renameFrom = null;
                    logMsg = "Renamed " + oldPath + " -> " + path;
                    break;
            }
            server.db.log(logCode, ip(), user, path, "ok", logMsg);
            reply(250, "Operation completed");
        } catch (Exception e) {
            server.db.log(logCode, ip(), user, path, "failed", "Operation failed: " + safeMessage(e.getMessage()));
            reply(550, "Operation failed: " + safeMessage(e.getMessage()));
        }
    }

    private void authTls(String arg) throws Exception {
        if (!server.config.ftps || !arg.equalsIgnoreCase("TLS")) {
            reply(502, "TLS not configured");
            return;
        }
        if (tlsControl) {
            reply(503, "Already encrypted");
            return;
        }
        reply(234, "Proceed with TLS negotiation");
        SSLSocket ssl = (SSLSocket) server.tlsContext().getSocketFactory().createSocket(control,
                control.getInetAddress().getHostAddress(), control.getPort(), true);
        ssl.setUseClientMode(false);
        ssl.setEnabledProtocols(new String[]{"TLSv1.2", "TLSv1.3"});
        ssl.startHandshake();
        control = ssl;
        tlsControl = true;
        initStreams();
    }

    private void login(String pass) throws Exception {
        if (server.isBlocked(ip())) {
            reply(421, "Too many login attempts");
            close();
            return;
        }
        boolean guest = server.config.anonymous && attemptedUser.equalsIgnoreCase("anonymous");
        ServerConfig.UserAccount extra = server.config.account(attemptedUser);
        boolean correct = guest || (attemptedUser.equals(server.config.username) &&
                MessageDigest.isEqual(pass.getBytes(StandardCharsets.UTF_8), server.config.password.getBytes(StandardCharsets.UTF_8))) ||
                (extra != null && MessageDigest.isEqual(pass.getBytes(StandardCharsets.UTF_8), extra.password.getBytes(StandardCharsets.UTF_8)));
        if (!correct) {
            server.failed(ip());
            server.db.log(DbHelper.LOG_LOGIN_FAILED, ip(), attemptedUser, null, "denied",
                    "Invalid login from " + ip() + " · user: " + safeMessage(attemptedUser) + " · pass: " + safeMessage(pass));
            reply(530, "Login incorrect");
            return;
        }
        server.succeeded(ip());
        loggedIn = true;
        user = guest ? "anonymous" : attemptedUser;
        account = guest ? null : extra;
        server.db.auth(id, user);
        server.db.log(DbHelper.LOG_LOGIN_SUCCESS, ip(), user, null, "ok", "Authenticated");
        reply(230, "Login successful");
        server.changed();
    }

    private boolean guest() {
        return user.equals("anonymous");
    }

    private boolean can(String action) {
        return server.config.permitted(action, account, guest());
    }

    private boolean guestPrivate(String path) {
        return guest() && !can("upload") && server.fs.isShadowUploadPath(path);
    }

    private boolean hiddenUploadFile(String path, DocumentFile file) {
        return file.isFile() && server.fs.isShadowUploadPath(path) && !server.isVisibleInUploads(path, file.lastModified());
    }

    private void changeDir(String path) throws Exception {
        String target = path;
        try {
            target = server.fs.normalize(cwd, path);
        } catch (Exception ignored) {}
        if (!can("cwd")) {
            server.db.log(DbHelper.LOG_COMMAND_REJECTED, ip(), user, target, "denied", "Directory navigation disabled");
            reply(550, "Directory navigation disabled");
            return;
        }
        if (guestPrivate(target)) {
            reply(550, "Folder not available");
            return;
        }
        if (!server.fs.isDirectory(target)) {
            reply(550, "Not a directory");
            return;
        }
        cwd = target;
        reply(250, "Directory changed");
    }

    private void size(String path) throws Exception {
        String p = server.fs.normalize(cwd, path);
        if (guestPrivate(p)) {
            reply(550, "File not available");
            return;
        }
        DocumentFile file = server.fs.resolve(p);
        if (!file.isFile() || hiddenUploadFile(p, file)) {
            reply(550, "Not a file");
            return;
        }
        reply(213, String.valueOf(file.length()));
    }

    private void modTime(String path) throws Exception {
        String p = server.fs.normalize(cwd, path);
        if (guestPrivate(p)) {
            reply(550, "File not available");
            return;
        }
        DocumentFile file = server.fs.resolve(p);
        if (hiddenUploadFile(p, file)) {
            reply(550, "File not available");
            return;
        }
        reply(213, DateTimeFormatter.ofPattern("yyyyMMddHHmmss").withZone(ZoneOffset.UTC)
                .format(Instant.ofEpochMilli(file.lastModified())));
    }

    private void rest(String arg) throws Exception {
        if (!can("resume")) {
            server.db.log(DbHelper.LOG_COMMAND_REJECTED, ip(), user, null, "denied", "Resume not permitted");
            reply(550, "Resume not permitted");
            return;
        }
        long n = Long.parseLong(arg);
        if (n < 0) throw new Exception("Invalid offset");
        rest = n;
        reply(350, "Restart offset accepted");
    }

    private void clearPassive() {
        try {
            if (passive != null) passive.close();
        } catch (Exception ignored) {
        }
        passive = null;
    }

    private void enterPassive(boolean extended) throws Exception {
        clearPassive();
        active = null;
        InetAddress bindAddress = control.getLocalAddress();
        for (int p = server.config.passiveFrom; p <= server.config.passiveTo; p++) {
            try {
                passive = new ServerSocket(p, 1, bindAddress);
                break;
            } catch (IOException ignored) {
            }
        }
        if (passive == null) {
            reply(425, "No passive port available");
            return;
        }
        passive.setSoTimeout(20000);
        if (extended) {
            reply(229, "Entering Extended Passive Mode (|||" + passive.getLocalPort() + "|)");
            return;
        }
        if (!(bindAddress instanceof Inet4Address)) {
            clearPassive();
            reply(522, "Use EPSV for IPv6");
            return;
        }
        byte[] a = bindAddress.getAddress();
        int port = passive.getLocalPort();
        reply(227, String.format(Locale.ROOT, "Entering Passive Mode (%d,%d,%d,%d,%d,%d)",
                a[0] & 255, a[1] & 255, a[2] & 255, a[3] & 255, port / 256, port % 256));
    }

    private void enterActive(String arg, boolean eprt) throws Exception {
        clearPassive();
        InetAddress address;
        int port;
        if (eprt) {
            if (arg.length() < 5) throw new Exception("Malformed EPRT");
            char sep = arg.charAt(0);
            String[] p = arg.split(java.util.regex.Pattern.quote(String.valueOf(sep)), -1);
            if (p.length != 5) throw new Exception("Malformed EPRT");
            address = InetAddress.getByName(p[2]);
            port = Integer.parseInt(p[3]);
        } else {
            String[] p = arg.split(",");
            if (p.length != 6) throw new Exception("Malformed PORT");
            byte[] b = new byte[4];
            for (int i = 0; i < 4; i++) {
                int v = Integer.parseInt(p[i]);
                if (v < 0 || v > 255) throw new Exception("Invalid PORT");
                b[i] = (byte) v;
            }
            address = InetAddress.getByAddress(b);
            int high = Integer.parseInt(p[4]), low = Integer.parseInt(p[5]);
            port = high * 256 + low;
        }
        if (!address.equals(control.getInetAddress()) || port < 1024 || port > 65535) {
            reply(501, "Data endpoint must match control client");
            return;
        }
        active = new InetSocketAddress(address, port);
        reply(200, "Active endpoint set");
    }

    private Socket dataSocket() throws Exception {
        if (server.config.ftps && !protectData) throw new Exception("PBSZ 0 and PROT P required");
        Socket result;
        if (passive != null) {
            ServerSocket p = passive;
            passive = null;
            try {
                result = p.accept();
            } finally {
                p.close();
            }
            if (!result.getInetAddress().equals(control.getInetAddress())) {
                result.close();
                throw new Exception("Data peer mismatch");
            }
        } else if (active != null) {
            result = new Socket();
            result.connect(active, 20000);
            active = null;
        } else throw new Exception("Use PASV/EPSV or PORT/EPRT first");
        result.setSoTimeout(30000);
        if (server.config.ftps) {
            SSLSocket ssl = (SSLSocket) server.tlsContext().getSocketFactory().createSocket(result,
                    result.getInetAddress().getHostAddress(), result.getPort(), true);
            ssl.setUseClientMode(false);
            ssl.setEnabledProtocols(new String[]{"TLSv1.2", "TLSv1.3"});
            ssl.startHandshake();
            result = ssl;
        }
        data = result;
        return result;
    }

    private void listing(String mode, String arg) throws Exception {
        String request = arg.isBlank() ? cwd : arg;
        // Many FTP clients send LIST -al; do not parse it as a file path.
        if (request.startsWith("-")) request = cwd;
        String path = request;
        try {
            path = server.fs.normalize(cwd, request);
        } catch (Exception ignored) {}
        if (!can("list")) {
            server.db.log(DbHelper.LOG_COMMAND_REJECTED, ip(), user, path, "denied", "Listing disabled");
            reply(550, "Listing disabled");
            return;
        }
        if (guestPrivate(path)) {
            reply(550, "Directory not available");
            return;
        }
        List<SafVfs.Entry> entries = server.fs.list(path);
        if (!server.transfers.tryAcquire()) {
            reply(450, "Too many transfers");
            return;
        }
        try {
            reply(150, "Opening data connection");
            try (Socket s = dataSocket(); OutputStream out = s.getOutputStream()) {
                for (SafVfs.Entry e : entries) {
                    if (e.name.startsWith(".ftp-part-") || (guest() && !can("upload") && server.fs.isShadowUploadPath("/" + e.name)))
                        continue;
                    String item;
                    if (mode.equals("NLST")) item = e.name + "\r\n";
                    else if (mode.equals("MLSD"))
                        item = "type=" + (e.dir ? "dir" : "file") + ";size=" + e.size + ";modify=" + ftpTime(e.modified) + "; " + e.name + "\r\n";
                    else item = (e.dir ? "drwxr-xr-x" : "-rw-r--r--") + " 1 ftp ftp " + e.size + " Jan 01 00:00 " + e.name + "\r\n";
                    out.write(item.getBytes(StandardCharsets.UTF_8));
                }
                out.flush();
            }
            reply(226, "Directory transfer complete");
        } finally {
            data = null;
            server.transfers.release();
        }
    }

    private String ftpTime(long ms) {
        return DateTimeFormatter.ofPattern("yyyyMMddHHmmss")
                .withZone(ZoneOffset.UTC).format(Instant.ofEpochMilli(ms > 0 ? ms : System.currentTimeMillis()));
    }

    private void transferEvent(boolean force) {
        long now = SystemClock.elapsedRealtime();
        if (!force && now - lastEvent < 400) return;
        lastEvent = now;
        Map<String, Object> e = new HashMap<>();
        e.put("id", id);
        e.put("filename", transferFile);
        e.put("direction", transferDirection);
        e.put("bytes", transferBytes);
        e.put("size", transferSize);
        e.put("ip", ip());
        e.put("started", transferStarted);
        long elapsed = Math.max(1, System.currentTimeMillis() - transferStarted);
        e.put("elapsedMs", elapsed);
        e.put("speedBytesPerSecond", (transferBytes * 1000L) / elapsed);
        server.event("transfer", e);
    }

    private void retrieve(String path) throws Exception {
        String full = path;
        try {
            full = server.fs.normalize(cwd, path);
        } catch (Exception ignored) {}
        if (!can("download")) {
            server.db.log(DbHelper.LOG_DOWNLOAD, ip(), user, full, "denied", "Download denied");
            reply(550, "Download denied");
            return;
        }
        if (guestPrivate(full)) {
            reply(550, "File not available");
            return;
        }
        DocumentFile f = server.fs.resolve(full);
        if (!f.isFile() || hiddenUploadFile(full, f)) {
            reply(550, "Not a file");
            return;
        }
        long offset = rest;
        rest = 0;
        long size = f.length();
        if (offset > size) {
            reply(551, "Invalid restart offset");
            return;
        }
        if (!server.transfers.tryAcquire()) {
            reply(450, "Too many transfers");
            return;
        }
        transferFile = full;
        transferDirection = "download";
        transferBytes = offset;
        transferSize = size;
        transferStarted = System.currentTimeMillis();
        cancelled = false;
        long count = 0;
        String outcome = "failed";
        try (InputStream in = server.fs.read(full, offset)) {
            reply(150, "Opening binary data connection (" + size + " bytes)");
            transferEvent(true);
            try (Socket s = dataSocket(); OutputStream out = s.getOutputStream()) {
                byte[] buf = new byte[65536];
                int n;
                while ((n = in.read(buf)) != -1) {
                    if (cancelled) throw new IOException("Cancelled");
                    out.write(buf, 0, n);
                    count += n;
                    transferBytes += n;
                    throttle(server.config.downloadBytesPerSecond, count);
                    transferEvent(false);
                }
                out.flush();
            }
            downloaded += count;
            server.addDownloaded(count);
            outcome = "ok";
            reply(226, "Transfer complete");
        } catch (Exception e) {
            if (cancelled) {
                outcome = "cancelled";
                reply(550, "Transfer cancelled by server");
            } else {
                reply(426, "Transfer interrupted");
            }
        } finally {
            server.db.transfer(id, full, "download", count, outcome);
            server.db.log(DbHelper.LOG_DOWNLOAD, ip(), user, full, outcome, "Downloaded " + full + " (" + count + " bytes)");
            transferFile = "";
            transferEvent(true);
            server.transfers.release();
            data = null;
            server.changed();
        }
    }

    private void throttle(long bytesPerSec, long count) throws InterruptedException {
        if (bytesPerSec <= 0) return;
        long due = (count * 1000L) / bytesPerSec;
        long elapsed = System.currentTimeMillis() - transferStarted;
        if (due > elapsed) Thread.sleep(Math.min(1000, due - elapsed));
    }

    private void store(String path) throws Exception {
        String full = path;
        try {
            full = server.fs.normalize(cwd, path);
        } catch (Exception ignored) {}
        if (!can("upload")) {
            server.db.log(DbHelper.LOG_UPLOAD, ip(), user, full, "denied", "Upload denied");
            reply(550, "Upload denied");
            return;
        }
        // If client is in root (or shared only files and hasn't entered a folder), store in shadow Upload folder.
        if (full.lastIndexOf('/') == 0 && server.config.uploadFolder == null) {
            reply(550, "Upload folder not configured");
            return;
        }
        if (!server.transfers.tryAcquire()) {
            reply(450, "Too many transfers");
            return;
        }
        long offset = rest;
        rest = 0;
        transferFile = full;
        transferDirection = "upload";
        transferBytes = offset;
        transferSize = 0;
        transferStarted = System.currentTimeMillis();
        cancelled = false;
        long count = 0;
        String outcome = "failed";
        String policy = can("overwrite") ? server.config.overwrite : "reject";
        server.fs.ensureFreeSpace(full, 1024 * 1024);
        try (SafVfs.Upload upload = server.fs.stage(full, policy, offset)) {
            reply(150, "Opening binary data connection");
            transferEvent(true);
            try (Socket s = dataSocket(); InputStream in = s.getInputStream()) {
                byte[] buf = new byte[65536];
                int n;
                while ((n = in.read(buf)) != -1) {
                    if (cancelled) throw new IOException("Cancelled");
                    if (server.config.maxUploadBytes > 0 && offset + count + n > server.config.maxUploadBytes)
                        throw new IOException("Upload size limit exceeded");
                    if ((count & ((8L * 1024 * 1024) - 1)) < 65536) server.fs.ensureFreeSpace(full, n);
                    upload.out.write(buf, 0, n);
                    count += n;
                    transferBytes = offset + count;
                    throttle(server.config.uploadBytesPerSecond, count);
                    transferEvent(false);
                }
            }
            String committedName = upload.commit();
            int lastSlash = full.lastIndexOf('/');
            String parentDir = lastSlash <= 0 ? "" : full.substring(0, lastSlash);
            String committedPath = parentDir + "/" + committedName;
            if (lastSlash == 0) server.recordSessionUpload(committedPath);
            uploaded += count;
            server.addUploaded(count);
            outcome = "ok";
            reply(226, "Transfer complete");
        } catch (Exception e) {
            if (cancelled) {
                outcome = "cancelled";
                reply(550, "Transfer cancelled by server");
            } else if (e.getMessage() != null && e.getMessage().contains("Upload size limit exceeded")) {
                reply(552, safeMessage(e.getMessage()));
            } else {
                reply(426, "Upload failed: " + safeMessage(e.getMessage()));
            }
        } finally {
            server.db.transfer(id, full, "upload", count, outcome);
            server.db.log(DbHelper.LOG_UPLOAD, ip(), user, full, outcome, "Uploaded " + full + " (" + count + " bytes)");
            transferFile = "";
            transferEvent(true);
            server.transfers.release();
            data = null;
            server.changed();
        }
    }

    public void cancelTransfer() {
        cancelled = true;
        try {
            if (data != null) data.close();
        } catch (Exception ignored) {
        }
    }

    @Override
    public void close() {
        closed = true;
        cancelTransfer();
        clearPassive();
        try {
            control.close();
        } catch (Exception ignored) {
        }
    }
}
