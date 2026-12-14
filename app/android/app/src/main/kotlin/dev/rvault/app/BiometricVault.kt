package dev.rvault.app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

private const val ALIAS = "rvault.vault-key"
private const val TRANSFORMATION = "AES/GCM/NoPadding"
private const val IV = "iv"
private const val DATA = "data"

class BiometricVault(private val activity: FlutterFragmentActivity) {
    private val prefs by lazy { activity.getSharedPreferences("rvault_bio", Context.MODE_PRIVATE) }
    private val keyStore by lazy { KeyStore.getInstance("AndroidKeyStore").apply { load(null) } }

    fun status(): String =
        when (BiometricManager.from(activity).canAuthenticate(BIOMETRIC_STRONG)) {
            BiometricManager.BIOMETRIC_SUCCESS -> "available"
            BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> "noneEnrolled"
            else -> "unavailable"
        }

    fun hasKey(): Boolean = prefs.contains(DATA) && keyStore.containsAlias(ALIAS)

    fun clear() {
        prefs.edit().clear().apply()
        keyStore.deleteEntry(ALIAS)
    }

    fun save(secret: ByteArray, title: String, cancel: String, result: MethodChannel.Result) {
        clear()
        val cipher = Cipher.getInstance(TRANSFORMATION).apply { init(Cipher.ENCRYPT_MODE, newKey()) }
        authenticate(title, cancel, cipher, result) {
            prefs.edit()
                .putString(IV, encode(it.iv))
                .putString(DATA, encode(it.doFinal(secret)))
                .apply()
            secret.fill(0)
            null
        }
    }

    fun load(title: String, cancel: String, result: MethodChannel.Result) {
        val iv = prefs.getString(IV, null)
        val data = prefs.getString(DATA, null)
        val key = keyStore.getKey(ALIAS, null) as SecretKey?
        if (iv == null || data == null || key == null) throw NativeException("noKey")
        val cipher = Cipher.getInstance(TRANSFORMATION)
        try {
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, decode(iv)))
        } catch (e: KeyPermanentlyInvalidatedException) {
            clear()
            throw NativeException("keyInvalidated", "biometrics changed on this device")
        }
        authenticate(title, cancel, cipher, result) { it.doFinal(decode(data)) }
    }

    private fun newKey(): SecretKey {
        val spec = KeyGenParameterSpec.Builder(
            ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .build()
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(spec)
        return generator.generateKey()
    }

    private fun authenticate(
        title: String,
        cancel: String,
        cipher: Cipher,
        result: MethodChannel.Result,
        use: (Cipher) -> Any?,
    ) {
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(auth: BiometricPrompt.AuthenticationResult) {
                try {
                    result.success(use(auth.cryptoObject!!.cipher!!))
                } catch (e: Exception) {
                    result.fail(e)
                }
            }

            override fun onAuthenticationError(errorCode: Int, message: CharSequence) {
                val code = when (errorCode) {
                    BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                    BiometricPrompt.ERROR_USER_CANCELED,
                    BiometricPrompt.ERROR_CANCELED,
                    -> "cancelled"
                    BiometricPrompt.ERROR_LOCKOUT, BiometricPrompt.ERROR_LOCKOUT_PERMANENT -> "lockout"
                    else -> "unknown"
                }
                result.error(code, message.toString(), null)
            }
        }
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setNegativeButtonText(cancel)
            .setAllowedAuthenticators(BIOMETRIC_STRONG)
            .build()
        BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), callback)
            .authenticate(info, BiometricPrompt.CryptoObject(cipher))
    }

    private fun encode(bytes: ByteArray) = Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun decode(text: String) = Base64.decode(text, Base64.NO_WRAP)
}
