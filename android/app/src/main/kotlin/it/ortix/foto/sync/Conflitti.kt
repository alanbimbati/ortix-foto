package it.ortix.foto.sync

/** Riconosce i nomi che Syncthing dà alle copie in conflitto. */
object Conflitti {
    private val REGEX = Regex("""^(.*)\.sync-conflict-(\d{8})-(\d{6})-([A-Z2-7]{7})(\..*)?$""")

    data class Info(val originalName: String, val date: String, val time: String, val device: String)

    fun parse(name: String): Info? {
        val match = REGEX.matchEntire(name) ?: return null
        val (base, date, time, device, extension) = match.destructured
        return Info(base + extension, date, time, device)
    }

    fun isConflict(name: String): Boolean = ".sync-conflict-" in name && parse(name) != null
}
