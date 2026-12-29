package it.ortix.foto.sync

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class FormatiTest {
    @Test fun `nomi in conflitto`() {
        val info = Conflitti.parse("completo.sync-conflict-20261224-185256-KRJHWM3.txt")!!
        assertEquals("completo.txt", info.originalName)
        assertEquals("KRJHWM3", info.device)
        assertEquals("LEGGIMI", Conflitti.parse("LEGGIMI.sync-conflict-20261224-185256-KRJHWM3")!!.originalName)
        assertNull(Conflitti.parse("note-sync-conflict.txt"))
    }

    @Test fun `modelli di esclusione`() {
        // Forma vera restituita da db/ignores per "segreto.txt".
        val simple = Ignorati(listOf("segreto.txt", "**/segreto.txt", "segreto.txt/**", "**/segreto.txt/**"))
        assertTrue(simple.matches("segreto.txt"))
        assertTrue(simple.matches("a/b/segreto.txt"))
        assertFalse(simple.matches("non-segreto.txt"))
        val order = Ignorati(listOf("!tieni.log", "(?i)*.log", "/radice", "foto[0-9].{jpg,png}"))
        assertFalse(order.matches("tieni.log"))
        assertTrue(order.matches("ALTRO.LOG"))
        assertTrue(order.matches("radice"))
        assertFalse(order.matches("a/radice"))
        assertTrue(order.matches("foto7.png"))
        assertFalse(order.matches("a/foto7.png"))
    }

    @Test fun `solo indirizzi di questo telefono`() {
        assertTrue(ClienteSyncthing.isLocal("https://127.0.0.1:8384"))
        for (url in listOf("https://192.168.1.5:8384", "https://127.0.0.1.evil.com", "ftp://127.0.0.1",
            "https://127.0.0.1@evil.com", "boh")) {
            assertFalse(url, ClienteSyncthing.isLocal(url))
            try {
                ClienteSyncthing(url, "k", null)
                fail(url)
            } catch (e: SyncthingException) {
                assertEquals(Problema.INDIRIZZO_NON_LOCALE, e.problema)
            }
        }
        assertEquals("https://127.0.0.1:8384", ClienteSyncthing.candidates("127.0.0.1:8384/").first())
    }

    @Test fun `un pezzo temporaneo non conta come copia`() {
        val entry = """{"size":8,"modified":"2026-12-24T18:52:40.66+01:00","type":"FILE_INFO_TYPE_FILE","version":["A:1"]}"""
        val file = ClienteSyncthing.parseFile(JSONObject(
            """{"local":$entry,"global":$entry,"availability":[{"id":"X","fromTemporary":true},{"id":"Y","fromTemporary":false}]}"""
        ))
        assertEquals(setOf("Y"), file.available)
        val nobody = ClienteSyncthing.parseFile(JSONObject("""{"local":$entry,"global":$entry,"availability":null}"""))
        assertEquals(emptySet<String>(), nobody.available)
    }
}
