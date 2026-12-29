package it.ortix.foto

import java.io.File

/**
 * Syncthing lascia `.stfolder` alla radice di ogni cartella che sincronizza e lo toglie quando smette.
 * Si vede anche senza parlare con nessuno: dice se un album viaggia, non con chi.
 */
object SegnoSyncthing {
    /** La cartella sincronizzata che contiene [cartella], lei compresa; null se non c'è. */
    fun radice(cartella: File, segnata: (File) -> Boolean = { File(it, ".stfolder").exists() }): File? =
        generateSequence(cartella.absoluteFile) { it.parentFile }.firstOrNull(segnata)
}
