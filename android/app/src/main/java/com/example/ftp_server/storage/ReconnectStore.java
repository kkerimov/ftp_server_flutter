package com.example.ftp_server.storage;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.nio.charset.StandardCharsets;
import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * Stores auto-reconnect preference, interruption flag, and encrypted server config
 * isolated in Android Keystore.
 */
public final class ReconnectStore {
    private static final String NAME = "ftp_reconnect_options";
    private static final String KEY = "ftp-reconnect-config-key";
    private static final String PREF_ENABLED = "autoReconnect";
    private static final String PREF_STOPPED_BY_NETWORK = "stoppedByNetworkLoss";
    private static final String PREF_PAYLOAD = "payload";
    private static final String PREF_IV = "iv";

    public static boolean isEnabled(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean(PREF_ENABLED, false);
    }

    public static void setEnabled(Context c, boolean enabled) {
        SharedPreferences.Editor editor = c.getSharedPreferences(NAME, Context.MODE_PRIVATE).edit()
                .putBoolean(PREF_ENABLED, enabled);
        if (!enabled) {
            editor.putBoolean(PREF_STOPPED_BY_NETWORK, false)
                    .remove(PREF_PAYLOAD)
                    .remove(PREF_IV);
        }
        editor.apply();
    }

    public static boolean isStoppedByNetworkLoss(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean(PREF_STOPPED_BY_NETWORK, false);
    }

    public static void setStoppedByNetworkLoss(Context c, boolean value) {
        c.getSharedPreferences(NAME, Context.MODE_PRIVATE).edit()
                .putBoolean(PREF_STOPPED_BY_NETWORK, value)
                .apply();
    }

    public static void resetFlag(Context c) {
        setStoppedByNetworkLoss(c, false);
    }

    private static SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(KEY)) return (SecretKey) ks.getKey(KEY, null);
        KeyGenerator gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        gen.init(new KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build());
        return gen.generateKey();
    }

    public static void saveConfig(Context c, String config) {
        if (config == null || config.isEmpty()) return;
        try {
            Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
            aes.init(Cipher.ENCRYPT_MODE, key());
            byte[] bytes = aes.doFinal(config.getBytes(StandardCharsets.UTF_8));
            c.getSharedPreferences(NAME, Context.MODE_PRIVATE).edit()
                    .putString(PREF_PAYLOAD, Base64.encodeToString(bytes, Base64.NO_WRAP))
                    .putString(PREF_IV, Base64.encodeToString(aes.getIV(), Base64.NO_WRAP))
                    .apply();
        } catch (Exception e) {
            android.util.Log.w("FtpReconnect", "Failed to encrypt reconnect config", e);
        }
    }

    public static String loadConfig(Context c) {
        SharedPreferences p = c.getSharedPreferences(NAME, Context.MODE_PRIVATE);
        String data = p.getString(PREF_PAYLOAD, null);
        String iv = p.getString(PREF_IV, null);
        if (data == null || iv == null) return null;
        try {
            Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
            aes.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)));
            return new String(aes.doFinal(Base64.decode(data, Base64.NO_WRAP)), StandardCharsets.UTF_8);
        } catch (Exception e) {
            android.util.Log.w("FtpReconnect", "Failed to decrypt reconnect config", e);
            return null;
        }
    }

    public static void clearConfig(Context c) {
        c.getSharedPreferences(NAME, Context.MODE_PRIVATE).edit()
                .remove(PREF_PAYLOAD)
                .remove(PREF_IV)
                .apply();
    }
}
