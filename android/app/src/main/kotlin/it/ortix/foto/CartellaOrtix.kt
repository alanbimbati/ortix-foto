package it.ortix.foto

import android.app.Activity
import android.content.Context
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

    /** Quello che Ortix sa: della cartella dell'app e, col contratto 2, di tutte quelle che Foto può vedere. */
    suspend fun stato(): Map<String, Any?> = withContext(Dispatchers.IO) {
        val contratto = centro.contratto()
        val stato = centro.stato()
        mapOf(
            "installed" to (CentroOrtix.impronta(context, CentroOrtix.PACCHETTO) != null),
            "contract" to contratto,
            "available" to stato.disponibile,
            "code" to stato.codice,
            "explanation" to stato.spiegazione,
            "path" to stato.percorso,
            "ignored" to if (stato.assegnata) centro.ignorati().size else 0,
            "conflicts" to if (stato.assegnata) centro.conflitti().map(::mappa) else emptyList<Any>(),
            "devices" to if (stato.assegnata) centro.dispositivi().map(::mappa) else emptyList<Any>(),
            "folders" to if (contratto >= 2) centro.cartelle().map(::mappa) else emptyList<Any>(),
        )
    }

    /** Una cartella sola, con dispositivi e conflitti; null se Ortix non la fa vedere a Foto. */
    suspend fun cartella(percorso: String): Map<String, Any?>? = withContext(Dispatchers.IO) {
        val cartella = centro.cartella(percorso) ?: return@withContext null
        mappa(cartella) + mapOf(
            "devices" to if (cartella.condivisa) centro.dispositivi(percorso).map(::mappa) else emptyList<Any>(),
            "conflictList" to centro.conflitti(percorso).map(::mappa),
        )
    }

    private fun mappa(c: CentroOrtix.Cartella): Map<String, Any?> = mapOf(
        "path" to c.percorso, "code" to c.codice, "explanation" to c.spiegazione,
        "shared" to c.condivisa, "assigned" to c.assegnata,
    )

    private fun mappa(d: CentroOrtix.Dispositivo) = mapOf("name" to d.nome, "connected" to d.collegato, "updated" to d.aggiornato)

    private fun mappa(c: CentroOrtix.Conflitto) = mapOf("copy" to c.copia, "original" to c.originale)

    /** Apre in Ortix la schermata richiesta; falso se non si può. */
    suspend fun chiedi(activity: Activity, richiesta: Richiesta, percorso: String? = null, titolo: String? = null): Boolean =
        withContext(Dispatchers.IO) {
            when (richiesta) {
                Richiesta.CARTELLA -> centro.richiediCartella(activity, percorso)
                Richiesta.CONDIVIDI -> centro.richiediCondivisione(activity)
                Richiesta.REVOCA -> centro.richiediRevoca(activity)
                Richiesta.ALBUM -> percorso != null && centro.richiediCondivisioneCartella(activity, percorso, CentroOrtix.ALBUM_FOTO, titolo)
            }
        }

    enum class Richiesta { CARTELLA, CONDIVIDI, REVOCA, ALBUM }

    /** Apre Ortix; falso se non c'è. */
    fun apri(activity: Activity): Boolean {
        val avvio = activity.packageManager.getLaunchIntentForPackage(CentroOrtix.PACCHETTO) ?: return false
        activity.startActivity(avvio)
        return true
    }

    /** Avvisa quando Ortix ha qualcosa di nuovo da dire; si smette con [smetti]. */
    fun osserva(ascolto: () -> Unit): Any? = centro.osserva { ascolto() }

    fun smetti(chiave: Any?) = centro.smetti(chiave)

    /** Aggiunge agli avvisi la cartella di Ortix, se è condivisa e i file ne escono. */
    suspend fun aggiungi(risposta: Conseguenza, file: List<File>, arrivo: File?): Conseguenza = withContext(Dispatchers.IO) {
        val stato = centro.stato()
        val percorsi = file.map { it.path }
        val assegnata = tocca(stato.codice, stato.percorso, percorsi, arrivo?.path)
        // le altre cartelle condivise che Ortix fa vedere (contratto 2)
        val altre = centro.cartelle().filter { it.condivisa }
            .mapNotNull { tocca(it.codice, it.percorso, percorsi, arrivo?.path) }
        // quelle che Ortix non mostra a Foto si riconoscono dal segnale
        val segnate = file.mapNotNull { SegnoSyncthing.radice(it) }.distinct()
            .mapNotNull { tocca(Codici.COLLEGATA, it.path, percorsi, arrivo?.path) }
        val nuove = (listOfNotNull(assegnata) + altre + segnate).distinct().filter { it !in risposta.linkedOnly }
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
