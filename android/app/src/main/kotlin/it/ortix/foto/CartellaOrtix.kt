package it.ortix.foto

import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import it.ortix.centro.CentroOrtix
import it.ortix.centro.CentroOrtix.Codici
import it.ortix.foto.sync.Conseguenza
import it.ortix.foto.sync.Ignorati
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

/** La cartella che l'app Ortix ha assegnato a Ortix Foto. */
class CartellaOrtix(private val context: Context) {
    private val centro = CentroOrtix(context)

    suspend fun stato(): Map<String, Any?> = withContext(Dispatchers.IO) {
        val stato = centro.stato()
        mapOf(
            // la versione dice se Ortix accetta la cartella che l'app gli passa
            "version" to versione(),
            "available" to stato.disponibile,
            "code" to stato.codice,
            "explanation" to stato.spiegazione,
            "path" to stato.percorso,
            "conflicts" to stato.conflitti,
            "ignored" to if (stato.assegnata) centro.ignorati().size else 0,
            "devices" to if (stato.assegnata) centro.dispositivi().map {
                mapOf("name" to it.nome, "connected" to it.collegato, "updated" to it.aggiornato)
            } else emptyList<Any>(),
        )
    }

    fun chiedi(activity: Activity, condividi: Boolean, percorso: String? = null): Boolean =
        if (condividi) centro.richiediCondivisione(activity) else centro.richiediCartella(activity, percorso)

    /** Apre Ortix; falso se non c'è. */
    fun apri(activity: Activity): Boolean {
        val avvio = activity.packageManager.getLaunchIntentForPackage(CentroOrtix.PACCHETTO) ?: return false
        activity.startActivity(avvio)
        return true
    }

    /** Null se Ortix non è installato. */
    private fun versione(): String? = try {
        context.packageManager.getPackageInfo(CentroOrtix.PACCHETTO, 0).versionName
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }

    /** Avvisa quando Ortix ha qualcosa di nuovo da dire; si smette con [smetti]. */
    fun osserva(ascolto: () -> Unit): Any? = centro.osserva { ascolto() }

    fun smetti(chiave: Any?) = centro.smetti(chiave)

    /** Aggiunge agli avvisi la cartella di Ortix, se è condivisa e i file ne escono. */
    suspend fun aggiungi(risposta: Conseguenza, file: List<File>, arrivo: File?): Conseguenza = withContext(Dispatchers.IO) {
        val stato = centro.stato()
        val percorsi = file.map { it.path }
        val assegnata = tocca(stato.codice, stato.percorso, percorsi, arrivo?.path)
        // gli album condivisi che non sono la cartella seguita da Ortix si riconoscono dal segnale
        val segnate = file.mapNotNull { SegnoSyncthing.radice(it) }.distinct()
            .mapNotNull { tocca(Codici.COLLEGATA, it.path, percorsi, arrivo?.path) }
        val nuove = (listOfNotNull(assegnata) + segnate).distinct().filter { it !in risposta.linkedOnly }
        if (nuove.isEmpty()) risposta else risposta.copy(linkedOnly = risposta.linkedOnly + nuove)
    }

    companion object {
        // Nel dubbio si avvisa: restano fuori solo gli stati in cui di sicuro non è condivisa.
        private val NON_CONDIVISA = setOf(Codici.NON_DISPONIBILE, Codici.NON_ASSEGNATA, Codici.NON_COLLEGATA)

        /** Nome della cartella da cui quei file sparirebbero, o null. */
        fun tocca(codice: String, cartella: String?, file: List<String>, arrivo: String?): String? {
            if (cartella == null || codice in NON_CONDIVISA) return null
            fun dentro(percorso: String) = percorso == cartella || percorso.startsWith("$cartella/")
            val coinvolti = file.any {
                // la cartella intera, o un antenato
                cartella == it || cartella.startsWith("$it/") ||
                    (dentro(it) && !Ignorati.isInternal(it.removePrefix("$cartella/")) && !(arrivo != null && dentro(arrivo)))
            }
            return if (coinvolti) File(cartella).name else null
        }
    }
}
