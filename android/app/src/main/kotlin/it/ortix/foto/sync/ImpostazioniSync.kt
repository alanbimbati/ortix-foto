package it.ortix.foto.sync

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Collegamento a Syncthing. La chiave API è cifrata con una chiave AES del Keystore Android, che
 * non esce dal telefono; il backup dell'app è spento nel manifest.
 */
class ImpostazioniSync(context: Context) {
    private val prefs = context.getSharedPreferences("ortix_syncthing", Context.MODE_PRIVATE)

    class Collegamento(val url: String, val key: String, val certificate: String?) {
        // Mai la chiave in un testo che potrebbe finire in un log.
        override fun toString() = "Collegamento($url)"
    }

    val url: String? get() = prefs.getString("url", null)
    val certificate: String? get() = prefs.getString("certificato", null)

    fun load(): Collegamento? {
        val url = prefs.getString("url", null) ?: return null
        val encrypted = prefs.getString("chiave_cifrata", null) ?: return null
        val key = try { decrypt(encrypted) } catch (e: GeneralSecurityException) { return null }
        return Collegamento(url, key, prefs.getString("certificato", null))
    }

    fun save(connection: Collegamento) {
        prefs.edit().putString("url", connection.url)
            .putString("chiave_cifrata", encrypt(connection.key))
            .putString("certificato", connection.certificate).apply()
    }

    fun clear() = prefs.edit().clear().apply()

    /**
     * Cartelle e nomi dell'ultima lettura riuscita: quando Syncthing è spento servono ad avvisare
     * prima di eliminare un file sincronizzato. Nessuno stato di file viene ricavato da qui.
     */
    var lastSnapshot: StSnapshot?
        get() = prefs.getString("ultima_configurazione", null)?.let {
            try { decode(JSONObject(it)) } catch (e: org.json.JSONException) { null }
        }
        set(value) {
            prefs.edit().putString("ultima_configurazione", value?.let { encode(it).toString() })
                .apply()
        }

    private fun encode(s: StSnapshot) = JSONObject().apply {
        put("myId", s.myId).put("takenAt", s.takenAt)
        put("folders", JSONArray(s.folders.map {
            JSONObject().put("id", it.id).put("label", it.label).put("path", it.path)
                .put("type", it.type).put("paused", it.paused).put("versioning", it.versioning)
                .put("devices", JSONArray(it.deviceIds))
        }))
        put("devices", JSONArray(s.devices.values.map {
            JSONObject().put("id", it.id).put("name", it.name).put("paused", it.paused)
                .put("lastSeen", s.lastSeen[it.id] ?: 0)
        }))
    }

    private fun decode(json: JSONObject): StSnapshot {
        val folders = json.getJSONArray("folders")
        val devices = json.getJSONArray("devices")
        val deviceObjects = List(devices.length()) { devices.getJSONObject(it) }
        return StSnapshot(
            json.getString("myId"),
            List(folders.length()) { folders.getJSONObject(it) }.map { f ->
                val ids = f.getJSONArray("devices")
                StFolder(
                    f.getString("id"), f.getString("label"), f.getString("path"),
                    f.getString("type"), f.getBoolean("paused"),
                    List(ids.length()) { ids.getString(it) }, f.getString("versioning")
                )
            },
            deviceObjects.associate {
                it.getString("id") to
                    StDevice(it.getString("id"), it.getString("name"), it.getBoolean("paused"))
            },
            emptySet(),
            deviceObjects.filter { it.getLong("lastSeen") > 0 }
                .associate { it.getString("id") to it.getLong("lastSeen") },
            json.getLong("takenAt")
        )
    }

    private fun secretKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as SecretKey?)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(
                KeyGenParameterSpec.Builder(
                    ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256).build()
            )
        }.generateKey()
    }

    private fun encrypt(text: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.ENCRYPT_MODE, secretKey())
        }
        val data = cipher.iv + cipher.doFinal(text.toByteArray())
        return Base64.encodeToString(data, Base64.NO_WRAP)
    }

    private fun decrypt(text: String): String {
        val data = Base64.decode(text, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, data, 0, 12))
        }
        return String(cipher.doFinal(data, 12, data.size - 12))
    }

    private companion object {
        const val ALIAS = "ortix_foto_syncthing"
    }
}
