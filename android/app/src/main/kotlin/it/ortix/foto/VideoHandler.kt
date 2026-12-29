package it.ortix.foto

import android.content.Context
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.os.Build
import android.util.Log
import androidx.core.net.toUri
import deckers.thibault.aves.channel.calls.Coresult.Companion.safe
import deckers.thibault.aves.storage.StorageUtils
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** Dati dei video letti da Android, al posto di una libreria multimediale inclusa nell'app. */
class VideoHandler(private val context: Context) : MethodChannel.MethodCallHandler {
    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getMetadata" -> ioScope.launch { safe(call, result, ::getMetadata) }
            else -> result.notImplemented()
        }
    }

    private fun getMetadata(call: MethodCall, result: MethodChannel.Result) {
        val uri = call.argument<String>("uri")?.toUri()
        if (uri == null) {
            result.error("getMetadata-args", "missing arguments", null)
            return
        }
        val campi = HashMap<String, Any?>()

        val retriever = MediaMetadataRetriever()
        try {
            StorageUtils.openInputFileDescriptor(context, uri)?.use { retriever.setDataSource(it.fileDescriptor) }
            fun leggi(chiave: Int) = retriever.extractMetadata(chiave)?.trim()?.ifEmpty { null }
            leggi(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()?.let { campi["duration_us"] = it * 1000 }
            leggi(MediaMetadataRetriever.METADATA_KEY_BITRATE)?.toLongOrNull()?.let { campi["bitrate"] = it }
            leggi(MediaMetadataRetriever.METADATA_KEY_DATE)?.let { data(it) }?.let { campi["date"] = it }
            leggi(MediaMetadataRetriever.METADATA_KEY_TITLE)?.let { campi["title"] = it }
            leggi(MediaMetadataRetriever.METADATA_KEY_LOCATION)?.let { campi["location"] = it }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                leggi(MediaMetadataRetriever.METADATA_KEY_CAPTURE_FRAMERATE)?.let { campi["com.android.capture.fps"] = it }
            }
        } catch (e: Exception) {
            Log.w(TAG, "failed to read video metadata", e)
        } finally {
            retriever.release()
        }

        val extractor = MediaExtractor()
        try {
            StorageUtils.openInputFileDescriptor(context, uri)?.use { extractor.setDataSource(it.fileDescriptor) }
            campi["streams"] = List(extractor.trackCount) { traccia(it, extractor.getTrackFormat(it)) }
        } catch (e: Exception) {
            Log.w(TAG, "failed to read video tracks", e)
        } finally {
            extractor.release()
        }
        result.success(campi)
    }

    private fun traccia(indice: Int, formato: MediaFormat): Map<String, Any?> {
        val mime = formato.getString(MediaFormat.KEY_MIME).orEmpty()
        fun intero(chiave: String): Int? = try {
            if (formato.containsKey(chiave)) formato.getInteger(chiave) else null
        } catch (_: ClassCastException) {
            null
        }

        fun velocita(): Number? = try {
            intero(MediaFormat.KEY_FRAME_RATE) ?: if (formato.containsKey(MediaFormat.KEY_FRAME_RATE)) formato.getFloat(MediaFormat.KEY_FRAME_RATE) else null
        } catch (_: ClassCastException) {
            null
        }

        val campi = hashMapOf<String, Any?>(
            "index" to indice,
            "type" to when {
                mime.startsWith("video/") -> "video"
                mime.startsWith("audio/") -> "audio"
                mime.startsWith("text/") || mime == "application/x-subrip" || mime == "application/ttml+xml" -> "timedtext"
                else -> "unknown"
            },
            "codec_name" to (CODEC[mime] ?: mime.substringAfter('/')),
            "bitrate" to intero(MediaFormat.KEY_BIT_RATE),
        )
        if (mime.startsWith("video/")) {
            campi["width"] = intero(MediaFormat.KEY_WIDTH)
            campi["height"] = intero(MediaFormat.KEY_HEIGHT)
            campi["fps"] = velocita()
            campi["rotate"] = intero("rotation-degrees")
        } else if (mime.startsWith("audio/")) {
            campi["audio-channels"] = intero(MediaFormat.KEY_CHANNEL_COUNT)
            campi["sample_rate"] = intero(MediaFormat.KEY_SAMPLE_RATE)
        }
        formato.getString(MediaFormat.KEY_LANGUAGE)?.takeIf { it != "und" }?.let { campi["language"] = it }
        return campi.filterValues { it != null }
    }

    companion object {
        private const val TAG = "OrtixVideo"
        const val CHANNEL = "it.ortix.foto/video"

        private val CODEC = mapOf(
            "video/avc" to "h264",
            "video/hevc" to "hevc",
            "video/av01" to "av1",
            "video/x-vnd.on2.vp8" to "vp8",
            "video/x-vnd.on2.vp9" to "vp9",
            "video/mp4v-es" to "mpeg4",
            "video/3gpp" to "h263",
            "audio/mp4a-latm" to "aac",
            "audio/mpeg" to "mp3",
            "audio/raw" to "pcm",
        )
        private val FORMA_DATA = Regex("^(\\d{4})(\\d{2})(\\d{2})T(\\d{2})(\\d{2})(\\d{2})(?:\\.\\d+)?(Z?)$")

        /** Da `20261225T101500.000Z` a `2026-12-25T10:15:00Z`; null se la data manca o è quella d'inizio (1904). */
        fun data(testo: String): String? {
            val m = FORMA_DATA.find(testo) ?: return testo.takeIf { it.firstOrNull()?.isDigit() == true }
            val (anno, mese, giorno, ore, minuti, secondi, zona) = m.destructured
            if (anno.toInt() <= 1904) return null
            return "$anno-$mese-${giorno}T$ore:$minuti:$secondi$zona"
        }
    }
}
