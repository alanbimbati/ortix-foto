package it.ortix.foto

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RitaglioVideoTest {
    @Test fun `le frazioni diventano pixel`() {
        assertArrayEquals(intArrayOf(100, 50, 300, 150), RitaglioHandler.lati(400, 200, .25, .25, .75, .75))
        assertArrayEquals(intArrayOf(0, 0, 400, 200), RitaglioHandler.lati(400, 200, -1.0, 0.0, 1.5, 1.0))
    }

    @Test fun `il ritaglio non è mai vuoto`() {
        for (v in listOf(0.0, .5, 1.0)) {
            val (l, t, r, b) = RitaglioHandler.lati(3, 1, v, v, v, v).toList()
            assertTrue("$v", r > l && b > t && r <= 3 && b <= 1 && l >= 0 && t >= 0)
        }
    }

    @Test fun `PNG e WebP restano, il resto diventa JPEG`() {
        assertEquals("image/png", RitaglioHandler.tipoUscita("image/png"))
        assertEquals("image/webp", RitaglioHandler.tipoUscita("image/webp"))
        assertEquals("image/jpeg", RitaglioHandler.tipoUscita("image/heic"))
        assertEquals("image/jpeg", RitaglioHandler.tipoUscita("image/jpeg"))
    }

    @Test fun `le date dei video`() {
        assertEquals("2024-05-06T07:08:09Z", VideoHandler.data("20240506T070809.000Z")?.replace(".000", ""))
        assertNull(VideoHandler.data("19040101T000000.000Z"))
        assertNull(VideoHandler.data("boh"))
    }
}
