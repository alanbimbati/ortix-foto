package it.ortix.foto.sync

/** Una cartella condivisa come la descrive la configurazione di Syncthing. */
data class StFolder(
    val id: String,
    val label: String,
    val path: String,
    /** sendreceive, sendonly, receiveonly o receiveencrypted. */
    val type: String,
    val paused: Boolean,
    /** Tutti i dispositivi della cartella, telefono compreso. */
    val deviceIds: List<String>,
    /** Tipo di versioning su questo telefono, vuoto se spento. */
    val versioning: String
) {
    val name: String get() = label.ifEmpty { id }

    /** Vero se una cancellazione fatta qui arriva agli altri. */
    val sendsChanges: Boolean get() = type == "sendreceive" || type == "sendonly"
}

data class StDevice(val id: String, val name: String, val paused: Boolean)

/** Fotografia di configurazione e collegamenti, presa in un certo momento. */
data class StSnapshot(
    val myId: String,
    val folders: List<StFolder>,
    val devices: Map<String, StDevice>,
    val connected: Set<String>,
    /** Millisecondi, assente se mai visto. */
    val lastSeen: Map<String, Long>,
    val takenAt: Long,
    /** Versione di Syncthing su questo telefono, per esempio "v2.2.0"; vuota se non si sa. */
    val version: String = ""
) {
    /**
     * Prima della 2.2 `availability` elenca anche i dispositivi che escludono il file e non ce
     * l'hanno. Conta la versione di questo telefono, non quella degli altri. Provato con 2.1.7 e
     * 2.2.0 (prove/verifica_ignorati.py); versioni non riconosciute valgono come vecchie.
     */
    val seesRemoteIgnores: Boolean
        get() {
            val (major, minor) = Regex("^v?(\\d+)\\.(\\d+)").find(version)?.destructured ?: return false
            return major.toInt() > 2 || (major.toInt() == 2 && minor.toInt() >= 2)
        }

    /** La versione, se le sue conferme possono essere false. */
    val doubtfulVersion: String? get() = version.takeIf { !seesRemoteIgnores }

    fun others(folder: StFolder): List<StDevice> =
        folder.deviceIds.filter { it != myId }.map { devices[it] ?: StDevice(it, it.take(7), false) }
}

/** Una voce dell'indice di Syncthing (parte `local` o `global` di db/file). */
data class IndexEntry(
    val size: Long,
    val modifiedMillis: Long,
    val deleted: Boolean,
    val ignored: Boolean,
    val invalid: Boolean,
    val directory: Boolean,
    val version: List<String>,
    val blocks: Int
)

data class IndexFile(
    val local: IndexEntry,
    val global: IndexEntry,
    /** Dispositivi collegati in questo momento che hanno la versione globale completa. */
    val available: Set<String>
)

/** Che cosa c'è davvero sul disco del telefono. */
data class DiskFile(
    val name: String,
    val size: Long,
    val modifiedMillis: Long,
    val directory: Boolean
)

/** L'ultima volta che Syncthing ha confermato una versione su un dispositivo. */
data class Confirmation(val version: List<String>, val atMillis: Long)

enum class SyncState {
    /** Il percorso non è in nessuna cartella di Syncthing. */
    OUTSIDE,
    /** In una cartella di Syncthing, senza conferme di adesso: segnale, o nessuno collegato. */
    LINKED,
    /** Syncthing è spento o non risponde. */
    UNREACHABLE,
    IGNORED,
    IN_PROGRESS,
    /** Confermato adesso da Syncthing su almeno un altro dispositivo. */
    COPIED,
    /** Confermato in passato; in questo momento il dispositivo non è collegato. */
    LAST_KNOWN,
    ONLY_HERE,
    CONFLICT,
    ERROR,
    UNKNOWN,
    /** Riepilogo di una cartella: a chi è collegato adesso, per l'indice, non manca nulla. */
    FOLDER_ALIGNED
}

enum class DeviceState {
    HAS_NOW,
    HAD_LAST_TIME,
    /** Spento: per l'indice non gli manca, ma nessuna conferma diretta. */
    PROBABLE,
    RECEIVING,
    MISSING,
    /** Collegato, non lo chiede e non dice di averlo: di solito lo ignora. */
    NOT_WANTED,
    /** Non ha accettato la cartella, oppure la tiene in pausa. */
    NOT_SHARING,
    PAUSED,
    UNKNOWN
}

data class DeviceStatus(
    val device: StDevice,
    val state: DeviceState,
    val connected: Boolean,
    val lastSeenMillis: Long?,
    val confirmedAtMillis: Long? = null,
    /** Percentuale di questo file (o della cartella) sul dispositivo, se nota. */
    val percent: Int? = null,
    /** Per le cartelle: quanti elementi mancano. */
    val missingItems: Int? = null
) {
    /** Solo per le cartelle: collegato adesso e, per l'indice, senza elementi mancanti. */
    val isUpdatedNow: Boolean get() = connected && state == DeviceState.PROBABLE
}

data class FileSync(
    val state: SyncState,
    val devices: List<DeviceStatus> = emptyList(),
    val folder: StFolder? = null,
    /** Spiegazione in parole semplici. */
    val reason: String? = null,
    /** Vero se [reason] riguarda dati vecchi perché Syncthing non risponde. */
    val stale: Boolean = false,
    val directory: Boolean = false,
    /** Cartella trovata dal segnale `.stfolder`, senza conferma da Syncthing. */
    val marker: Segnale? = null,
    /** Vero se è proprio la radice di una cartella collegata. */
    val isRoot: Boolean = false,
    /** Fuori da Syncthing, ma con cartelle collegate dentro. */
    val containsLinked: Boolean = false,
    /** Se le conferme sui file possono valere anche per chi li esclude: la versione che le dà. */
    val doubtfulVersion: String? = null
) {
    val isDoubtful: Boolean get() = doubtfulVersion != null

    /** Le voci senza niente da dire restano pulite nell'elenco. */
    val isWorthShowing: Boolean
        get() = when (state) {
            SyncState.OUTSIDE -> containsLinked
            SyncState.LINKED -> isRoot || marker == null
            else -> true
        }

    val haveNow: Int get() = devices.count { it.state == DeviceState.HAS_NOW }
    val haveKnown: Int
        get() = devices.count {
            it.state == DeviceState.HAS_NOW || it.state == DeviceState.HAD_LAST_TIME
        }

    /** Nessun altro dispositivo risulta averlo: serve al filtro "solo su questo telefono". */
    val hasNoCopy: Boolean
        get() = when (state) {
            SyncState.OUTSIDE, SyncState.IGNORED, SyncState.ONLY_HERE -> true
            SyncState.IN_PROGRESS, SyncState.CONFLICT, SyncState.ERROR -> haveKnown == 0
            else -> false
        }
}
