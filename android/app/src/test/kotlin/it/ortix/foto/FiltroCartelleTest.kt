package it.ortix.foto

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FiltroCartelleTest {
    private val interna = "/storage/emulated/0/"
    private val scheda = "/storage/1234-ABCD"
    private val filtro = FiltroCartelle.predefinito(listOf(interna, scheda))

    @Test fun `DCIM e Pictures con le sottocartelle, su tutte le memorie`() {
        for (memoria in listOf("/storage/emulated/0", scheda)) {
            assertTrue(filtro.accetta("$memoria/DCIM/Camera/a.jpg"))
            assertTrue(filtro.accetta("$memoria/DCIM/a.jpg"))
            assertTrue(filtro.accetta("$memoria/Pictures/Viaggi/2024/Roma/b.mp4"))
            assertTrue(filtro.accetta("$memoria/pictures/b.jpg"))
            // gli album ricevuti con Ortix; il resto di Ortix no
            assertTrue(filtro.accetta("$memoria/Ortix/Foto/Gita/a.jpg"))
            assertFalse(filtro.accetta("$memoria/Ortix/Note/a.jpg"))
        }
    }

    @Test fun `il resto resta fuori`() {
        for (p in listOf(
            "Download/a.jpg", "Movies/a.mp4", "a.jpg", "Android/media/com.whatsapp/a.jpg", "Pictures2/a.jpg", "DCIMvecchia/a.jpg",
            "Documents/DCIM/a.jpg", "Documents/Pictures/a.jpg"
        )) assertFalse(p, filtro.accetta("$interna$p"))
        assertFalse(filtro.accetta(null))
        assertFalse(filtro.accetta("/storage/9999-9999/DCIM/a.jpg"))
    }

    @Test fun `copie vecchie e temporanei di Syncthing restano fuori`() {
        for (p in listOf(
            ".stversions/a.jpg", "Camera/.stversions/a~20240101-101010.jpg", ".stfolder/a.jpg", ".syncthing.a.jpg.tmp",
            "Camera/~syncthing~a.jpg.tmp", "Camera/.syncthing.a.jpg.jpg"
        )) assertFalse(p, filtro.accetta("${interna}DCIM/$p"))
        assertTrue(filtro.accetta("${interna}DCIM/syncthing.jpg"))
        assertTrue(filtro.accetta("${interna}DCIM/stversions/a.jpg"))
    }

    @Test fun `la condizione tiene i caratteri speciali alla lettera`() {
        val (sql, valori) = FiltroCartelle(listOf("/storage/emulated/0/Foto_100%/")).condizione()
        assertEquals(sql.count { it == '?' }, valori.size)
        assertEquals("/storage/emulated/0/Foto\\_100\\%/%", valori[0])
        assertTrue("%/.stversions/%" in valori)
    }

    @Test fun `senza cartelle non si legge niente`() {
        val (sql, valori) = FiltroCartelle(listOf("", "/")).condizione()
        assertEquals("0", sql)
        assertEquals(0, valori.size)
        assertFalse(FiltroCartelle(emptyList()).accetta("${interna}DCIM/a.jpg"))
    }

    @Test fun `si unisce a un'altra selezione senza allargarla`() {
        val (sql, valori) = filtro.unisci("a = ? OR b = ?", arrayOf("1", "2"))
        assertTrue(sql, sql.startsWith("(a = ? OR b = ?) AND ("))
        assertArrayEquals(arrayOf("1", "2"), valori.copyOf(2))
        assertEquals(sql.count { it == '?' }, valori.size)
    }
}
