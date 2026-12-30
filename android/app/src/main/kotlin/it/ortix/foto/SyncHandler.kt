package it.ortix.foto

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.net.toUri
import deckers.thibault.aves.storage.StorageUtils
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import it.ortix.foto.sync.ChiaveEsportata
import it.ortix.foto.sync.FileSync
import it.ortix.foto.sync.Lingua
import it.ortix.foto.sync.Problema
import it.ortix.foto.sync.RepositorySync
import it.ortix.foto.sync.Riepilogo
import it.ortix.foto.sync.SyncState
import it.ortix.foto.sync.SyncthingException
import it.ortix.foto.sync.aspetto
import it.ortix.foto.sync.limiteConferma
import it.ortix.foto.sync.limiteRiepilogo
import it.ortix.foto.sync.nota
import it.ortix.foto.sync.segmento
import it.ortix.foto.sync.testo
import it.ortix.foto.sync.sparisceAltrove
import it.ortix.foto.sync.testoConseguenze
import it.ortix.foto.sync.StatoComune
import it.ortix.foto.sync.t
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.io.File

/** Porta all'interfaccia quello che [RepositorySync] sa. Legge soltanto: non cambia mai Syncthing. */
class SyncHandler(private val context: Context) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val repository = RepositorySync.get(context)
    private val ortix = CartellaOrtix(context)
    private var ascolto: Job? = null
    private var osservatore: Any? = null

    private val clipboard get() = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                result.success(rispondi(call))
            } catch (e: CancellationException) {
                throw e
            } catch (e: SyncthingException) {
                result.error("syncthing", testo(e.problema), null)
            } catch (e: Exception) {
                // Il messaggio non riporta mai la chiave.
                result.error("sync", e.javaClass.simpleName, null)
            }
        }
    }

    private suspend fun rispondi(call: MethodCall): Any? = when (call.method) {
        "lingua" -> {
            Lingua.italiano = call.argument<Boolean>("italiano") ?: false
            null
        }

        "stato" -> {
            val file = File(call.argument<String>("path")!!)
            mappa(
                repository.sync(
                    file, call.argument<Boolean>("directory") ?: false,
                    file.length(), file.lastModified(), call.argument<Boolean>("detail") ?: false
                )
            )
        }

        "quadro" -> quadro()
        "conseguenze" -> conseguenze(call.argument<List<String>>("paths").orEmpty().map { File(it) }, call.argument<Boolean>("moving") ?: false, call.argument<String>("destination")?.let { File(it) })
        "centro" -> ortix.stato()
        "centroAlbum" -> ortix.cartella(call.argument<String>("path")!!)
        "centroChiedi" -> ortix.chiedi(
            context as Activity, CartellaOrtix.Richiesta.valueOf(call.argument<String>("request")!!),
            call.argument<String>("path"), call.argument<String>("title"),
        )
        "centroApri" -> ortix.apri(context as Activity)
        "segno" -> withContext(Dispatchers.IO) { SegnoSyncthing.radice(File(call.argument<String>("path")!!))?.path }
        "ricontrolla" -> {
            repository.invalidate()
            repository.linkedByMarker(memorie(), true)
            null
        }

        "collegaDaAppunti" -> {
            val chiave = appunti()
            when {
                chiave.isEmpty() -> esito(false, t("Non c'è niente di copiato. Tocca «Chiave API» in Syncthing-Fork.", "Nothing is copied. Tap “API key” in Syncthing-Fork."))
                // Altri appunti privati non vanno mandati a nessuno.
                !ChiaveEsportata.looksLikeKey(chiave) ->
                    esito(false, t("Il testo copiato non sembra una chiave API. Non l'ho usato.", "The copied text does not look like an API key. I did not use it."))

                else -> collega(call, chiave).also { if (it["ok"] == true) dimentica(chiave) }
            }
        }

        "collega" -> collega(call, call.argument<String>("key").orEmpty().trim())
        "collegaDaFile" -> when (val letto = ChiaveEsportata.read(call.argument<ByteArray>("bytes")!!.inputStream())) {
            is ChiaveEsportata.Trovata -> collega(call, letto.key).let {
                if (it["ok"] == true) esito(
                    true, t(
                        "Collegamento riuscito. Il file esportato contiene anche le chiavi private di Syncthing: se non ti serve più, cancellalo.",
                        "Linked. The exported file also contains Syncthing's private keys: if you no longer need it, delete it."
                    )
                ) else it
            }

            ChiaveEsportata.Protetta -> esito(false, t("Il file esportato ha una password. Copia la chiave da Syncthing-Fork.", "The exported file has a password. Copy the key from Syncthing-Fork."))
            else -> esito(false, t("In questo file non c'è una chiave API di Syncthing.", "There is no Syncthing API key in this file."))
        }

        "scollega" -> {
            repository.disconnect()
            null
        }

        "apri" -> apri()
        else -> throw UnsupportedOperationException()
    }

    private suspend fun collega(call: MethodCall, chiave: String): Map<String, Any?> {
        var senzaCertificato = false
        val fatto = repository.connectAutomatically(call.argument<String>("address") ?: RepositorySync.DEFAULT_ADDRESS, chiave) { _, certificato ->
            val fidato = certificato != null || call.argument<Boolean>("senzaHttps") == true
            if (!fidato) senzaCertificato = true
            fidato
        }
        if (fatto != null) return esito(true, t("Collegamento riuscito. La chiave è cifrata su questo telefono.", "Linked. The key is encrypted on this phone."))
        return esito(false, null) + ("senzaHttps" to senzaCertificato)
    }

    private fun esito(ok: Boolean, messaggio: String?) = mapOf("ok" to ok, "message" to messaggio)

    private fun testo(problema: Problema) = when (problema) {
        Problema.NON_RAGGIUNGIBILE -> StatoComune.SPENTO.text + t(". Aprilo, aspetta che sia attivo e riprova.", ". Open it, wait until it is running and try again.")
        Problema.CHIAVE_ERRATA -> t("Syncthing ha rifiutato questa chiave. Copiala di nuovo: forse è cambiata.", "Syncthing refused this key. Copy it again: it may have changed.")
        else -> problema.testo
    }

    private fun memorie() = StorageUtils.getVolumePaths(context).map { File(it) }

    private suspend fun quadro(): Map<String, Any?> {
        val configurato = repository.isConfigured
        val cartelle = repository.linkedRoots(memorie()).map { it to repository.sync(it, true, 0, 0) }.sortedBy { it.first.name.lowercase() }
        val acceso = if (configurato) null else repository.isRunning()
        val installato = avvio() != null
        val problema = if (configurato) repository.lastProblem else null
        val riepilogo = Riepilogo.of(configurato, problema, cartelle.map { it.second }, acceso, installato)
        val dubbia = cartelle.firstNotNullOfOrNull { it.second.doubtfulVersion }
        val istantanea = if (configurato) try {
            repository.currentSnapshot()
        } catch (_: SyncthingException) {
            null
        } else null
        return mapOf(
            "configured" to configurato, "installed" to installato, "running" to acceso,
            "problem" to problema?.name, "state" to riepilogo.state.name, "title" to riepilogo.title,
            "detail" to riepilogo.detail, "hasError" to riepilogo.hasError,
            "limit" to if (riepilogo.state == StatoComune.AGGIORNATA) limiteRiepilogo(dubbia) else null,
            "url" to repository.settings.url, "certificate" to repository.settings.certificate,
            "folders" to cartelle.map { (radice, stato) -> mappa(stato) + mapOf("path" to radice.path, "name" to radice.name) },
            "devices" to istantanea?.let { s ->
                s.devices.values.filter { it.id != s.myId }.map {
                    mapOf(
                        "name" to it.name, "paused" to it.paused, "connected" to (it.id in s.connected),
                        "lastSeen" to s.lastSeen[it.id]
                    )
                }
            }.orEmpty(),
        )
    }

    /** `disappears`: qualcosa sparisce, o potrebbe sparire, dagli altri dispositivi. */
    private suspend fun conseguenze(file: List<File>, spostando: Boolean, arrivo: File?): Map<String, Any?>? {
        if (file.isEmpty()) return null
        val letto = withTimeoutOrNull(8_000) { repository.consequences(file, arrivo) }
        // Senza chiave Ortix sa se la sua cartella è condivisa anche quando il segnale non si legge.
        val risposta = letto?.let { if (repository.isConfigured) it else ortix.aggiungi(it, file, arrivo) } ?: return mapOf(
            "text" to t(
                "Attenzione: Syncthing non ha risposto in tempo. Se questi file sono sincronizzati, spariranno anche dagli altri dispositivi.",
                "Warning: Syncthing did not answer in time. If these files are synced, they will also disappear from the other devices."
            ), "disappears" to true
        )
        val letta = repository.settings.lastSnapshot?.takenAt
        return testoConseguenze(risposta, spostando, letta, System.currentTimeMillis())
            ?.let { mapOf("text" to it, "disappears" to sparisceAltrove(risposta, letta)) }
    }

    private fun mappa(stato: FileSync): Map<String, Any?> {
        val aspetto = stato.aspetto()
        return mapOf(
            "state" to stato.state.name, "icon" to aspetto.icon.name, "tint" to aspetto.tint.name, "text" to aspetto.text,
            "note" to stato.nota(), "reason" to stato.reason, "show" to stato.isWorthShowing,
            "folder" to stato.folder?.name,
            "limit" to when {
                stato.state == SyncState.COPIED -> limiteConferma(stato.doubtfulVersion)
                stato.state == SyncState.FOLDER_ALIGNED -> limiteRiepilogo(stato.doubtfulVersion)
                else -> null
            },
            "devices" to stato.devices.map { d ->
                val (tinta, parte) = d.segmento(stato)
                mapOf("name" to d.device.name, "text" to d.testo(stato), "tint" to tinta.name, "fill" to parte.toDouble(), "connected" to d.connected, "lastSeen" to d.lastSeenMillis, "confirmedAt" to d.confirmedAtMillis)
            },
        )
    }

    /** Gli appunti si leggono solo quando l'utente tocca «Incolla». */
    private fun appunti(): String =
        clipboard.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.text?.toString()?.trim().orEmpty()

    /** Toglie la chiave dagli appunti, se è ancora lì: altre app potrebbero leggerla. */
    private fun dimentica(segreto: String) {
        if (appunti() != segreto) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) clipboard.clearPrimaryClip()
        else clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
    }

    private fun avvio(): Intent? = PACCHETTI.firstNotNullOfOrNull { context.packageManager.getLaunchIntentForPackage(it) }

    /** Apre Syncthing o, se manca, la sua pagina nel negozio di app o su F-Droid. */
    private fun apri(): Boolean = listOfNotNull(
        avvio(),
        Intent(Intent.ACTION_VIEW, "market://details?id=${PACCHETTI.first()}".toUri()),
        Intent(Intent.ACTION_VIEW, "https://f-droid.org/packages/${PACCHETTI.first()}".toUri()),
    ).any {
        try {
            context.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    /** Ascolta Syncthing solo finché l'interfaccia è in primo piano e lo chiede. */
    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        ascolto?.cancel()
        osservatore?.let { ortix.smetti(it) }
        var cambi = -1
        osservatore = ortix.osserva { events.success(cambi--) }
        ascolto = scope.launch {
            launch { repository.version.drop(1).collect { events.success(it) } }
            repository.watch()
        }
    }

    override fun onCancel(arguments: Any?) {
        ascolto?.cancel()
        ascolto = null
        osservatore?.let { ortix.smetti(it) }
        osservatore = null
    }

    fun dispose() = scope.cancel()

    companion object {
        const val CHANNEL = "it.ortix.foto/sync"
        const val EVENTS = "it.ortix.foto/sync_eventi"
        private val PACCHETTI = listOf(
            "com.github.catfriend1.syncthingfork", "com.github.catfriend1.syncthingandroid", "com.nutomic.syncthingandroid"
        )
    }
}
