package it.ortix.foto.sync

/** Colori degli stati. Ogni stato ha anche un'icona diversa: il colore non è mai l'unico indizio. */
enum class Tinta { VERDE, BLU, ARANCIO, ROSSO, GRIGIO, TENUE }

enum class Icona {
    COLLEGATA, FUORI, SPENTO, IGNORATO, IN_CORSO, DA_CONTROLLARE, COPIATO, ULTIMO_NOTO, SOLO_QUI, CONFLITTO, ERRORE,
    SCONOSCIUTO, ALLINEATA
}

class Aspetto(val icon: Icona, val tint: Tinta, val text: String)

/** «Pc e Raspberry» finché ci sta, poi «3 dispositivi di 5». */
private fun FileSync.nomi(condition: (DeviceStatus) -> Boolean): String {
    val names = devices.filter(condition).map { it.device.name }
    return if (names.size <= 2) elenco(names)
    else t("${names.size} dispositivi di ${devices.size}", "${names.size} of ${devices.size} devices")
}

fun FileSync.aspetto(): Aspetto = when (state) {
    SyncState.OUTSIDE -> if (containsLinked) {
        Aspetto(Icona.COLLEGATA, Tinta.GRIGIO, t("Contiene cartelle collegate", "Contains linked folders"))
    } else {
        Aspetto(Icona.FUORI, Tinta.GRIGIO, if (directory) t("Non collegata", "Not linked") else t("Non collegato", "Not linked"))
    }
    SyncState.LINKED -> Aspetto(
        Icona.COLLEGATA, Tinta.BLU,
        if (directory && (isRoot || marker == null)) StatoComune.COLLEGATA.text
        else t("In una cartella collegata a Syncthing", "In a folder linked to Syncthing")
    )
    SyncState.UNREACHABLE -> Aspetto(Icona.SPENTO, Tinta.GRIGIO, StatoComune.SPENTO.text)
    SyncState.IGNORED -> Aspetto(Icona.IGNORATO, Tinta.GRIGIO, t("Escluso dalla sincronizzazione", "Excluded from syncing"))
    SyncState.IN_PROGRESS -> Aspetto(Icona.IN_CORSO, Tinta.ARANCIO, StatoComune.IN_SINCRONIZZAZIONE.text)
    SyncState.COPIED -> {
        val names = nomi { it.state == DeviceState.HAS_NOW }
        if (isDoubtful) {
            Aspetto(Icona.DA_CONTROLLARE, Tinta.BLU, t("Forse su $names: da controllare", "Maybe on $names: to be checked"))
        } else {
            Aspetto(Icona.COPIATO, Tinta.VERDE, t("Aggiornato su $names", "Up to date on $names"))
        }
    }
    SyncState.LAST_KNOWN -> nomi { it.state == DeviceState.HAD_LAST_TIME }.let {
        Aspetto(Icona.ULTIMO_NOTO, Tinta.BLU, t("Ultimo dato noto: su $it", "Last known: on $it"))
    }
    SyncState.ONLY_HERE -> Aspetto(
        Icona.SOLO_QUI, Tinta.ARANCIO,
        if (directory) t("Contenuto non completo altrove", "Content not complete elsewhere")
        else t("Solo su questo telefono", "Only on this phone")
    )
    SyncState.CONFLICT -> Aspetto(Icona.CONFLITTO, Tinta.ROSSO, t("In conflitto", "In conflict"))
    SyncState.ERROR -> Aspetto(Icona.ERRORE, Tinta.ROSSO, t("Errore di sincronizzazione", "Sync error"))
    SyncState.UNKNOWN -> Aspetto(Icona.SCONOSCIUTO, Tinta.GRIGIO, t("Stato sconosciuto", "Unknown state"))
    SyncState.FOLDER_ALIGNED -> Aspetto(
        Icona.ALLINEATA, Tinta.BLU,
        "${StatoComune.AGGIORNATA.text} ${nomi { it.isUpdatedNow }} ·\u00a0" + t("riepilogo", "summary")
    )
}

/** In breve, accanto ai singoli file, quando l'icona da sola farebbe credere troppo. */
fun FileSync.nota(): String? = when {
    directory -> null
    state == SyncState.COPIED && isDoubtful -> t("da controllare", "to be checked")
    state == SyncState.LAST_KNOWN -> t("non confermato adesso", "not confirmed now")
    else -> null
}

/** Un segmento della barra per dispositivo: tinta e parte piena. */
fun DeviceStatus.segmento(sync: FileSync): Pair<Tinta, Float> = when (state) {
    DeviceState.HAS_NOW -> (if (sync.isDoubtful) Tinta.BLU else Tinta.VERDE) to 1f
    DeviceState.HAD_LAST_TIME -> Tinta.BLU to 1f
    DeviceState.PROBABLE -> if (sync.directory && connected) Tinta.BLU to 1f else Tinta.TENUE to 1f
    DeviceState.RECEIVING -> Tinta.ARANCIO to (percent ?: 50).coerceIn(10, 100) / 100f
    else -> Tinta.TENUE to 1f
}

fun DeviceStatus.testo(sync: FileSync): String {
    val missing = missingItems
    return when (state) {
        DeviceState.HAS_NOW ->
            if (sync.isDoubtful) t("Secondo Syncthing ce l'ha: da controllare", "Syncthing says it has it: to be checked")
            else t("Syncthing conferma: ha la versione attuale", "Syncthing confirms: it has the current version")
        DeviceState.HAD_LAST_TIME -> t("L'aveva l'ultima volta che era collegato", "It had it the last time it was connected")
        DeviceState.PROBABLE -> when {
            !sync.directory -> t("Forse ce l'ha: non confermato", "It may have it: not confirmed")
            connected -> t("Non risulta mancargli nulla", "Nothing appears to be missing")
            else -> t("L'ultima volta non risultava mancargli nulla", "Last time, nothing appeared to be missing")
        }
        DeviceState.RECEIVING ->
            if (missing != null) t("Mancano $missing elementi", "$missing items missing") else t("Lo sta ricevendo", "It is receiving it")
        DeviceState.MISSING -> when {
            missing != null && missing > 0 -> t("Mancano almeno $missing elementi", "At least $missing items missing")
            else -> t("Non risulta avere questa versione", "It does not appear to have this version")
        }
        DeviceState.NOT_WANTED -> t("Non lo tiene: di solito vuol dire che lo esclude", "It does not keep it: usually this means it ignores it")
        DeviceState.NOT_SHARING -> t("Non ha accettato questa cartella, o l'ha messa in pausa", "It has not accepted this folder, or has paused it")
        DeviceState.PAUSED -> t("Dispositivo in pausa", "Device paused")
        DeviceState.UNKNOWN -> t("Non si sa", "Not known")
    }
}

/** Qualcosa sparisce dagli altri dispositivi, o non si può escluderlo. */
fun sparisceAltrove(result: Conseguenza, readAt: Long?): Boolean =
    result.devices.isNotEmpty() || result.linkedOnly.isNotEmpty() || (result.problem != null && readAt == null)

/** Avviso prima di eliminare o spostare, con i nomi dei dispositivi coinvolti; null se non tocca nessuno. */
fun testoConseguenze(result: Conseguenza, moving: Boolean, readAt: Long?, now: Long): String? {
    val parts = mutableListOf<String>()
    if (result.folders.isNotEmpty()) {
        val folders = result.folders.joinToString { it.name }
        val names = result.devices.joinToString { it.name }
        parts += when {
            result.devices.isEmpty() -> t(
                "La cartella sincronizzata $folders non è condivisa con altri dispositivi.",
                "The synced folder $folders is not shared with other devices."
            )
            moving -> t(
                "Attenzione: uscendo dalla cartella sincronizzata «$folders» sparirà anche da: $names. Chi è spento lo perderà quando si ricollega.",
                "Warning: by leaving the synced folder “$folders” it will also disappear from: $names. Devices that are off will lose it when they reconnect."
            )
            else -> t(
                "Attenzione: è nella cartella sincronizzata «$folders», quindi sparirà anche da: $names. Chi è spento lo perderà quando si ricollega.",
                "Warning: it is in the synced folder “$folders”, so it will also disappear from: $names. Devices that are off will lose it when they reconnect."
            )
        }
    }
    if (result.linkedOnly.isNotEmpty()) {
        val names = result.linkedOnly.joinToString()
        parts += t(
            "Attenzione: ${if (moving) "esce da" else "è in"} «$names», collegata a Syncthing. Se la cartella è condivisa, sparirà anche dagli altri dispositivi.",
            "Warning: it ${if (moving) "is leaving" else "is in"} “$names”, linked to Syncthing. If the folder is shared, it will also disappear from the other devices."
        )
    }
    if (result.wholeFolders.isNotEmpty()) {
        val names = result.wholeFolders.joinToString { it.name }
        parts += t(
            "Contiene per intero la cartella di Syncthing $names: Syncthing si fermerà con un errore finché non la togli o la ricrei.",
            "It contains the whole Syncthing folder $names: Syncthing will stop with an error until you remove or recreate it."
        )
    }
    if (result.localOnlyFolders.isNotEmpty()) {
        val names = result.localOnlyFolders.joinToString { it.name }
        parts += t(
            "«$names» qui è di sola ricezione: gli altri dispositivi tengono la loro copia.",
            "“$names” is receive-only here: the other devices keep their copy."
        )
    }
    result.problem?.let {
        parts += it.testo + if (readAt != null) {
            val minutes = ((now - readAt) / 60_000).coerceAtLeast(0)
            val age = when {
                minutes < 60 -> t("$minutes min fa", "$minutes min ago")
                minutes < 48 * 60 -> t("${minutes / 60} ore fa", "${minutes / 60} hours ago")
                else -> t("${minutes / 1440} giorni fa", "${minutes / 1440} days ago")
            }
            t(" L'avviso usa la configurazione letta $age.", " This warning uses the configuration read $age.")
        } else {
            t(
                " Se questi file sono sincronizzati, spariranno anche dagli altri dispositivi.",
                " If these files are synced, they will also disappear from the other devices."
            )
        }
    }
    return parts.joinToString("\n\n").ifEmpty { null }
}
