package it.ortix.foto.sync

/** Gli stessi stati, con le stesse parole, in tutte le app Ortix. */
enum class StatoComune(private val it: String, private val en: String) {
    NON_COLLEGATA("Non collegata", "Not linked"),
    /** Solo il segnale, oppure nessun altro dispositivo collegato adesso. */
    COLLEGATA("Collegata a Syncthing", "Linked to Syncthing"),
    IN_SINCRONIZZAZIONE("In sincronizzazione", "Syncing"),
    /** Solo con una conferma di adesso: segue il nome del dispositivo. */
    AGGIORNATA("Aggiornata su", "Up to date on"),
    SPENTO("Syncthing spento o non raggiungibile", "Syncthing off or unreachable");

    val text: String get() = t(it, en)
}

/** In ordine alfabetico, così gli stessi dispositivi si leggono sempre allo stesso modo. */
fun elenco(names: List<String>): String {
    val sorted = names.sortedBy { it.lowercase() }
    return if (sorted.size < 2) sorted.joinToString()
    else sorted.dropLast(1).joinToString() + t(" e ", " and ") + sorted.last()
}

private fun nome(version: String): String =
    if (version.removePrefix("v").firstOrNull()?.isDigit() == true) "Syncthing ${version.removePrefix("v")}"
    else t("una versione di Syncthing non riconosciuta", "an unrecognized Syncthing version")

/** Da mettere accanto a ogni conferma su un file: che cosa vale e che cosa no. */
fun limiteConferma(doubtfulVersion: String?): String = if (doubtfulVersion == null) {
    t(
        "Syncthing conferma che hanno questa versione. È quello che gli altri dispositivi " +
            "dichiarano: l'app non può guardare nei loro dischi.",
        "Syncthing confirms they have this version. That is what the other devices report: " +
            "the app cannot look at their disks."
    )
} else {
    t(
        "Syncthing conferma, ma può sbagliarsi: su questo telefono c'è ${nome(doubtfulVersion)}, che " +
            "può dire così anche quando l'altro dispositivo esclude il file e non ce l'ha. Se è " +
            "importante, controlla sull'altro dispositivo. Dalla versione 2.2 questo errore non c'è più.",
        "Syncthing confirms, but may be wrong: this phone runs ${nome(doubtfulVersion)}, which can say so " +
            "even when the other device ignores the file and does not have it. If it matters, check on " +
            "the other device. Version 2.2 and later no longer have this problem."
    )
}

/** Da mettere accanto a ogni «Aggiornata su»: un riepilogo non conferma i singoli file. */
fun limiteRiepilogo(doubtfulVersion: String?): String =
    t(
        "È un riepilogo: non vede i file che l'altro dispositivo esclude, e che quindi può non avere. ",
        "This is a summary: it does not see files the other device ignores, and so may not have. "
    ) + if (doubtfulVersion == null) {
            t("Per la conferma guarda i singoli file.", "For confirmation, look at each file.")
        } else {
            t(
                "Su questo telefono c'è ${nome(doubtfulVersion)}: neanche lo stato dei singoli file " +
                    "basta. Se è importante, controlla sull'altro dispositivo.",
                "This phone runs ${nome(doubtfulVersion)}: even the state of each file is not enough. " +
                    "If it matters, check on the other device."
            )
        }

fun quante(count: Int): String =
    if (count == 1) t("1 cartella", "1 folder") else t("$count cartelle", "$count folders")

/** Quadro di tutto il telefono, per la pagina iniziale. Codice puro. */
data class Riepilogo(
    val state: StatoComune,
    val title: String,
    val detail: String,
    val hasError: Boolean = false
) {
    companion object {
        /**
         * @param running senza chiave si può sapere solo se Syncthing è acceso; null se non si sa.
         */
        fun of(
            configured: Boolean,
            problem: Problema?,
            folders: List<FileSync>,
            running: Boolean?,
            installed: Boolean
        ): Riepilogo {
            fun state(state: StatoComune, detail: String) = Riepilogo(state, state.text, detail)
            if (configured && problem == Problema.NON_RAGGIUNGIBILE) {
                return state(
                    StatoComune.SPENTO,
                    (if (folders.isEmpty()) "" else quante(folders.size) + t(" su questo telefono. ", " on this phone. ")) +
                        t("Apri Syncthing per vedere lo stato di adesso.", "Open Syncthing to see the current state.")
                )
            }
            if (configured && problem != null) {
                return state(
                    if (folders.isEmpty()) StatoComune.NON_COLLEGATA else StatoComune.COLLEGATA,
                    problem.testo
                ).copy(
                    // «Collegata» sopra un certificato o una chiave rifiutati farebbe credere che tutto funzioni.
                    title = t("Collegamento a Syncthing da controllare", "Syncthing link needs attention"),
                    hasError = true
                )
            }
            if (folders.isEmpty()) {
                return state(
                    StatoComune.NON_COLLEGATA,
                    when {
                        configured -> t(
                            "Syncthing risponde, ma non ha cartelle su questo telefono.",
                            "Syncthing answers, but has no folders on this phone."
                        )
                        installed || running == true ->
                            t("Syncthing c'è, ma nessuna cartella risulta collegata.", "Syncthing is here, but no folder appears linked.")
                        else -> t(
                            "Nessuna cartella di questo telefono risulta collegata a Syncthing.",
                            "No folder on this phone appears linked to Syncthing."
                        )
                    }
                )
            }
            if (!configured) {
                return state(
                    StatoComune.COLLEGATA,
                    t("Ho trovato ${quante(folders.size)}.", "Found ${quante(folders.size)}.") + when (running) {
                        true -> t(" Syncthing è acceso.", " Syncthing is running.")
                        false -> t(" Syncthing adesso sembra spento.", " Syncthing seems to be off now.")
                        null -> ""
                    } + t(
                        " Con la chiave vedi anche su quali dispositivi sono i file.",
                        " With the key you also see which devices have the files."
                    )
                )
            }
            val broken = folders.count { it.state == SyncState.ERROR }
            if (broken > 0) {
                return Riepilogo(
                    StatoComune.COLLEGATA, t("Errore di sincronizzazione", "Sync error"),
                    t("Syncthing segnala un problema in ${quante(broken)}.", "Syncthing reports a problem in ${quante(broken)}."), hasError = true
                )
            }
            val moving = folders.count { it.state == SyncState.IN_PROGRESS }
            if (moving > 0) {
                return state(
                    StatoComune.IN_SINCRONIZZAZIONE,
                    t(
                        "Mancano ancora dei file in ${quante(moving)} su ${folders.size}.",
                        "Files are still missing in ${quante(moving)} of ${folders.size}."
                    )
                )
            }
            val updated = folders.count { it.state == SyncState.FOLDER_ALIGNED }
            val devices = folders.flatMap { it.devices }.groupBy { it.device.id }.values
                // Chi ha solo una parte delle cartelle non va nel titolo: farebbe credere troppo.
                .filter { statuses -> statuses.size == folders.size && statuses.all { it.isUpdatedNow } }
                .map { it.first().device.name }
            if (updated == folders.size && devices.isNotEmpty()) {
                return Riepilogo(
                    StatoComune.AGGIORNATA, "${StatoComune.AGGIORNATA.text} ${elenco(devices)}",
                    t("Riepilogo di ${quante(folders.size)}, di adesso.", "Summary of ${quante(folders.size)}, right now.")
                )
            }
            return state(
                StatoComune.COLLEGATA,
                if (updated == 0) quante(folders.size) + t(". Nessun altro dispositivo confermato adesso.", ". No other device confirmed now.")
                else t(
                    "Aggiornate $updated su ${folders.size}: guarda le singole cartelle.",
                    "$updated of ${folders.size} up to date: look at each folder."
                )
            )
        }
    }
}
