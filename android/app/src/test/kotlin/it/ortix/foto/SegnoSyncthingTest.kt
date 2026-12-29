package it.ortix.foto

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.io.File

class SegnoSyncthingTest {
    private val gita = File("/storage/emulated/0/DCIM/Gita")

    @Test
    fun `trova la cartella stessa o quella che la contiene`() {
        assertEquals(gita, SegnoSyncthing.radice(gita) { it == gita })
        assertEquals(File("/storage/emulated/0/DCIM"), SegnoSyncthing.radice(gita) { it.name == "DCIM" })
        assertNull(SegnoSyncthing.radice(gita) { false })
    }
}
