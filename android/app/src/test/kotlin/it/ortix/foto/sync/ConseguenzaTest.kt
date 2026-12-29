package it.ortix.foto.sync

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ConseguenzaTest {
    private fun esito(collegate: List<String> = emptyList(), problema: Problema? = null) =
        Conseguenza(emptyList(), emptyList(), emptyList(), emptyList(), collegate, problema)

    @Test
    fun `la spiegazione vale solo se qualcosa può sparire altrove`() {
        assertFalse(sparisceAltrove(esito(), null))
        assertTrue(sparisceAltrove(esito(listOf("DCIM")), null))
        // Syncthing spento: con una configurazione già letta si sa che la foto è fuori, senza no
        val problema = Problema.entries.first()
        assertFalse(sparisceAltrove(esito(problema = problema), 5L))
        assertTrue(sparisceAltrove(esito(problema = problema), null))
    }
}
