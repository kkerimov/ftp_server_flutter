package com.example.ftp_server.storage;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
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
 * Encrypted boot configuration, isolated in Android Keystore. API 23+.
 */
public final class BootConfigStore {
    private static final String NAME = "ftp_boot_options", KEY = "ftp-boot-config-key";

    public static boolean enabled(Context c) {
        return c.getSharedPreferences(NAME, 0).getBoolean("enabled", false);
    }

    public static void schedule(Context c, boolean value) {
        SharedPreferences.Editor e = c.getSharedPreferences(NAME, 0).edit().putBoolean("schedule", value);
        if (!value && !enabled(c)) e.remove("payload").remove("iv");
        e.apply();
    }

    public static boolean scheduled(Context c) {
        return c.getSharedPreferences(NAME, 0).getBoolean("schedule", false);
    }

    public static void enable(Context c, boolean value) {
        SharedPreferences.Editor e = c.getSharedPreferences(NAME, 0).edit().putBoolean("enabled", value);
        if (!value && !scheduled(c)) e.remove("payload").remove("iv");
        e.apply();
    }

    private static SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(KEY)) return (SecretKey) ks.getKey(KEY, null);
        KeyGenerator gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        gen.init(new KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true).build());
        return gen.generateKey();
    }

    public static void save(Context c, String config) throws Exception {
        if (!enabled(c) && !scheduled(c)) return;
        Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.ENCRYPT_MODE, key());
        byte[] bytes = aes.doFinal(config.getBytes(StandardCharsets.UTF_8));
        c.getSharedPreferences(NAME, 0).edit().putString("payload", Base64.encodeToString(bytes, Base64.NO_WRAP))
                .putString("iv", Base64.encodeToString(aes.getIV(), Base64.NO_WRAP)).apply();
    }

    public static String load(Context c) throws Exception {
        if (!enabled(c) && !scheduled(c)) return null;
        SharedPreferences p = c.getSharedPreferences(NAME, 0);
        String data = p.getString("payload", null), iv = p.getString("iv", null);
        if (data == null || iv == null) return null;
        Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)));
        return new String(aes.doFinal(Base64.decode(data, Base64.NO_WRAP)), StandardCharsets.UTF_8);
    }
}
