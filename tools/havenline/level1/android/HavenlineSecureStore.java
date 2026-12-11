package com.godot.game;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import androidx.annotation.Keep;
import java.nio.ByteBuffer;
import java.security.KeyStore;
import java.security.SecureRandom;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * Keystore-backed key for the encrypted account session file. A random
 * 32-byte secret is wrapped with a non-exportable AES-GCM key in the Android
 * Keystore and kept in app-private preferences (backups are disabled by the
 * export preset). GDScript uses the unwrapped secret only as the passphrase
 * for its encrypted user:// file. Nothing is logged.
 */
@Keep
public final class HavenlineSecureStore {
    private static final String ALIAS = "havenline_session_v1";
    private static final String PREFS = "havenline_secure";
    private static final String WRAPPED = "session_key_v1";
    private static String cached = "";

    private HavenlineSecureStore() {}

    private static SecretKey keystoreKey() throws Exception {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        if (store.containsAlias(ALIAS)) return ((KeyStore.SecretKeyEntry) store.getEntry(ALIAS, null)).getSecretKey();
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build());
        return generator.generateKey();
    }

    public static synchronized String sessionKey(Context context) {
        if (!cached.isEmpty()) return cached;
        try {
            SharedPreferences prefs = context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            SecretKey key = keystoreKey();
            String stored = prefs.getString(WRAPPED, "");
            byte[] secret;
            if (stored.isEmpty()) {
                secret = new byte[32];
                new SecureRandom().nextBytes(secret);
                Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
                cipher.init(Cipher.ENCRYPT_MODE, key);
                byte[] iv = cipher.getIV();
                byte[] sealed = cipher.doFinal(secret);
                ByteBuffer out = ByteBuffer.allocate(1 + iv.length + sealed.length);
                out.put((byte) iv.length).put(iv).put(sealed);
                prefs.edit().putString(WRAPPED, Base64.encodeToString(out.array(), Base64.NO_WRAP)).commit();
            } else {
                ByteBuffer in = ByteBuffer.wrap(Base64.decode(stored, Base64.NO_WRAP));
                byte[] iv = new byte[in.get()];
                in.get(iv);
                byte[] sealed = new byte[in.remaining()];
                in.get(sealed);
                Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
                cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, iv));
                secret = cipher.doFinal(sealed);
            }
            cached = Base64.encodeToString(secret, Base64.NO_WRAP);
            return cached;
        } catch (Exception error) {
            // Fail closed: GDScript falls back and refuses Google linking.
            return "";
        }
    }
}
