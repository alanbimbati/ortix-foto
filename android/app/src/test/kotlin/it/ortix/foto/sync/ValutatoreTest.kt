package it.ortix.foto.sync

import it.ortix.foto.sync.Valutatore.DeviceFacts
import it.ortix.foto.sync.Valutatore.FolderFacts
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ValutatoreTest {
    private val pc = StDevice("PC", "Pc", false)
    private val pi = StDevice("PI", "Raspberry", false)
    private val folder =
        StFolder("f", "Foto", "/x", "sendreceive", false, listOf("IO", "PC", "PI"), "")
    private val v1 = listOf("IO:1")
    private val disk = DiskFile("a.txt", 5, 1_000_000, false)

    private fun entry(
        version: List<String> = v1, size: Long = 5, deleted: Boolean = false,
        ignored: Boolean = false, invalid: Boolean = false, modified: Long = 1_000_000
    ) = IndexEntry(size, modified, deleted, ignored, invalid, false, version, 1)

    private fun index(vararg available: String, local: IndexEntry = entry(), global: IndexEntry = local) =
        IndexFile(local, global, available.toSet())

    private fun snapshot(vararg connected: String) = StSnapshot(
        "IO", listOf(folder), listOf(pc, pi).associateBy { it.id }, connected.toSet(),
        mapOf("PI" to 500L), 0
    )

    private fun eval(
        index: IndexFile?, disk: DiskFile = this.disk, connected: Array<String> = arrayOf("PC", "PI"),
        patterns: Ignorati? = null, error: String? = null, conflict: Boolean = false,
        folder: StFolder = this.folder, path: String = disk.name,
        facts: (StDevice) -> DeviceFacts = {
            DeviceFacts(it.id in connected, remoteState = "valid", needed = true, indexed = true)
        }
    ) = Valutatore.evaluateFile(
        disk, path, index, folder, snapshot(*connected), patterns, error, conflict, facts
    )

    @Test fun `copiato su due dispositivi`() {
        val sync = eval(index("PC", "PI"))
        assertEquals(SyncState.COPIED, sync.state)
        assertEquals(2, sync.haveNow)
        assertFalse(sync.hasNoCopy)
    }

    @Test fun `in invio verso un collegato`() {
        assertEquals(SyncState.IN_PROGRESS, eval(index()).state)
    }

    /** Il caso visto sulle istanze vere: ignorato e cancellato sul PC, remoteneed vuoto. */
    @Test fun `ignorato dall'altro non diventa verde`() {
        val sync = eval(index(), connected = arrayOf("PC")) {
            DeviceFacts(it.id == "PC", remoteState = "valid", needed = it.id == "PI", indexed = it.id == "PC")
        }
        assertEquals(SyncState.ONLY_HERE, sync.state)
        assertEquals(DeviceState.NOT_WANTED, sync.devices.first { it.device == pc }.state)
    }

    @Test fun `spento con conferma mostra ultimo dato e data`() {
        val sync = eval(index(), connected = emptyArray()) {
            DeviceFacts(false, Confirmation(v1, 400L), "unknown", false, true)
        }
        assertEquals(SyncState.LAST_KNOWN, sync.state)
        assertEquals(400L, sync.devices[0].confirmedAtMillis)
    }

    @Test fun `conferma di una versione vecchia non vale`() {
        val sync = eval(index(), connected = emptyArray()) {
            DeviceFacts(false, Confirmation(listOf("IO:0"), 400L), "unknown", true, true)
        }
        assertEquals(SyncState.ONLY_HERE, sync.state)
    }

    @Test fun `spento senza conferma resta sconosciuto`() {
        val sync = eval(index(), connected = emptyArray()) {
            DeviceFacts(false, null, "unknown", false, true)
        }
        assertEquals(SyncState.UNKNOWN, sync.state)
        assertFalse(sync.hasNoCopy)
    }

    @Test fun `mai collegato vuol dire solo qui`() {
        val sync = eval(index(), connected = emptyArray()) { DeviceFacts(false, null, "unknown", true) }
        assertEquals(SyncState.ONLY_HERE, sync.state)
    }

    @Test fun `ignorato, interno, mai visto`() {
        assertEquals(SyncState.IGNORED, eval(null, patterns = Ignorati(listOf("*.txt"))).state)
        assertEquals(SyncState.IGNORED, eval(index("PC", local = entry(ignored = true))).state)
        assertEquals(SyncState.IGNORED, eval(null, path = ".stversions/a.txt").state)
        assertEquals(SyncState.ONLY_HERE, eval(null, patterns = Ignorati(emptyList())).state)
    }

    @Test fun `cambiato sul disco dopo la scansione non e' mai verde`() {
        assertEquals(SyncState.ONLY_HERE, eval(index("PC"), disk.copy(size = 6)).state)
        assertEquals(SyncState.UNKNOWN, eval(index("PC"), disk.copy(modifiedMillis = 9_000_000)).state)
        assertEquals(SyncState.ONLY_HERE, eval(index("PC", local = entry(deleted = true))).state)
    }

    @Test fun `versione piu' nuova altrove`() {
        val sync = eval(index("PC", global = entry(listOf("IO:1", "PC:2"))))
        assertEquals(SyncState.IN_PROGRESS, sync.state)
        assertEquals(0, sync.haveNow)
    }

    @Test fun `modifica locale in sola ricezione resta qui`() {
        val sync = eval(
            index("PC", local = entry(invalid = true)), folder = folder.copy(type = "receiveonly")
        )
        assertEquals(SyncState.ONLY_HERE, sync.state)
    }

    @Test fun `errore e conflitto`() {
        assertEquals(SyncState.ERROR, eval(index("PC"), error = "permission denied").state)
        assertEquals(SyncState.CONFLICT, eval(index("PC"), conflict = true).state)
        val name = "a.sync-conflict-20261224-185256-KRJHWM3.txt"
        assertEquals(SyncState.CONFLICT, eval(index("PC"), disk.copy(name = name)).state)
    }

    @Test fun `la conferma si dimentica solo se il collegato e' attivo`() {
        val confirmation = Confirmation(v1, 1)
        assertTrue(Valutatore.shouldForget(DeviceFacts(true, confirmation, "valid"), false))
        assertFalse(Valutatore.shouldForget(DeviceFacts(true, confirmation, "unknown"), false))
        assertFalse(Valutatore.shouldForget(DeviceFacts(false, confirmation, "unknown"), false))
    }

    /** Nessuna combinazione di indizi, senza availability, deve dare il verde. */
    @Test fun `verde solo con availability`() {
        val booleans = listOf(true, false)
        for (connected in booleans) for (needed in listOf(true, false, null))
            for (indexed in booleans) for (state in listOf("valid", "paused", "notSharing", "unknown", null))
                for (confirmation in listOf(null, Confirmation(v1, 1))) {
                    val sync = eval(index()) { DeviceFacts(connected, confirmation, state, needed, indexed) }
                    assertNotEquals(SyncState.COPIED, sync.state)
                }
    }

    @Test fun `errori sulle cartelle vincono sul riepilogo`() {
        val summary = FileSync(SyncState.FOLDER_ALIGNED, directory = true)
        assertEquals(summary, Valutatore.withErrors(summary, null, emptyMap()))
        assertEquals(SyncState.ERROR, Valutatore.withErrors(summary, null, mapOf("a/b" to "no")).state)
        assertEquals(SyncState.ERROR, Valutatore.withErrors(summary, "ferma", emptyMap()).state)
    }

    @Test fun `la regola consigliata esclude il cestino`() {
        val rules = Ignorati(listOf(".OrtixCestino", ".OrtixCestino/**"))
        assertEquals(true, rules.matches(".OrtixCestino"))
        assertEquals(false, rules.matches("Foto"))
    }

    @Test fun `riepilogo cartella`() {
        fun summary(missing: Int?, indexed: Boolean = true) =
            Valutatore.evaluateFolder(folder, snapshot("PC")) {
                FolderFacts(it.id == "PC", "valid", indexed, missing, null)
            }.state
        assertEquals(SyncState.FOLDER_ALIGNED, summary(0))
        assertEquals(SyncState.IN_PROGRESS, summary(3))
        assertEquals(SyncState.UNKNOWN, summary(null))
        assertEquals(SyncState.ONLY_HERE, summary(0, indexed = false))
    }

    @Test fun `la cartella è aggiornata solo su chi è collegato adesso`() {
        fun summary(vararg connected: String, missingHere: Int = 0) =
            Valutatore.evaluateFolder(folder, snapshot(*connected), missingHere) {
                FolderFacts(it.id in connected, "valid", true, 0, null)
            }
        assertEquals(listOf("Pc"), summary("PC").devices.filter { it.isUpdatedNow }.map { it.device.name })
        assertEquals(SyncState.LINKED, summary().state)
        assertEquals(SyncState.IN_PROGRESS, summary("PC", "PI", missingHere = 2).state)
    }

    @Test fun `solo dalla 2,2 la conferma esclude chi ignora il file`() {
        fun sees(version: String) = snapshot("PC").copy(version = version).seesRemoteIgnores
        for (version in listOf("v2.2.0", "v2.2.0.2", "2.10.1", "v3.0.0-rc.1")) assertTrue(version, sees(version))
        for (version in listOf("v2.1.7", "v1.30.0", "v2.0.12", "", "unknown-dev")) assertFalse(version, sees(version))
    }
}
