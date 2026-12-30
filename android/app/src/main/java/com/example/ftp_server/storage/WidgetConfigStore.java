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
 * Stores widget state and encrypted server configuration in Android Keystore.
 */
public final class WidgetConfigStore {
    private static final String NAME = "ftp_widget_options";
    private static final String KEY = "ftp-widget-config-key";

    public static boolean isPro(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean("isPro", false);
    }

    public static boolean isSetupComplete(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean("setupComplete", false);
    }

    public static boolean hasUploadFolder(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean("hasUploadFolder", false);
    }

    public static int port(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getInt("port", 2121);
    }

    public static boolean isFtps(Context c) {
        return c.getSharedPreferences(NAME, Context.MODE_PRIVATE).getBoolean("ftps", false);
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

    public static void save(Context c, boolean isPro, boolean setupComplete, boolean hasUploadFolder,
                     int port, boolean ftps, String config) {
        SharedPreferences.Editor editor = c.getSharedPreferences(NAME, Context.MODE_PRIVATE).edit()
                .putBoolean("isPro", isPro)
                .putBoolean("setupComplete", setupComplete)
                .putBoolean("hasUploadFolder", hasUploadFolder)
                .putInt("port", port)
                .putBoolean("ftps", ftps);
        if (!isPro || config == null || config.isEmpty()) {
            editor.remove("payload").remove("iv");
        } else {
            try {
                Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
                aes.init(Cipher.ENCRYPT_MODE, key());
                byte[] bytes = aes.doFinal(config.getBytes(StandardCharsets.UTF_8));
                editor.putString("payload", Base64.encodeToString(bytes, Base64.NO_WRAP))
                        .putString("iv", Base64.encodeToString(aes.getIV(), Base64.NO_WRAP));
            } catch (Exception e) {
                android.util.Log.w("FtpWidget", "Failed to encrypt widget config", e);
            }
        }
        editor.apply();
    }

    public static String loadConfig(Context c) {
        if (!isPro(c)) return null;
        SharedPreferences p = c.getSharedPreferences(NAME, Context.MODE_PRIVATE);
        String data = p.getString("payload", null);
        String iv = p.getString("iv", null);
        if (data == null || iv == null) return null;
        try {
            Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
            aes.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)));
            return new String(aes.doFinal(Base64.decode(data, Base64.NO_WRAP)), StandardCharsets.UTF_8);
        } catch (Exception e) {
            android.util.Log.w("FtpWidget", "Failed to decrypt widget config", e);
            return null;
        }
    }
}
