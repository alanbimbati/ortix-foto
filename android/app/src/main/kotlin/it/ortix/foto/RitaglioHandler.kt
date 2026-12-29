package it.ortix.foto

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Build
import androidx.core.net.toUri
import com.bumptech.glide.Glide
import deckers.thibault.aves.channel.calls.Coresult.Companion.safeSuspend
import deckers.thibault.aves.glide.AvesAppGlideModule
import deckers.thibault.aves.model.AvesEntry
import deckers.thibault.aves.model.ContentAddress
import deckers.thibault.aves.model.EntryFields
import deckers.thibault.aves.model.FieldMap
import deckers.thibault.aves.model.NameConflictStrategy
import deckers.thibault.aves.model.provider.ImageProvider
import deckers.thibault.aves.model.provider.MediaStoreImageProvider
import deckers.thibault.aves.storage.StorageUtils
import deckers.thibault.aves.utils.MimeTypes
import deckers.thibault.aves.utils.image.BitmapUtils
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.io.File
import kotlin.math.roundToInt

/** Ritaglia una foto in un file nuovo accanto all'originale, che non viene mai toccato. */
class RitaglioHandler(private val context: Context) : MethodChannel.MethodCallHandler {
    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ritaglia" -> ioScope.launch { safeSuspend(call, result, ::ritaglia) }
            else -> result.notImplemented()
        }
    }

    private suspend fun ritaglia(call: MethodCall, result: MethodChannel.Result) {
        val entry = call.argument<FieldMap>("entry")?.let { AvesEntry(it) }
        val zona = listOf("left", "top", "right", "bottom").map { call.argument<Double>(it) }
        val percorso = entry?.path
        if (entry == null || percorso == null || zona.any { it == null }) {
            result.error("ritaglia-args", "missing arguments", null)
            return
        }

        val provider = MediaStoreImageProvider()
        val origine = ContentAddress(mimeType = entry.mimeType, uri = entry.uri, path = percorso, pageId = null)
        val girare = MimeTypes.needRotationAfterGlide(entry.mimeType, null)
        val storta = girare && entry.rotationDegrees % 180 == 90
        val larghezza = if (storta) entry.displayHeight else entry.displayWidth
        val altezza = if (storta) entry.displayWidth else entry.displayHeight
        val target = Glide.with(context.applicationContext)
            .asBitmap()
            .apply(AvesAppGlideModule.uncachedFullImageOptions)
            .load(AvesAppGlideModule.getModel(context, origine, entry.sizeBytes))
            .submit(larghezza, altezza)
        try {
            var intera = target.get()
            if (girare) {
                intera = BitmapUtils.applyExifOrientation(context, intera, entry.rotationDegrees, entry.isFlipped)
                    ?: throw Exception("failed to orient image")
            }
            val r = rettangolo(intera.width, intera.height, zona[0]!!, zona[1]!!, zona[2]!!, zona[3]!!)
            val parte = Bitmap.createBitmap(intera, r.left, r.top, r.width(), r.height())

            val tipo = tipoUscita(entry.mimeType)
            val cartella = StorageUtils.ensureTrailingSeparator(File(percorso).parent!!)
            val nome = provider.resolveTargetFileNameWithoutExtension(
                context = context,
                dir = cartella,
                desiredNameWithoutExtension = File(percorso).nameWithoutExtension + "_crop",
                mimeType = tipo,
                defaultExtension = null,
                conflictStrategy = NameConflictStrategy.RENAME,
            ).nameWithoutExtension!!
            val nuovo = provider.createSingle(
                context = context,
                mimeType = tipo,
                targetDir = cartella,
                targetNameWithoutExtension = nome,
                defaultExtension = null,
            ) { uscita ->
                if (!parte.compress(formato(tipo), QUALITA, uscita)) throw Exception("failed to encode image")
            }
            val campi = provider.scanNewPath(context, nuovo, tipo)
            val indirizzo = ContentAddress(mimeType = tipo, uri = (campi[EntryFields.URI] as String).toUri(), path = nuovo, pageId = null)
            try {
                provider.copyMetadata(context, entry.mimeType, entry.uri, indirizzo)
            } catch (e: Exception) {
                // Meglio nessuna copia che una copia senza data e luogo. È un file appena creato da qui.
                provider.deleteSingle(context, indirizzo)
                throw e
            }
            val finito = CompletableDeferred<FieldMap>()
            provider.scanPostMetadataEdit(context, indirizzo, campi, object : ImageProvider.ImageOpCallback {
                override fun onSuccess(fields: FieldMap) {
                    finito.complete(fields)
                }

                override fun onFailure(throwable: Throwable) {
                    finito.complete(campi)
                }
            })
            finito.await()
            result.success(campi)
        } finally {
            Glide.with(context.applicationContext).clear(target)
        }
    }

    companion object {
        const val CHANNEL = "it.ortix.foto/ritaglio"
        private const val QUALITA = 95

        /** PNG e WebP restano tali; gli altri formati (HEIC compreso) diventano JPEG. */
        fun tipoUscita(tipo: String) = when (tipo) {
            MimeTypes.PNG, MimeTypes.WEBP -> tipo
            else -> MimeTypes.JPEG
        }

        private fun formato(tipo: String) = when (tipo) {
            MimeTypes.PNG -> Bitmap.CompressFormat.PNG
            MimeTypes.WEBP -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Bitmap.CompressFormat.WEBP_LOSSY
            } else {
                @Suppress("DEPRECATION")
                Bitmap.CompressFormat.WEBP
            }

            else -> Bitmap.CompressFormat.JPEG
        }

        /** Da frazioni (0-1) a pixel, sempre dentro l'immagine e mai vuoto. */
        fun lati(larghezza: Int, altezza: Int, sinistra: Double, alto: Double, destra: Double, basso: Double): IntArray {
            val l = (sinistra * larghezza).roundToInt().coerceIn(0, larghezza - 1)
            val t = (alto * altezza).roundToInt().coerceIn(0, altezza - 1)
            val r = (destra * larghezza).roundToInt().coerceIn(l + 1, larghezza)
            val b = (basso * altezza).roundToInt().coerceIn(t + 1, altezza)
            return intArrayOf(l, t, r, b)
        }

        private fun rettangolo(w: Int, h: Int, l: Double, t: Double, r: Double, b: Double) =
            lati(w, h, l, t, r, b).let { Rect(it[0], it[1], it[2], it[3]) }
    }
}
