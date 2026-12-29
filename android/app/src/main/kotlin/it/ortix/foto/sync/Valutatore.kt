package it.ortix.foto.sync

import kotlin.math.abs

/**
 * Decide lo stato di un file. Codice puro, senza rete né Android, così ogni regola è provabile.
 *
 * Regola principale: [SyncState.COPIED] esce solo da `availability` di `db/file`, l'unico dato con
 * cui Syncthing conferma che un dispositivo collegato ha la versione attuale. `completion` e
 * `remoteneed` non bastano: danno 100% e "non manca" anche per i file che l'altro dispositivo
 * ignora e magari non ha più (vedi docs/stato-sincronizzazione.md).
 */
object Valutatore {
    /** Tolleranza sulla data: le schede SD in FAT arrotondano a due secondi. */
    private const val TIME_TOLERANCE_MILLIS = 2_000L

    /** Che cosa si sa di un dispositivo oltre ad `availability`. */
    data class DeviceFacts(
        val connected: Boolean,
        val confirmation: Confirmation? = null,
        /** `remoteState` di db/completion: valid, paused, notSharing o unknown. */
        val remoteState: String? = null,
        /** Il file è tra quelli che mancano al dispositivo; null se non si sa. */
        val needed: Boolean? = null,
        /** Il dispositivo ci ha mandato almeno una volta il suo indice. */
        val indexed: Boolean = false,
        val percent: Int? = null
    )

    fun evaluateFile(
        disk: DiskFile,
        relativePath: String,
        index: IndexFile?,
        folder: StFolder,
        snapshot: StSnapshot,
        ignorePatterns: Ignorati?,
        error: String?,
        hasConflictCopy: Boolean,
        facts: (StDevice) -> DeviceFacts
    ): FileSync {
        val others = snapshot.others(folder)
        fun none(state: SyncState, reason: String) = FileSync(
            state, others.map {
                DeviceStatus(
                    it, if (state == SyncState.UNKNOWN) DeviceState.UNKNOWN else DeviceState.MISSING,
                    it.id in snapshot.connected, snapshot.lastSeen[it.id]
                )
            }, folder, reason
        )

        if (Ignorati.isInternal(relativePath)) {
            return none(SyncState.IGNORED, t("File interno di Syncthing: non viene mai inviato.", "Internal Syncthing file: it is never sent."))
        }
        if (index?.local?.ignored == true || (index == null && ignorePatterns?.matches(relativePath) == true)) {
            return none(
                SyncState.IGNORED,
                t(
                    "Le regole di esclusione di questa cartella lo saltano: Syncthing non lo copia.",
                    "This folder's ignore rules skip it: Syncthing does not copy it."
                )
            )
        }
        if (error != null) {
            return none(SyncState.ERROR, t("Syncthing segnala un errore: $error", "Syncthing reports an error: $error"))
        }
        val local = index?.local
        if (local == null || local.deleted || local.version.isEmpty()) {
            return none(
                SyncState.ONLY_HERE,
                t(
                    "Syncthing non l'ha ancora visto: comparirà dopo la prossima scansione.",
                    "Syncthing has not seen it yet: it will show up after the next scan."
                )
            )
        }
        if (local.directory != disk.directory || (!disk.directory && local.size != disk.size)) {
            return none(
                SyncState.ONLY_HERE,
                t(
                    "È cambiato dopo l'ultima scansione: la versione di adesso risulta solo qui.",
                    "It changed after the last scan: the current version appears to be only here."
                )
            )
        }
        if (!disk.directory && abs(local.modifiedMillis - disk.modifiedMillis) > TIME_TOLERANCE_MILLIS) {
            return none(
                SyncState.UNKNOWN,
                t(
                    "La data del file è diversa da quella nota a Syncthing: serve una nuova scansione " +
                        "per sapere se gli altri hanno questa versione.",
                    "The file date differs from the one Syncthing knows: a new scan is needed to tell " +
                        "whether the others have this version."
                )
            )
        }
        if (local.invalid) {
            return none(
                SyncState.ONLY_HERE,
                if (folder.type.startsWith("receive")) {
                    t(
                        "Modificato qui, ma su questo telefono la cartella è di sola ricezione: " +
                            "la modifica non viene inviata.",
                        "Changed here, but this folder is receive-only on this phone: the change is not sent."
                    )
                } else {
                    t(
                        "Syncthing deve ricontrollare questo file prima di inviarlo.",
                        "Syncthing must check this file again before sending it."
                    )
                }
            )
        }
        if (local.version != index.global.version) {
            return FileSync(
                if (hasConflictCopy || Conflitti.isConflict(disk.name)) SyncState.CONFLICT
                else SyncState.IN_PROGRESS,
                others.map {
                    DeviceStatus(
                        it, DeviceState.UNKNOWN, it.id in snapshot.connected, snapshot.lastSeen[it.id]
                    )
                },
                folder,
                if (index.global.deleted) {
                    t(
                        "Un altro dispositivo l'ha cancellato: Syncthing sta per toglierlo anche da qui.",
                        "Another device deleted it: Syncthing is about to remove it from here too."
                    )
                } else {
                    t(
                        "Su un altro dispositivo c'è una versione diversa, che non è ancora arrivata qui.",
                        "Another device has a different version, which has not arrived here yet."
                    )
                }
            )
        }

        val statuses = others.map { device ->
            deviceStatus(device, index, facts(device), snapshot)
        }
        val now = statuses.count { it.state == DeviceState.HAS_NOW }
        val known = statuses.count { it.state == DeviceState.HAD_LAST_TIME }
        val probable = statuses.filter { it.state == DeviceState.PROBABLE }
        val receiving = statuses.any { it.state == DeviceState.RECEIVING }
        val isConflict = Conflitti.isConflict(disk.name)
        return when {
            isConflict || hasConflictCopy -> FileSync(
                SyncState.CONFLICT, statuses, folder,
                if (isConflict) {
                    t(
                        "È la copia di riserva creata da un conflitto: due dispositivi hanno cambiato lo stesso file.",
                        "This is the backup copy made by a conflict: two devices changed the same file."
                    )
                } else {
                    t(
                        "Di questo file esiste anche una copia in conflitto.",
                        "This file also has a conflicting copy."
                    )
                }
            )
            now > 0 -> FileSync(SyncState.COPIED, statuses, folder)
            known > 0 -> FileSync(
                SyncState.LAST_KNOWN, statuses, folder,
                t(
                    "Ultimo dato noto: chi lo aveva adesso non è collegato. Da allora può averlo " +
                        "cancellato, cambiato o escluso. Ricollegalo per saperlo.",
                    "Last known: the device that had it is not connected now. Since then it may have " +
                        "deleted, changed or ignored it. Reconnect it to find out."
                )
            )
            receiving -> FileSync(SyncState.IN_PROGRESS, statuses, folder, t("Invio in corso.", "Being sent."))
            probable.isNotEmpty() -> FileSync(
                SyncState.UNKNOWN, statuses, folder,
                probable.joinToString { it.device.name }.let {
                    t(
                        "Forse c'è su $it, che adesso non è collegato. Questa app non ha ancora potuto averne conferma.",
                        "It may be on $it, not connected now. This app could not confirm it yet."
                    )
                }
            )
            others.isEmpty() -> FileSync(
                SyncState.ONLY_HERE, statuses, folder, nonCondivisa()
            )
            else -> FileSync(
                SyncState.ONLY_HERE, statuses, folder, t("Nessun altro dispositivo risulta averlo.", "No other device appears to have it.")
            )
        }
    }

    private fun nonCondivisa() =
        t("Questa cartella non è condivisa con nessuno.", "This folder is not shared with anyone.")

    private fun deviceStatus(
        device: StDevice,
        index: IndexFile,
        facts: DeviceFacts,
        snapshot: StSnapshot
    ): DeviceStatus {
        val lastSeen = snapshot.lastSeen[device.id]
        if (device.id in index.available) {
            return DeviceStatus(device, DeviceState.HAS_NOW, true, lastSeen, percent = 100)
        }
        val confirmation = facts.confirmation?.takeIf { it.version == index.local.version }
        val state = when {
            facts.connected && facts.remoteState == "valid" -> when (facts.needed) {
                true -> DeviceState.RECEIVING
                false -> DeviceState.NOT_WANTED
                null -> DeviceState.UNKNOWN
            }
            // La data della conferma resta valida anche con cartella o dispositivo in pausa.
            confirmation != null -> DeviceState.HAD_LAST_TIME
            device.paused -> DeviceState.PAUSED
            facts.connected && facts.remoteState in setOf("notSharing", "paused") ->
                DeviceState.NOT_SHARING
            facts.connected -> DeviceState.UNKNOWN
            facts.needed == true || !facts.indexed -> DeviceState.MISSING
            facts.needed == false -> DeviceState.PROBABLE
            else -> DeviceState.UNKNOWN
        }
        return DeviceStatus(
            device, state, facts.connected, lastSeen,
            confirmation?.atMillis?.takeIf { state == DeviceState.HAD_LAST_TIME },
            facts.percent.takeIf { state == DeviceState.RECEIVING }
        )
    }

    /** Vero se la conferma salvata va tolta: collegato, cartella attiva, ma non dice di averlo. */
    fun shouldForget(facts: DeviceFacts, available: Boolean): Boolean =
        !available && facts.connected && facts.remoteState == "valid" && facts.confirmation != null

    data class FolderFacts(
        val connected: Boolean,
        val remoteState: String?,
        val indexed: Boolean,
        /** Elementi mancanti sotto la cartella; null se non si sa. */
        val missing: Int?,
        val percent: Int?
    )

    /** Gli errori vincono sul riepilogo: [errors] sono quelli della cartella o sotto di essa. */
    fun withErrors(summary: FileSync, folderError: String?, errors: Map<String, String>): FileSync {
        val reason = when {
            folderError != null -> t("Syncthing ha fermato questa cartella: $folderError", "Syncthing stopped this folder: $folderError")
            errors.isEmpty() -> return summary
            else -> {
                val (path, message) = errors.entries.first()
                if (errors.size == 1) {
                    t("Syncthing segnala un errore su «$path»: $message", "Syncthing reports an error on “$path”: $message")
                } else {
                    t(
                        "Syncthing segnala ${errors.size} errori, il primo su «$path»: $message",
                        "Syncthing reports ${errors.size} errors, the first on “$path”: $message"
                    )
                }
            }
        }
        return summary.copy(state = SyncState.ERROR, reason = reason)
    }

    /** Riepilogo di una cartella. Viene dall'indice, quindi non è mai verde. */
    fun evaluateFolder(
        folder: StFolder,
        snapshot: StSnapshot,
        /** Elementi che mancano ancora su questo telefono. */
        missingHere: Int = 0,
        facts: (StDevice) -> FolderFacts
    ): FileSync {
        val statuses = snapshot.others(folder).map { device ->
            val f = facts(device)
            val state = when {
                device.paused -> DeviceState.PAUSED
                f.connected && f.remoteState in setOf("notSharing", "paused") -> DeviceState.NOT_SHARING
                !f.indexed -> DeviceState.MISSING
                f.missing == null -> DeviceState.UNKNOWN
                f.missing > 0 -> if (f.connected) DeviceState.RECEIVING else DeviceState.MISSING
                else -> DeviceState.PROBABLE
            }
            DeviceStatus(
                device, state, f.connected, snapshot.lastSeen[device.id],
                // Il 100% di un riepilogo farebbe credere a una copia controllata.
                percent = f.percent.takeIf { state != DeviceState.PROBABLE }, missingItems = f.missing
            )
        }
        val aligned = statuses.count { it.isUpdatedNow }
        val before = statuses.filter { it.state == DeviceState.PROBABLE && !it.connected }
        val state = when {
            statuses.isEmpty() -> SyncState.ONLY_HERE
            missingHere > 0 -> SyncState.IN_PROGRESS
            aligned > 0 -> SyncState.FOLDER_ALIGNED
            statuses.any { it.state == DeviceState.RECEIVING } -> SyncState.IN_PROGRESS
            before.isNotEmpty() -> SyncState.LINKED
            statuses.any { it.state == DeviceState.UNKNOWN } -> SyncState.UNKNOWN
            else -> SyncState.ONLY_HERE
        }
        val reason = when (state) {
            SyncState.FOLDER_ALIGNED ->
                t(
                    "A Syncthing non risulta mancare nulla su $aligned " +
                        "${if (aligned == 1) "dispositivo" else "dispositivi"} di ${statuses.size}. ",
                    "Syncthing sees nothing missing on $aligned of ${statuses.size} devices. "
                ) +
                    limiteRiepilogo(snapshot.doubtfulVersion)
            SyncState.IN_PROGRESS ->
                if (missingHere > 0) {
                    t(
                        "Su questo telefono devono ancora arrivare $missingHere elementi.",
                        "$missingHere items still have to reach this phone."
                    )
                } else {
                    t("Mancano ancora dei file agli altri dispositivi.", "Other devices are still missing some files.")
                }
            SyncState.LINKED ->
                elenco(before.map { it.device.name }).let {
                    t(
                        "Adesso nessun dispositivo aggiornato è collegato. Ultimo dato noto: non mancava nulla a $it. ",
                        "No up-to-date device is connected now. Last known: nothing was missing on $it. "
                    )
                } +
                    limiteRiepilogo(snapshot.doubtfulVersion)
            SyncState.ONLY_HERE ->
                if (statuses.isEmpty()) nonCondivisa()
                else t(
                    "Nessun altro dispositivo risulta avere tutto il contenuto.",
                    "No other device appears to have everything."
                )
            else -> t("Syncthing non ha dato un riepilogo completo.", "Syncthing did not give a complete summary.")
        }
        return FileSync(
            state, statuses, folder, reason, directory = true,
            doubtfulVersion = snapshot.doubtfulVersion
        )
    }
}
