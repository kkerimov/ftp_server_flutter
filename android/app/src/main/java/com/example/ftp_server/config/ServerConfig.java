package com.example.ftp_server.config;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

public final class ServerConfig {
    public final List<UserAccount> users = new ArrayList<>();
    public final List<Share> shares = new java.util.concurrent.CopyOnWriteArrayList<>();
    public int port, passiveFrom, passiveTo, maxClients, maxTransfers, idleSeconds;
    public String username, password, welcome, overwrite, uploadUri;
    public long maxUploadBytes, uploadBytesPerSecond, downloadBytesPerSecond;
    public String allowedCidrs, blockedCidrs;
    public volatile Share uploadFolder;
    public JSONObject anonymousPermissions;
    public boolean anonymous, upload, download, delete, rename, mkdir, rmdir, list, cwd, resume, includePreviousUploadFiles;
    public boolean ftps;
    public String pkcs12Uri, pkcs12Password;

    public static ServerConfig parse(String input) throws Exception {
        JSONObject j = new JSONObject(input);
        ServerConfig c = new ServerConfig();
        c.port = j.optInt("port", 2121);
        c.passiveFrom = j.optInt("passiveFrom", 30000);
        c.passiveTo = j.optInt("passiveTo", 30100);
        c.maxClients = Math.max(1, Math.min(20, j.optInt("maxClients", 1)));
        c.maxTransfers = Math.max(1, Math.min(10, j.optInt("maxTransfers", Math.max(2, c.maxClients))));
        c.idleSeconds = Math.max(30, Math.min(3600, j.optInt("idleSeconds", 300)));
        c.username = j.optString("username", "ftpuser");
        c.password = j.optString("password", "");
        c.anonymous = j.optBoolean("anonymous", false);
        c.upload = j.optBoolean("upload", true);
        c.download = j.optBoolean("download", true);
        c.anonymousPermissions = j.optJSONObject("anonymousPermissions");
        JSONObject permissions = j.optJSONObject("permissions");
        c.list = permissions == null || permissions.optBoolean("list", true);
        c.cwd = permissions == null || permissions.optBoolean("cwd", true);
        c.delete = permissions != null && permissions.optBoolean("delete", false);
        c.rename = permissions != null && permissions.optBoolean("rename", false);
        c.mkdir = permissions != null && permissions.optBoolean("mkdir", false);
        c.rmdir = permissions != null && permissions.optBoolean("rmdir", false);
        c.resume = permissions == null || permissions.optBoolean("resume", true);
        c.allowedCidrs = j.optString("allowedCidrs", "");
        c.blockedCidrs = j.optString("blockedCidrs", "");
        c.maxUploadBytes = Math.max(0L, j.optLong("maxUploadBytes", 0L));
        c.uploadBytesPerSecond = Math.max(0L, j.optLong("uploadBytesPerSecond", 0L));
        c.downloadBytesPerSecond = Math.max(0L, j.optLong("downloadBytesPerSecond", 0L));
        IpRules.parse(c.allowedCidrs);
        IpRules.parse(c.blockedCidrs);
        c.uploadFolder = parseUpload(j.optJSONObject("uploadFolder"));
        c.includePreviousUploadFiles = j.optBoolean("includePreviousUploadFiles", false);
        c.overwrite = j.optString("overwrite", "reject");
        if (!c.overwrite.equals("reject") && !c.overwrite.equals("overwrite") && !c.overwrite.equals("rename"))
            throw new IllegalArgumentException("Unsupported overwrite policy");
        JSONArray users = j.optJSONArray("users");
        if (users != null) {
            if (users.length() > 10) throw new IllegalArgumentException("Too many FTP accounts");
            for (int i = 0; i < users.length(); i++) {
                JSONObject item = users.getJSONObject(i);
                String name = item.optString("username", "");
                String password = item.optString("password", "");
                if (name.isEmpty() || password.isEmpty() || name.equalsIgnoreCase("anonymous") || name.equals(c.username))
                    throw new IllegalArgumentException("Invalid extra FTP account");
                for (UserAccount prior : c.users)
                    if (prior.username.equals(name)) throw new IllegalArgumentException("Duplicate FTP account");
                c.users.add(new UserAccount(name, password, item.optJSONObject("permissions") == null ? new JSONObject() : item.getJSONObject("permissions")));
            }
        }
        c.welcome = "Welcome to FTP & FTPS Server";
        c.ftps = j.optBoolean("ftps", false);
        c.pkcs12Uri = j.optString("pkcs12Uri", "");
        c.pkcs12Password = j.optString("pkcs12Password", "");
        if (c.port < 1024 || c.port > 65535) throw new IllegalArgumentException("Invalid FTP port");
        if (c.passiveFrom < 1024 || c.passiveTo > 65535 || c.passiveTo < c.passiveFrom ||
                c.passiveTo - c.passiveFrom > 2000) throw new IllegalArgumentException("Invalid passive range");
        if (c.username.isBlank() && !c.anonymous) throw new IllegalArgumentException("Username is required");
        if (c.password.isEmpty() && !c.anonymous) throw new IllegalArgumentException("Password is required");
        JSONArray a = j.optJSONArray("shares");
        c.replaceShares(a);
        if (c.shares.isEmpty() && c.uploadFolder == null) throw new IllegalArgumentException("Select shared content or an Upload folder");
        if (c.upload && c.uploadFolder == null) throw new IllegalArgumentException("Select a dedicated Upload folder");
        return c;
    }

    public static Share parseUpload(JSONObject j) throws Exception {
        if (j == null || j.optString("uri", "").isEmpty()) return null;
        if (!j.optBoolean("tree", false)) throw new IllegalArgumentException("Upload folder must be a folder");
        return new Share("Uploads", j.getString("uri"), true);
    }

    public UserAccount account(String username) {
        for (UserAccount u : users) if (u.username.equals(username)) return u;
        return null;
    }

    public boolean permitted(String operation, UserAccount account, boolean guest) {
        if (guest) {
            if (anonymousPermissions != null) {
                boolean def = operation.equals("upload") || operation.equals("download")
                        || operation.equals("delete") || operation.equals("list")
                        || operation.equals("cwd") || operation.equals("resume");
                return anonymousPermissions.optBoolean(operation, def);
            }
            switch (operation) {
                case "rename":
                case "mkdir":
                case "rmdir":
                case "overwrite":
                    return false;
            }
        }
        if (operation.equals("upload") && !upload) return false;
        if (operation.equals("download") && !download) return false;
        boolean fallback;
        switch (operation) {
            case "upload":
                fallback = upload;
                break;
            case "download":
                fallback = download;
                break;
            case "delete":
                fallback = delete;
                break;
            case "rename":
                fallback = rename;
                break;
            case "mkdir":
                fallback = mkdir;
                break;
            case "rmdir":
                fallback = rmdir;
                break;
            case "list":
                fallback = list;
                break;
            case "cwd":
                fallback = cwd;
                break;
            case "resume":
                fallback = resume;
                break;
            case "overwrite":
                fallback = overwrite.equals("overwrite");
                break;
            default:
                return false;
        }
        return account == null ? fallback : account.allows(operation, fallback);
    }

    public synchronized void setUploadFolder(String json) throws Exception {
        uploadFolder = json == null || json.isEmpty() ? null : parseUpload(new JSONObject(json));
    }

    public synchronized void replaceShares(JSONArray a) throws Exception {
        List<Share> next = new ArrayList<>();
        if (a != null) for (int i = 0; i < a.length(); i++) {
            JSONObject s = a.getJSONObject(i);
            String name = s.getString("name").trim();
            String uri = s.getString("uri");
            boolean tree = s.optBoolean("tree", true);
            if (name.isBlank() || name.equals(".") || name.equals("..") || name.contains("/") || name.contains("\\") || name.contains("\r") || name.contains("\n") ||
                    name.startsWith(".") || name.equalsIgnoreCase("Uploads"))
                throw new IllegalArgumentException("Invalid shared item name");
            for (Share previous : next)
                if (previous.name.equalsIgnoreCase(name))
                    throw new IllegalArgumentException("Duplicate share name: " + name);
            next.add(new Share(name, uri, tree));
        }
        shares.clear();
        shares.addAll(next);
    }

    public static final class UserAccount {
        public final String username, password;
        public final JSONObject permissions;

        public UserAccount(String username, String password, JSONObject permissions) {
            this.username = username;
            this.password = password;
            this.permissions = permissions;
        }

        public boolean allows(String permission, boolean fallback) {
            return permissions.optBoolean(permission, fallback);
        }
    }

    public static final class Share {
        public final String name, uri;
        public final boolean tree;

        public Share(String name, String uri, boolean tree) {
            this.name = name;
            this.uri = uri;
            this.tree = tree;
        }
    }
}
