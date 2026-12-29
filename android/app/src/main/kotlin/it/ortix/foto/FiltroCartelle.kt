package it.ortix.foto

import android.content.Context
import android.provider.MediaStore
import deckers.thibault.aves.storage.StorageUtils

/**
 * Quali cartelle guarda Ortix Foto. Le condizioni entrano nella richiesta al Media Store: ciò che
 * sta fuori non viene letto, quindi non finisce nell'indice dell'app.
 */
class FiltroCartelle(radici: Collection<String>) {
    private val radici = radici.map { it.trimEnd('/') + "/" }.filter { it.length > 1 }.distinct()

    fun accetta(percorso: String?): Boolean {
        percorso ?: return false
        return radici.any { percorso.startsWith(it, ignoreCase = true) } && !daIgnorare(percorso)
    }

    /** Condizione SQL e valori, da unire ad altre con AND. */
    fun condizione(): Pair<String, Array<String>> {
        val colonna = MediaStore.MediaColumns.DATA
        // Senza radici non si legge niente: mai tutta la memoria per sbaglio.
        if (radici.isEmpty()) return "0" to emptyArray()
        val dentro = radici.joinToString(" OR ", "(", ")") { "$colonna LIKE ? ESCAPE '\\'" }
        val fuori = ESCLUSI_SQL.joinToString("") { " AND $colonna NOT LIKE ? ESCAPE '\\'" }
        return dentro + fuori to (radici.map { letterale(it) + "%" } + ESCLUSI_SQL).toTypedArray()
    }

    fun unisci(selezione: String?, valori: Array<String>?): Pair<String, Array<String>> {
        val (sql, argomenti) = condizione()
        return if (selezione == null) sql to argomenti
        else "($selezione) AND $sql" to arrayOf(*valori.orEmpty(), *argomenti)
    }

    /** Cartelle con foto o video che restano fuori, con quanti ne hanno. Solo per farle scegliere. */
    fun altreCartelle(context: Context): Map<String, Int> {
        val conti = HashMap<String, Int>()
        for (raccolta in listOf(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, MediaStore.Video.Media.EXTERNAL_CONTENT_URI)) {
            context.contentResolver.query(raccolta, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use { cursore ->
                while (cursore.moveToNext()) {
                    val percorso = cursore.getString(0) ?: continue
                    if (accetta(percorso) || daIgnorare(percorso)) continue
                    conti.merge(percorso.substringBeforeLast('/'), 1, Int::plus)
                }
            }
        }
        return conti
    }

    companion object {
        val CARTELLE_PREDEFINITE = listOf("DCIM", "Pictures", "Ortix/Foto")

        private val ESCLUSI_SQL = listOf("%/.stversions/%", "%/.stfolder/%", "%/.syncthing.%", "%/~syncthing~%")

        /** Copie vecchie e file a metà di Syncthing. */
        fun daIgnorare(percorso: String): Boolean {
            val parti = percorso.split('/')
            return parti.dropLast(1).any { it.equals(".stversions", true) || it.equals(".stfolder", true) } ||
                    parti.any { it.startsWith(".syncthing.", true) || it.startsWith("~syncthing~", true) }
        }

        fun predefinito(memorie: List<String>) =
            FiltroCartelle(memorie.flatMap { m -> CARTELLE_PREDEFINITE.map { "${m.trimEnd('/')}/$it" } })

        /** [radici] arriva dall'interfaccia; se manca valgono solo DCIM e Pictures. */
        fun da(context: Context, radici: List<String>?) =
            if (radici != null) FiltroCartelle(radici) else predefinito(StorageUtils.getVolumePaths(context))

        private fun letterale(testo: String) =
            testo.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    }
}
