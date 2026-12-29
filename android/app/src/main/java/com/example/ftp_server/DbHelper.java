package com.example.ftp_server;

import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;
import android.content.ContentValues;

import org.json.JSONArray;
import org.json.JSONObject;

final class DbHelper extends SQLiteOpenHelper {
    public static final int LOG_CLIENT_CONNECTED = 100;
    public static final int LOG_LOGIN_SUCCESS = 101;
    public static final int LOG_LOGIN_FAILED = 102;
    public static final int LOG_CLIENT_DISCONNECTED = 103;
    public static final int LOG_CLIENT_ERROR = 104;
    public static final int LOG_COMMAND_REJECTED = 105;

    public static final int LOG_DOWNLOAD = 200;
    public static final int LOG_UPLOAD = 201;
    public static final int LOG_DELETE = 202;
    public static final int LOG_RMDIR = 203;
    public static final int LOG_MKDIR = 204;
    public static final int LOG_RENAME = 205;

    public static final int LOG_SERVER_STARTED = 300;
    public static final int LOG_SERVER_STOPPED = 301;
    public static final int LOG_SERVER_ERROR = 302;
    public static final int LOG_CONNECTION_REJECTED = 303;
    public static final int LOG_NETWORK_CHANGED = 304;

    DbHelper(Context ctx) {
        super(ctx, "ftp_activity.db", null, 1);
    }

    @Override
    public void onCreate(SQLiteDatabase db) {
        db.execSQL("CREATE TABLE sessions(id TEXT PRIMARY KEY, ip TEXT NOT NULL, port INTEGER, username TEXT, started INTEGER NOT NULL, ended INTEGER, uploaded INTEGER DEFAULT 0, downloaded INTEGER DEFAULT 0)");
        db.execSQL("CREATE INDEX sessions_started ON sessions(started DESC)");
        db.execSQL("CREATE TABLE logs(id INTEGER PRIMARY KEY AUTOINCREMENT, time INTEGER NOT NULL, type TEXT, ip TEXT, username TEXT, path TEXT, result TEXT, message TEXT)");
        db.execSQL("CREATE INDEX logs_time ON logs(time DESC)");
        db.execSQL("CREATE INDEX logs_type_time ON logs(type,time DESC)");
        db.execSQL("CREATE INDEX logs_result_time ON logs(result,time DESC)");
        db.execSQL("CREATE TABLE transfers(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id TEXT, path TEXT, direction TEXT, bytes INTEGER, outcome TEXT, time INTEGER)");
        db.execSQL("CREATE INDEX transfers_time ON transfers(time DESC)");
        db.execSQL("CREATE INDEX transfers_session ON transfers(session_id)");
    }

    @Override
    public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {
        // Keep existing user data across DB upgrades.
        // Add non-destructive schema updates (ALTER TABLE / CREATE TABLE IF NOT EXISTS)
        // for each future version increment, e.g.:
        // if (oldVersion < 2) { ... }
    }

    synchronized void log(String type, String ip, String user, String path, String result, String message) {
        ContentValues v = new ContentValues();
        v.put("time", System.currentTimeMillis());
        v.put("type", type);
        v.put("ip", ip);
        v.put("username", user);
        v.put("path", path);
        v.put("result", result);
        v.put("message", message);
        getWritableDatabase().insert("logs", null, v);
    }

    synchronized void log(int type, String ip, String user, String path, String result, String message) {
        log(String.valueOf(type), ip, user, path, result, message);
    }

    synchronized void startSession(String id, String ip, int port) {
        ContentValues v = new ContentValues();
        v.put("id", id);
        v.put("ip", ip);
        v.put("port", port);
        v.put("started", System.currentTimeMillis());
        getWritableDatabase().insert("sessions", null, v);
    }

    synchronized void auth(String id, String user) {
        ContentValues v = new ContentValues();
        v.put("username", user);
        getWritableDatabase().update("sessions", v, "id=?", new String[]{id});
    }

    synchronized void endSession(String id, long uploaded, long downloaded) {
        ContentValues v = new ContentValues();
        v.put("ended", System.currentTimeMillis());
        v.put("uploaded", uploaded);
        v.put("downloaded", downloaded);
        getWritableDatabase().update("sessions", v, "id=?", new String[]{id});
    }

    synchronized void transfer(String session, String path, String direction, long bytes, String outcome) {
        ContentValues v = new ContentValues();
        v.put("session_id", session);
        v.put("path", path);
        v.put("direction", direction);
        v.put("bytes", bytes);
        v.put("outcome", outcome);
        v.put("time", System.currentTimeMillis());
        getWritableDatabase().insert("transfers", null, v);
    }

    synchronized JSONArray query(String table, int limit, int offset, String search) throws Exception {
        return queryFiltered(table, limit, offset, search, "", "", 0, 0);
    }

    synchronized JSONArray queryFiltered(String table, int limit, int offset, String search, String eventType, String status, long from, long to) throws Exception {
        if (!table.equals("logs") && !table.equals("sessions") && !table.equals("transfers"))
            throw new IllegalArgumentException("Bad table");
        if (table.equals("sessions")) {
            closeAllActiveSessions();
        }
        limit = Math.min(200, Math.max(1, limit));
        offset = Math.max(0, offset);
        java.util.ArrayList<String> conditions = new java.util.ArrayList<>();
        java.util.ArrayList<String> values = new java.util.ArrayList<>();
        if (search != null && !search.trim().isEmpty()) {
            String q = "%" + search + "%";
            if (table.equals("logs")) {
                conditions.add("(type LIKE ? OR ip LIKE ? OR username LIKE ? OR path LIKE ? OR message LIKE ?)");
                for (int i = 0; i < 5; i++) values.add(q);
            }
            if (table.equals("sessions")) {
                conditions.add("(ip LIKE ? OR username LIKE ?)");
                values.add(q);
                values.add(q);
            }
            if (table.equals("transfers")) {
                conditions.add("(path LIKE ? OR direction LIKE ?)");
                values.add(q);
                values.add(q);
            }
        }
        if (table.equals("logs")) {
            if (eventType != null && !eventType.isEmpty()) {
                conditions.add("type=?");
                values.add(eventType);
            }
            if (status != null && !status.isEmpty()) {
                conditions.add("result=?");
                values.add(status);
            }
            if (from > 0) {
                conditions.add("time>=?");
                values.add(String.valueOf(from));
            }
            if (to > 0) {
                conditions.add("time<=?");
                values.add(String.valueOf(to));
            }
        }
        String where = conditions.isEmpty() ? "" : " WHERE " + android.text.TextUtils.join(" AND ", conditions);
        String[] args = values.toArray(new String[0]);
        String order = table.equals("sessions") ? "started" : table.equals("logs") ? "time" : "time";
        JSONArray a = new JSONArray();
        try (Cursor c = getReadableDatabase().rawQuery("SELECT * FROM " + table + where + " ORDER BY " + order + " DESC LIMIT " + limit + " OFFSET " + offset, args)) {
            while (c.moveToNext()) {
                JSONObject o = new JSONObject();
                for (int i = 0; i < c.getColumnCount(); i++) {
                    String key = c.getColumnName(i);
                    if (c.isNull(i)) o.put(key, JSONObject.NULL);
                    else if (c.getType(i) == Cursor.FIELD_TYPE_INTEGER) o.put(key, c.getLong(i));
                    else o.put(key, c.getString(i));
                }
                a.put(o);
            }
        }
        return a;
    }

    synchronized String exportLogs(String format, String search, String type, String status, long from, long to) throws Exception {
        if (!format.equals("csv") && !format.equals("json")) throw new IllegalArgumentException("Invalid export format");
        StringBuilder content = new StringBuilder();
        if (format.equals("csv")) content.append("id,time,type,ip,username,path,result,message\r\n");
        JSONArray all = new JSONArray();
        for (int offset = 0; offset < 50000; offset += 200) {
            JSONArray batch = queryFiltered("logs", 200, offset, search, type, status, from, to);
            if (batch.length() == 0) break;
            for (int i = 0; i < batch.length(); i++) {
                JSONObject item = batch.getJSONObject(i);
                if (format.equals("json")) all.put(item);
                else {
                    String[] keys = {"id", "time", "type", "ip", "username", "path", "result", "message"};
                    for (int k = 0; k < keys.length; k++) {
                        if (k != 0) content.append(',');
                        String value = item.isNull(keys[k]) ? "" : item.optString(keys[k], "");
                        content.append('"').append(value.replace("\"", "\"\"").replace("\r", " ").replace("\n", " ")).append('"');
                    }
                    content.append("\r\n");
                }
            }
            if (batch.length() < 200) break;
        }
        return format.equals("json") ? all.toString(2) : content.toString();
    }

    synchronized void clearLogs() {
        getWritableDatabase().delete("logs", null, null);
    }

    synchronized void closeAllActiveSessions() {
        ContentValues v = new ContentValues();
        v.put("ended", System.currentTimeMillis());
        getWritableDatabase().update("sessions", v, "ended IS NULL", null);
    }

    synchronized void retention(int days) {
        long cutoff = System.currentTimeMillis() - Math.max(1, days) * 86400000L;
        getWritableDatabase().delete("logs", "time < ?", new String[]{String.valueOf(cutoff)});
        getWritableDatabase().delete("sessions", "started < ?", new String[]{String.valueOf(cutoff)});
        getWritableDatabase().delete("transfers", "time < ?", new String[]{String.valueOf(cutoff)});
    }
}
