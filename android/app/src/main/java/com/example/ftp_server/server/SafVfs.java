package com.example.ftp_server.server;

import com.example.ftp_server.config.PathPolicy;
import com.example.ftp_server.config.ServerConfig;
import com.example.ftp_server.events.NativeEvents;

import android.content.Context;
import android.net.Uri;
import android.os.ParcelFileDescriptor;

import androidx.documentfile.provider.DocumentFile;

import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.List;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Map;

/**
 * Only accesses persistently granted SAF URIs. Never exposes host storage paths.
 */
public final class SafVfs {
    private final Context ctx;
    private final ServerConfig config;
    private final FtpServer server;

    public SafVfs(Context c, ServerConfig cfg, FtpServer srv) {
        ctx = c;
        config = cfg;
        server = srv;
    }

    public static String normalize(String cwd, String path) throws Exception {
        return PathPolicy.normalize(cwd, path);
    }

    public boolean isSharedName(String name) {
        for (ServerConfig.Share s : config.shares) if (s.name.equals(name)) return true;
        return false;
    }

    public boolean isShadowUploadPath(String path) {
        if (config.uploadFolder == null || path == null || path.equals("/")) return false;
        return path.lastIndexOf('/') == 0 && !isSharedName(path.substring(1));
    }

    private ServerConfig.Share shareFor(String path) throws Exception {
        String[] p = path.substring(1).split("/");
        for (ServerConfig.Share s : config.shares) if (s.name.equals(p[0])) return s;
        if (p.length == 1 && config.uploadFolder != null) return config.uploadFolder;
        throw new Exception("Not shared");
    }

    private DocumentFile base(ServerConfig.Share s) throws Exception {
        Uri uri = Uri.parse(s.uri);
        DocumentFile doc = s.tree ? DocumentFile.fromTreeUri(ctx, uri) : DocumentFile.fromSingleUri(ctx, uri);
        if (doc == null || !doc.exists()) throw new Exception("Shared item missing or permission revoked");
        return doc;
    }

    private DocumentFile tryBase(ServerConfig.Share s) {
        try {
            Uri uri = Uri.parse(s.uri);
            DocumentFile doc = s.tree ? DocumentFile.fromTreeUri(ctx, uri) : DocumentFile.fromSingleUri(ctx, uri);
            if (doc != null && doc.exists()) return doc;
        } catch (Exception ignored) {
        }
        return null;
    }

    private void notifySharesRemoved(List<String> uris) {
        if (uris == null || uris.isEmpty()) return;
        Map<String, Object> evt = new HashMap<>();
        evt.put("type", "sharesRemoved");
        evt.put("uris", uris);
        NativeEvents.send(evt);
    }

    private void pruneMissingShares() {
        List<String> removed = new ArrayList<>();
        for (ServerConfig.Share s : config.shares) {
            if (tryBase(s) == null) {
                config.shares.remove(s);
                removed.add(s.uri);
            }
        }
        if (!removed.isEmpty()) notifySharesRemoved(removed);
    }

    public boolean isRoot(String path) {
        return path.equals("/");
    }

    public DocumentFile resolve(String path) throws Exception {
        if (isRoot(path)) return null;
        String[] p = path.substring(1).split("/");
        for (ServerConfig.Share s : config.shares) {
            if (s.name.equals(p[0])) {
                DocumentFile doc = tryBase(s);
                if (doc == null) {
                    config.shares.remove(s);
                    List<String> removed = new ArrayList<>();
                    removed.add(s.uri);
                    notifySharesRemoved(removed);
                    throw new Exception("Not found");
                }
                if (p.length > 1 && !s.tree) throw new Exception("Shared file is not a folder");
                for (int i = 1; i < p.length; i++) {
                    if (!doc.isDirectory()) throw new Exception("Not a directory");
                    doc = doc.findFile(p[i]);
                    if (doc == null || !doc.exists()) throw new Exception("Not found");
                }
                return doc;
            }
        }
        if (p.length == 1 && config.uploadFolder != null) {
            DocumentFile rootUpload = base(config.uploadFolder);
            DocumentFile doc = rootUpload.findFile(p[0]);
            if (doc == null || !doc.exists()) throw new Exception("Not found");
            return doc;
        }
        throw new Exception("Not shared");
    }

    public DocumentFile parent(String path) throws Exception {
        int i = path.lastIndexOf('/');
        if (i <= 0) {
            if (isShadowUploadPath(path)) {
                DocumentFile p = base(config.uploadFolder);
                if (!p.isDirectory() || !p.canWrite()) throw new Exception("Upload folder is not writable");
                return p;
            }
            throw new Exception("Root is read-only");
        }
        DocumentFile p = resolve(path.substring(0, i));
        if (p == null || !p.isDirectory() || !p.canWrite()) throw new Exception("Directory is not writable");
        return p;
    }

    public String leaf(String path) {
        return path.substring(path.lastIndexOf('/') + 1);
    }

    public boolean isDirectory(String path) throws Exception {
        return isRoot(path) || resolve(path).isDirectory();
    }

    public List<Entry> list(String path) throws Exception {
        List<Entry> out = new ArrayList<>();
        if (isRoot(path)) {
            List<String> removed = new ArrayList<>();
            for (ServerConfig.Share s : config.shares) {
                DocumentFile d = tryBase(s);
                if (d == null) {
                    config.shares.remove(s);
                    removed.add(s.uri);
                    continue;
                }
                out.add(new Entry(s.name, d.isDirectory(), d.length(), d.lastModified()));
            }
            if (!removed.isEmpty()) notifySharesRemoved(removed);
            if (config.uploadFolder != null) {
                DocumentFile d = base(config.uploadFolder);
                if (d.isDirectory()) for (DocumentFile f : d.listFiles()) {
                    String n = f.getName();
                    if (n != null && !f.isDirectory() && !n.contains("\r") && !n.contains("\n") && !n.startsWith(".ftp-part-") && !isSharedName(n)) {
                        if (server == null || server.isVisibleInUploads("/" + n, f.lastModified())) {
                            out.add(new Entry(n, false, f.length(), f.lastModified()));
                        }
                    }
                }
            }
        } else {
            DocumentFile d = resolve(path);
            if (d.isDirectory()) for (DocumentFile f : d.listFiles()) {
                String n = f.getName();
                if (n != null && !n.contains("\r") && !n.contains("\n") && !n.startsWith(".ftp-part-")) {
                    out.add(new Entry(n, f.isDirectory(), f.length(), f.lastModified()));
                }
            }
            else out.add(new Entry(leaf(path), false, d.length(), d.lastModified()));
        }
        return out;
    }

    public InputStream read(String path, long offset) throws Exception {
        DocumentFile d = resolve(path);
        if (!d.isFile()) throw new Exception("Not a file");
        ParcelFileDescriptor p = ctx.getContentResolver().openFileDescriptor(d.getUri(), "r");
        if (p == null) throw new Exception("Cannot open file");
        FileInputStream in = new FileInputStream(p.getFileDescriptor());
        // A raw descriptor supports seek for ordinary documents; nonseekable providers reject it.
        try {
            in.getChannel().position(offset);
        } catch (Exception e) {
            in.close();
            p.close();
            throw new Exception("Provider does not support seeking");
        }
        return new InputStream() {
            public int read() throws java.io.IOException {
                return in.read();
            }

            public int read(byte[] b, int o, int l) throws java.io.IOException {
                return in.read(b, o, l);
            }

            public void close() throws java.io.IOException {
                try {
                    in.close();
                } finally {
                    p.close();
                }
            }
        };
    }

    /**
     * Preflight capacity for primary local SAF volumes; remote/other providers do not report free space.
     * Stream writes remain authoritative and can fail when a provider runs out of space.
     */
    public void ensureFreeSpace(String virtualPath, long upcomingBytes) throws Exception {
        ServerConfig.Share share = shareFor(virtualPath);
        Uri uri = Uri.parse(share.uri);
        if (!"com.android.externalstorage.documents".equals(uri.getAuthority())) return;
        String root = android.provider.DocumentsContract.getTreeDocumentId(uri);
        if (!root.startsWith("primary:")) return;
        android.os.StatFs fs = new android.os.StatFs(android.os.Environment.getExternalStorageDirectory().getAbsolutePath());
        if (fs.getAvailableBytes() < upcomingBytes + 10L * 1024 * 1024)
            throw new Exception("Not enough free space for upload");
    }

    public void delete(String path, boolean directory) throws Exception {
        if (path.equals("/")) throw new Exception("Cannot remove shared root");
        boolean topLevel = path.split("/").length <= 2 && !isShadowUploadPath(path);
        if (topLevel && directory) throw new Exception("Cannot remove shared folder root");
        ServerConfig.Share topShare = null;
        if (topLevel) {
            String name = path.substring(1);
            for (ServerConfig.Share s : config.shares) {
                if (s.name.equals(name)) {
                    topShare = s;
                    break;
                }
            }
            if (topShare != null && topShare.tree) throw new Exception("Cannot remove shared folder root");
        }
        DocumentFile doc = resolve(path);
        if (doc.isDirectory() != directory || !doc.delete()) throw new Exception("Cannot remove item");
        if (topShare != null) {
            config.shares.remove(topShare);
            List<String> removed = new ArrayList<>();
            removed.add(topShare.uri);
            notifySharesRemoved(removed);
        }
        pruneMissingShares();
    }

    public void mkdir(String path) throws Exception {
        DocumentFile p = parent(path);
        if (p.findFile(leaf(path)) != null || p.createDirectory(leaf(path)) == null) throw new Exception("Cannot create directory");
    }

    public void rename(String from, String to) throws Exception {
        boolean shadowPair = isShadowUploadPath(from) && isShadowUploadPath(to);
        if (!shadowPair && (from.split("/").length <= 2 || to.split("/").length <= 2 || !from.substring(0, from.lastIndexOf('/')).equals(to.substring(0, to.lastIndexOf('/')))))
            throw new Exception("Rename must remain within the same folder");
        DocumentFile p = parent(to);
        if (p.findFile(leaf(to)) != null || !resolve(from).renameTo(leaf(to))) throw new Exception("Rename failed");
    }

    /**
     * Deterministic per-target staging document allows REST+STOR re-entry after interruptions.
     * SAF provider must support read/write seeking. Never edit the committed file in place.
     */
    public Upload stage(String path, String policy, long offset) throws Exception {
        DocumentFile p = parent(path);
        String name = leaf(path);
        if (name.startsWith(".") || name.equals("..") || name.isEmpty()) throw new Exception("Invalid upload name");
        DocumentFile prior = p.findFile(name);
        if (prior != null && (prior.isDirectory() || policy.equals("reject")) && offset == 0)
            throw new Exception("File already exists");
        String stageName = ".ftp-part-" + Integer.toHexString(path.hashCode()) + "-" + name;
        DocumentFile tmp = p.findFile(stageName);
        if (offset == 0 && tmp != null) {
            tmp.delete();
            tmp = null;
        }
        if (offset > 0 && (tmp == null || tmp.length() != offset)) throw new Exception("No matching incomplete upload for REST offset");
        if (tmp == null) tmp = p.createFile("application/octet-stream", stageName);
        if (tmp == null) throw new Exception("Cannot create staging file");
        ParcelFileDescriptor fd = ctx.getContentResolver().openFileDescriptor(tmp.getUri(), "rw");
        if (fd == null) throw new Exception("Cannot open temporary upload");
        FileOutputStream out = new FileOutputStream(fd.getFileDescriptor());
        try {
            out.getChannel().position(offset);
        } catch (Exception e) {
            out.close();
            fd.close();
            throw new Exception("Storage provider does not support seekable uploads");
        }
        return new Upload(p, tmp, prior, name, out, fd, policy, offset);
    }

    public void cleanupStaleUploads(long olderThan) throws Exception {
        List<String> removed = new ArrayList<>();
        for (ServerConfig.Share share : config.shares) {
            DocumentFile d = tryBase(share);
            if (d == null) {
                config.shares.remove(share);
                removed.add(share.uri);
                continue;
            }
            if (share.tree) cleanupTree(d, olderThan, 0);
        }
        if (!removed.isEmpty()) notifySharesRemoved(removed);
        if (config.uploadFolder != null) cleanupTree(base(config.uploadFolder), olderThan, 0);
    }

    private void cleanupTree(DocumentFile dir, long cutoff, int depth) {
        if (depth > 10 || !dir.isDirectory()) return;
        for (DocumentFile item : dir.listFiles()) {
            String n = item.getName();
            if (n != null && n.startsWith(".ftp-part-") && item.lastModified() > 0 && item.lastModified() < cutoff) {
                item.delete();
            } else if (item.isDirectory()) cleanupTree(item, cutoff, depth + 1);
        }
    }

    public static final class Entry {
        public final String name;
        public final boolean dir;
        public final long size;
        public final long modified;

        public Entry(String name, boolean dir, long size, long modified) {
            this.name = name;
            this.dir = dir;
            this.size = size;
            this.modified = modified;
        }
    }

    final class Upload implements AutoCloseable {
        final FileOutputStream out;
        public final long offset;
        private final DocumentFile parent, tmp, prior;
        private final String name, policy;
        private final ParcelFileDescriptor fd;
        private boolean done;

        public Upload(DocumentFile p, DocumentFile t, DocumentFile previous, String n, FileOutputStream o, ParcelFileDescriptor f, String mode, long offset) {
            parent = p;
            tmp = t;
            prior = previous;
            name = n;
            out = o;
            fd = f;
            policy = mode;
            this.offset = offset;
        }

        public String commit() throws Exception {
            out.flush();
            out.getFD().sync();
            out.close();
            fd.close();
            String target = name;
            if (prior != null) {
                if (policy.equals("rename")) {
                    int i = 2;
                    while (parent.findFile(target) != null) target = name + " (" + (i++) + ")";
                } else if (policy.equals("overwrite")) {
                    // Not transactionally atomic on SAF: providers do not support replace-rename.
                    if (!prior.delete()) throw new Exception("Cannot remove existing target");
                } else throw new Exception("File already exists");
            }
            if (!tmp.renameTo(target)) throw new Exception("Cannot finalize upload");
            done = true;
            return target;
        }

        @Override
        public void close() {
            try {
                out.close();
            } catch (Exception ignored) {
            }
            try {
                fd.close();
            } catch (Exception ignored) {
            }
            // Preserve incomplete staging for REST+STOR; cleanup is handled separately.
        }
    }
}
