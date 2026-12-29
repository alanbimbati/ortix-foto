package it.ortix.foto.sync

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/** La regola: mai far credere copiato un file non verificato. */
class AspettoTest {
    @Before fun lingua() {
        Lingua.italiano = true
    }

    private val pc = StDevice("PC", "Pc", false)
    private val folder = StFolder("f", "Foto", "/x", "sendreceive", false, listOf("IO", "PC"), "")

    private fun folderSync(version: String, connected: Boolean = true) = Valutatore.evaluateFolder(
        folder,
        StSnapshot(
            "IO", listOf(folder), mapOf("PC" to pc), if (connected) setOf("PC") else emptySet(),
            emptyMap(), 0, version
        )
    ) { Valutatore.FolderFacts(connected, "valid", true, 0, 100) }

    private fun fileSync(state: SyncState, device: DeviceState, doubtful: String? = null) =
        FileSync(state, listOf(DeviceStatus(pc, device, true, null)), doubtfulVersion = doubtful)

    // 1. «Aggiornata su» è un riepilogo

    @Test fun `la cartella aggiornata dice che è un riepilogo e non è mai verde`() {
        for (version in listOf("v2.2.0", "v2.1.7", "")) {
            val sync = folderSync(version)
            assertEquals(SyncState.FOLDER_ALIGNED, sync.state)
            assertEquals("Aggiornata su Pc ·\u00a0riepilogo", sync.aspetto().text)
            assertNotEquals(Tinta.VERDE, sync.aspetto().tint)
            assertNotEquals(Icona.COPIATO, sync.aspetto().icon)
            assertTrue(sync.reason!!, "non vede i file che l'altro dispositivo esclude" in sync.reason!!)
            // Niente 100% accanto al dispositivo.
            assertNull(sync.devices.single().percent)
            assertEquals("Non risulta mancargli nulla", sync.devices.single().testo(sync))
        }
    }

    @Test fun `la pagina iniziale dice che è un riepilogo`() {
        val sync = folderSync("v2.2.0")
        assertEquals("Riepilogo di 1 cartella, di adesso.", Riepilogo.of(true, null, listOf(sync), true, true).detail)
        assertEquals(
            "Riepilogo di 2 cartelle, di adesso.",
            Riepilogo.of(true, null, listOf(sync, sync), true, true).detail
        )
    }

    // 2. La frase sui singoli file

    @Test fun `ai singoli file si rimanda solo dalla 2,2`() {
        val certain = "Per la conferma guarda i singoli file"
        val elsewhere = "controlla sull'altro dispositivo"
        for (connected in listOf(true, false)) {
            for (version in listOf("v2.2.0", "v2.2.0.2", "v3.0.0")) {
                val reason = folderSync(version, connected).reason!!
                assertTrue(reason, certain in reason)
                assertFalse(reason, elsewhere in reason)
            }
            for (version in listOf("v2.1.7", "v1.30.0", "", "unknown-dev")) {
                val reason = folderSync(version, connected).reason!!
                assertFalse(reason, certain in reason)
                assertTrue(reason, elsewhere in reason)
            }
        }
        assertTrue("Syncthing 2.1.7" in folderSync("v2.1.7").reason!!)
        assertTrue("non riconosciuta" in folderSync("unknown-dev").reason!!)
    }

    // 3. «Ultimo dato noto»

    @Test fun `l'ultimo dato noto porta un avviso accanto al file`() {
        val sync = fileSync(SyncState.LAST_KNOWN, DeviceState.HAD_LAST_TIME)
        assertEquals("non confermato adesso", sync.nota())
        assertFalse("Aggiornato" in sync.aspetto().text)
        assertNotEquals(Tinta.VERDE, sync.aspetto().tint)
    }

    // 4. Conferme dubbie prima della 2.2

    @Test fun `un file dubbio non risulta mai aggiornato`() {
        for (version in listOf("v2.1.7", "")) {
            val sync = fileSync(SyncState.COPIED, DeviceState.HAS_NOW, version)
            val look = sync.aspetto()
            assertEquals("Forse su Pc: da controllare", look.text)
            assertEquals(Tinta.BLU, look.tint)
            assertEquals(Icona.DA_CONTROLLARE, look.icon)
            assertEquals("da controllare", sync.nota())
            assertFalse("conferma" in sync.devices.single().testo(sync))
        }
    }

    @Test fun `un file confermato resta verde e senza avvisi`() {
        val sync = fileSync(SyncState.COPIED, DeviceState.HAS_NOW)
        assertEquals("Aggiornato su Pc", sync.aspetto().text)
        assertEquals(Tinta.VERDE, sync.aspetto().tint)
        assertNull(sync.nota())
    }

    // 5. Avviso prima di eliminare o spostare

    private fun effetti(problema: Problema? = null, cartelle: List<StFolder> = listOf(folder), altri: List<StDevice> = listOf(pc)) =
        Conseguenza(altri, cartelle, emptyList(), emptyList(), emptyList(), problema)

    @Test fun `eliminare in una cartella sincronizzata nomina i dispositivi`() {
        val avviso = testoConseguenze(effetti(), false, null, 0)!!
        assertTrue(avviso, "sparirà anche da: Pc" in avviso && "«Foto»" in avviso)
        assertTrue("uscendo dalla cartella" in testoConseguenze(effetti(), true, null, 0)!!)
    }

    @Test fun `senza cartelle sincronizzate nessun avviso`() {
        assertNull(testoConseguenze(effetti(cartelle = emptyList(), altri = emptyList()), false, null, 0))
    }

    @Test fun `se Syncthing non risponde l'avviso resta`() {
        val muto = effetti(Problema.NON_RAGGIUNGIBILE, emptyList(), emptyList())
        assertTrue("spariranno anche dagli altri" in testoConseguenze(muto, false, null, 0)!!)
        assertTrue("letta 5 min fa" in testoConseguenze(muto, false, 0, 300_000)!!)
    }

    @Test fun `in inglese dice le stesse cose`() {
        try {
            Lingua.italiano = false
            assertEquals("Maybe on Pc: to be checked", fileSync(SyncState.COPIED, DeviceState.HAS_NOW, "v2.1.7").aspetto().text)
            assertEquals("Up to date on Pc", fileSync(SyncState.COPIED, DeviceState.HAS_NOW).aspetto().text)
        } finally {
            Lingua.italiano = true
        }
    }
}
