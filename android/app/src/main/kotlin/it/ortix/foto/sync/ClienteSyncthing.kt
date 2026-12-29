package it.ortix.foto.sync

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.security.cert.CertificateException
import java.security.cert.X509Certificate
import java.time.OffsetDateTime
import javax.net.ssl.HostnameVerifier
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLException
import javax.net.ssl.X509TrustManager

/** Perché Syncthing non ha risposto come serve. */
enum class Problema(private val it: String, private val en: String) {
    NON_CONFIGURATO("Syncthing non è ancora collegato a questa app.", "Syncthing is not linked to this app yet."),
    NON_RAGGIUNGIBILE("Syncthing non risponde. Forse è spento o in pausa.", "Syncthing is not answering. It may be off or paused."),
    CHIAVE_ERRATA("Syncthing ha rifiutato la chiave API.", "Syncthing rejected the API key."),
    CERTIFICATO_CAMBIATO(
        "Il certificato di Syncthing è diverso da quello che hai approvato. " +
            "Se hai reinstallato Syncthing, collegalo di nuovo.",
        "Syncthing's certificate differs from the one you approved. If you reinstalled Syncthing, link it again."
    ),
    INDIRIZZO_NON_LOCALE(
        "L'indirizzo deve essere di questo telefono, per esempio 127.0.0.1:8384.",
        "The address must belong to this phone, for example 127.0.0.1:8384."
    ),
    RISPOSTA_STRANA("La risposta non sembra di Syncthing.", "The answer does not look like Syncthing's.");

    val testo: String get() = t(it, en)
}

class SyncthingException(val problema: Problema, cause: Throwable? = null) :
    IOException(problema.name, cause)

/**
 * Lettura dell'API REST di Syncthing. Esiste solo GET: non c'è modo, da qui, di cambiare
 * configurazione o file. Chiave e indirizzi con parametri non finiscono mai in eccezioni o log.
 */
class ClienteSyncthing(
    private val baseUrl: String,
    private val apiKey: String,
    /** SHA-256 del certificato approvato; null solo per la prima lettura, che non manda la chiave. */
    private val pinnedCertificate: String?
) {
    init {
        if (!isLocal(baseUrl)) throw SyncthingException(Problema.INDIRIZZO_NON_LOCALE)
    }

    private val trust = PinnedTrustManager(pinnedCertificate)
    private val socketFactory by lazy {
        SSLContext.getInstance("TLS").apply { init(null, arrayOf(trust), SecureRandom()) }
            .socketFactory
    }

    /** Impronta del certificato incontrato, utile al primo collegamento. */
    val seenCertificate: String? get() = trust.seen

    /** Controlla che ci sia Syncthing senza mandare la chiave. */
    fun health() {
        val body = request("noauth/health", emptyMap(), withKey = false, readTimeoutMillis = 5_000)
        if (JSONObject(body).optString("status") != "OK") {
            throw SyncthingException(Problema.RISPOSTA_STRANA)
        }
    }

    /** Non cambia finché Syncthing resta acceso: dopo un problema il cliente la rilegge. */
    private var version: String? = null

    fun snapshot(now: Long): StSnapshot {
        val myId = getObject("system/status").getString("myID")
        // Le due voci separate non contengono la sezione "gui", dove sta la chiave.
        val folders = getArray("config/folders").objects().map { f ->
            StFolder(
                f.getString("id"), f.optString("label"), f.getString("path"),
                f.optString("type", "sendreceive"), f.optBoolean("paused"),
                f.optJSONArray("devices").orEmpty().objects().map { it.getString("deviceID") },
                f.optJSONObject("versioning")?.optString("type").orEmpty()
            )
        }
        val devices = getArray("config/devices").objects().associate {
            val id = it.getString("deviceID")
            id to StDevice(id, it.optString("name").ifEmpty { id.take(7) }, it.optBoolean("paused"))
        }
        val connections = getObject("system/connections").getJSONObject("connections")
        val connected = connections.keys().asSequence()
            .filter { connections.getJSONObject(it).optBoolean("connected") }.toSet()
        val stats = getObject("stats/device")
        val lastSeen = buildMap {
            for (id in stats.keys()) {
                val millis = parseTime(stats.getJSONObject(id).optString("lastSeen"))
                // Mai visto: Syncthing risponde 1970.
                if (millis > 86_400_000L) put(id, millis)
            }
        }
        val version = version
            ?: getObject("system/version").optString("version").also { this.version = it }
        return StSnapshot(myId, folders, devices, connected, lastSeen, now, version)
    }

    /** null se il file non è nell'indice. */
    fun file(folder: String, name: String): IndexFile? {
        val json = try {
            getObject("db/file", mapOf("folder" to folder, "file" to name))
        } catch (e: NotFound) {
            return null
        }
        return parseFile(json)
    }

    data class Completion(
        val percent: Int,
        val missing: Int,
        val remoteState: String,
        val indexed: Boolean
    )

    fun completion(folder: String, device: String): Completion {
        val json = getObject("db/completion", mapOf("folder" to folder, "device" to device))
        return Completion(
            json.optDouble("completion", 0.0).toInt(),
            json.optInt("needItems") + json.optInt("needDeletes"),
            json.optString("remoteState", "unknown"),
            json.optLong("sequence") > 0
        )
    }

    /** Nomi che mancano al dispositivo, al massimo [limit]. */
    fun remoteNeed(folder: String, device: String, limit: Int): List<String> =
        getObject(
            "db/remoteneed",
            mapOf("folder" to folder, "device" to device, "page" to "1", "perpage" to "$limit")
        ).optJSONArray("files").orEmpty().objects().map { it.getString("name") }

    fun ignorePatterns(folder: String): List<String> {
        val array = getObject("db/ignores", mapOf("folder" to folder))
            .optJSONArray("expanded").orEmpty()
        return List(array.length()) { array.getString(it) }
    }

    /** Errore che ferma tutta la cartella, e quanti elementi mancano su questo telefono. */
    data class FolderStatus(val error: String?, val missingHere: Int)

    fun folderStatus(folder: String): FolderStatus {
        val json = getObject("db/status", mapOf("folder" to folder))
        return FolderStatus(
            json.optString("error").ifEmpty { null },
            json.optInt("needTotalItems", json.optInt("needFiles") + json.optInt("needDeletes"))
        )
    }

    fun errors(folder: String): Map<String, String> =
        getObject("folder/errors", mapOf("folder" to folder)).optJSONArray("errors").orEmpty()
            .objects().associate { it.optString("path") to it.optString("error") }

    /** [mark] identifica l'ultimo evento, null se non ce ne sono. */
    data class Events(val lastId: Long, val mark: String?)

    /** Aspetta novità per [timeoutSeconds] secondi. Una sola connessione ferma, niente sondaggi. */
    fun waitForEvents(since: Long, timeoutSeconds: Int): Events {
        val query = mutableMapOf(
            "events" to EVENTS, "since" to "$since", "timeout" to "$timeoutSeconds"
        )
        if (since == 0L) {
            query["limit"] = "1"
            query["timeout"] = "1"
        }
        val array = JSONArray(
            request("events", query, readTimeoutMillis = (timeoutSeconds + 10) * 1_000)
        )
        if (array.length() == 0) return Events(since, null)
        val last = array.getJSONObject(array.length() - 1)
        val id = last.getLong("id")
        // I numeri ripartono da capo quando Syncthing si riavvia: conta anche l'ora.
        return Events(id, "$id ${last.optString("time")}")
    }

    /** Blocchi già arrivati ai dispositivi collegati per i file in invio: dispositivo → blocchi. */
    fun downloadProgress(folder: String, name: String): Map<String, Int> {
        val array = JSONArray(
            request(
                "events",
                mapOf("events" to "RemoteDownloadProgress", "since" to "0", "limit" to "20",
                    "timeout" to "1"), readTimeoutMillis = 5_000
            )
        )
        return buildMap {
            for (event in array.objects()) {
                val data = event.optJSONObject("data") ?: continue
                if (data.optString("folder") != folder) continue
                val state = data.optJSONObject("state") ?: continue
                if (state.has(name)) put(data.optString("device"), state.optInt(name))
            }
        }
    }

    private class NotFound : IOException()

    private fun getObject(path: String, query: Map<String, String> = emptyMap()) =
        parse { JSONObject(request(path, query)) }

    private fun getArray(path: String) = parse { JSONArray(request(path, emptyMap())) }

    private inline fun <T> parse(block: () -> T): T = try {
        block()
    } catch (e: org.json.JSONException) {
        throw SyncthingException(Problema.RISPOSTA_STRANA)
    }

    private fun request(
        path: String,
        query: Map<String, String>,
        withKey: Boolean = true,
        readTimeoutMillis: Int = 15_000
    ): String {
        val isHttps = baseUrl.startsWith("https:")
        // Su HTTPS la chiave parte solo verso il certificato già approvato.
        check(!withKey || !isHttps || pinnedCertificate != null)
        val suffix = if (query.isEmpty()) "" else query.entries.joinToString("&", "?") {
            "${it.key}=${URLEncoder.encode(it.value, "UTF-8")}"
        }
        val connection = URL("$baseUrl/rest/$path$suffix").openConnection() as HttpURLConnection
        try {
            if (connection is HttpsURLConnection) {
                connection.sslSocketFactory = socketFactory
                // Il certificato di Syncthing non riporta 127.0.0.1: vale l'impronta approvata.
                connection.hostnameVerifier = ANY_HOST
            }
            connection.requestMethod = "GET"
            // Un rinvio potrebbe portare la chiave altrove.
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 3_000
            connection.readTimeout = readTimeoutMillis
            connection.useCaches = false
            if (withKey) connection.setRequestProperty("X-API-Key", apiKey)
            val code = connection.responseCode
            // Una risposta letta fino in fondo lascia la connessione riutilizzabile.
            if (code >= 400) {
                try {
                    connection.errorStream?.use { it.readBytes() }
                } catch (e: IOException) {
                    // Conta il codice, il testo non serve.
                }
            }
            when (code) {
                200 -> return connection.inputStream.use { it.readBytes().toString(Charsets.UTF_8) }
                401, 403 -> throw SyncthingException(Problema.CHIAVE_ERRATA)
                404 -> throw NotFound()
                in 300..399 -> throw SyncthingException(Problema.RISPOSTA_STRANA)
                else -> throw IOException("HTTP $code")
            }
        } catch (e: SyncthingException) {
            throw e
        } catch (e: NotFound) {
            throw e
        } catch (e: SSLException) {
            throw SyncthingException(
                if (trust.mismatch) Problema.CERTIFICATO_CAMBIATO else Problema.NON_RAGGIUNGIBILE
            )
        } catch (e: IOException) {
            throw SyncthingException(Problema.NON_RAGGIUNGIBILE)
        }
    }

    private class PinnedTrustManager(private val pin: String?) : X509TrustManager {
        @Volatile var seen: String? = null
        @Volatile var mismatch = false

        override fun checkClientTrusted(chain: Array<X509Certificate>, authType: String) =
            throw CertificateException()

        override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) {
            val fingerprint = MessageDigest.getInstance("SHA-256").digest(chain[0].encoded)
                .joinToString(":") { "%02X".format(it) }
            seen = fingerprint
            if (pin != null && pin != fingerprint) {
                mismatch = true
                throw CertificateException("Impronta diversa")
            }
        }

        override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
    }

    companion object {
        /** Unico per tutte: con uno nuovo a richiesta le connessioni non si riusano. */
        private val ANY_HOST = HostnameVerifier { _, _ -> true }

        private const val EVENTS = "LocalIndexUpdated,RemoteIndexUpdated,DeviceConnected," +
            "DeviceDisconnected,ItemFinished,StateChanged,ConfigSaved,FolderErrors," +
            "FolderPaused,FolderResumed,DevicePaused,DeviceResumed"

        /** Solo questo telefono: i percorsi hanno senso solo per il Syncthing che gira qui. */
        fun isLocal(url: String): Boolean {
            val parsed = try { URL(url) } catch (e: IOException) { return false }
            return parsed.protocol in setOf("http", "https") && parsed.userInfo == null &&
                parsed.host in setOf("127.0.0.1", "localhost", "[::1]", "::1")
        }

        /** Da "127.0.0.1:8384" o simile agli indirizzi da provare, HTTPS per primo. */
        fun candidates(input: String): List<String> {
            val text = input.trim().trimEnd('/')
            return if ("://" in text) listOf(text) else listOf("https://$text", "http://$text")
        }

        fun parseTime(text: String): Long =
            try { OffsetDateTime.parse(text).toInstant().toEpochMilli() } catch (e: Exception) { 0L }

        fun parseFile(json: JSONObject): IndexFile {
            val available = json.optJSONArray("availability").orEmpty().objects()
                .filter { !it.optBoolean("fromTemporary") }.map { it.getString("id") }.toSet()
            return IndexFile(
                parseEntry(json.optJSONObject("local")), parseEntry(json.optJSONObject("global")),
                available
            )
        }

        private fun parseEntry(json: JSONObject?): IndexEntry {
            val version = json?.optJSONArray("version").orEmpty()
            return IndexEntry(
                json?.optLong("size") ?: 0, parseTime(json?.optString("modified").orEmpty()),
                json?.optBoolean("deleted") ?: false, json?.optBoolean("ignored") ?: false,
                json?.optBoolean("invalid") ?: false,
                json?.optString("type") == "FILE_INFO_TYPE_DIRECTORY",
                List(version.length()) { version.getString(it) }.sorted(),
                json?.optInt("numBlocks") ?: 0
            )
        }

        private fun JSONArray?.orEmpty() = this ?: JSONArray()
        private fun JSONArray.objects() = List(length()) { getJSONObject(it) }
    }
}
