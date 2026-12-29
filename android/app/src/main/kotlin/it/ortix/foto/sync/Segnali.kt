package it.ortix.foto.sync

import java.io.File
import java.io.IOException

/** Una cartella con il segnale di Syncthing. */
data class Segnale(
    val root: File,
    /** Identificativo della cartella, solo se il segnale lo riporta. */
    val id: String?
)

/**
 * Riconosce le cartelle di Syncthing dal segnale nascosto `.stfolder`, senza chiave e senza rete.
 *
 * Il segnale prova solo che la cartella è stata aggiunta a Syncthing: resta anche dopo averla tolta
 * e si copia insieme ai file. Non dice se Syncthing è acceso né se i dati sono arrivati altrove.
 */
object Segnali {
    const val MARKER = ".stfolder"
    private const val MAX_DEPTH = 8
    private const val MAX_DIRECTORIES = 30_000
    private const val RECENT_MILLIS = 2 * 60_000L

    /** Il segnale di questa precisa cartella, o null. */
    fun read(directory: File): Segnale? {
        val marker = File(directory, MARKER)
        if (!marker.exists()) return null
        return Segnale(directory, readId(marker))
    }

    /** Il segnale più vicino, partendo da [file] e salendo. Le cartelle non leggibili non contano. */
    fun find(file: File): Segnale? {
        var directory: File? = file
        while (directory != null) {
            read(directory)?.let { return it }
            directory = directory.parentFile
        }
        return null
    }

    /**
     * Syncthing 2 scrive `syncthing-folder-xxxxxx.txt` con una riga `folderID:`. Se la cartella è
     * stata creata da Syncthing-Fork c'è invece solo `DO_NOT_DELETE.txt`, senza identificativo.
     */
    private fun readId(marker: File): String? = try {
        marker.listFiles { file ->
            file.name.startsWith("syncthing-folder-") && file.length() in 1..4_096
        }?.firstNotNullOfOrNull { file ->
            file.readLines().firstOrNull { it.startsWith("folderID:") }
                ?.removePrefix("folderID:")?.trim()?.ifEmpty { null }
        }
    } catch (e: IOException) {
        null
    }

    /**
     * Cerca le cartelle collegate sotto [roots]. Non scende in quelle già trovate, in quelle
     * nascoste e in `Android`, dove le app non possono comunque guardare.
     */
    fun scan(roots: List<File>): List<Segnale> {
        val found = mutableListOf<Segnale>()
        var visited = 0
        val queue = ArrayDeque(roots.map { it to 0 })
        while (queue.isNotEmpty() && visited++ < MAX_DIRECTORIES) {
            val (directory, depth) = queue.removeFirst()
            val marker = read(directory)
            if (marker != null) {
                found += marker
                // Una memoria intera collegata può contenerne altre più precise.
                if (depth > 0) continue
            }
            if (depth >= MAX_DEPTH) continue
            directory.listFiles { file ->
                !file.name.startsWith(".") && !(depth == 0 && file.name == "Android") &&
                    file.isDirectory
            }?.sortedBy { it.name }?.forEach { queue += it to depth + 1 }
        }
        return found
    }

    /** File temporanei scritti da poco da Syncthing: qualcosa sta arrivando, o arrivava ora. */
    fun isReceiving(directory: File, now: Long): Boolean =
        directory.listFiles { file ->
            file.name.startsWith(".syncthing.") && file.name.endsWith(".tmp") &&
                // Le copie a metà di quest'app usano lo stesso prefisso.
                !file.name.startsWith(".syncthing.ortixfile-")
        }.orEmpty().any { now - it.lastModified() in 0..RECENT_MILLIS }
}
