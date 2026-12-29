package it.ortix.foto.sync

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assume.assumeTrue
import org.junit.Test

/**
 * Cliente contro un'istanza Syncthing vera e isolata. Si attiva solo con ORTIX_API, che
 * prove/prova_cliente.py imposta dopo aver acceso il gruppo di prova.
 */
class SyncthingVeroTest {
    private val url = System.getenv("ORTIX_API").orEmpty()
    private val key = System.getenv("ORTIX_KEY").orEmpty()

    private fun pin(): String {
        val client = ClienteSyncthing(url, "", null)
        client.health()
        return client.seenCertificate!!
    }

    private fun problem(block: () -> Unit): Problema? =
        try { block(); null } catch (e: SyncthingException) { e.problema }

    @Test fun `lettura vera su HTTPS con impronta`() {
        assumeTrue(url.isNotEmpty())
        val client = ClienteSyncthing(url, key, pin())
        val snapshot = client.snapshot(1)
        val folder = snapshot.folders.single { it.id == "prova" }
        assertEquals(2, snapshot.others(folder).size)
        val file = client.file("prova", "con spazi & più.txt")
        assertNotNull(file)
        assertEquals(snapshot.connected.size, file!!.available.size)
        assertNull(client.file("prova", "inesistente.txt"))
        client.waitForEvents(0, 1)
    }

    @Test fun `errori riconosciuti`() {
        assumeTrue(url.isNotEmpty())
        val pin = pin()
        assertEquals(Problema.CHIAVE_ERRATA, problem { ClienteSyncthing(url, "sbagliata", pin).snapshot(1) })
        assertEquals(Problema.CERTIFICATO_CAMBIATO,
            problem { ClienteSyncthing(url, key, "AA:BB").snapshot(1) })
        assertEquals(Problema.NON_RAGGIUNGIBILE,
            problem { ClienteSyncthing("https://127.0.0.1:28499", key, pin).snapshot(1) })
    }
}
