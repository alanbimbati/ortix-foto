package it.ortix.foto.sync

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class RiconoscimentoTest {
    @get:Rule val temp = TemporaryFolder()

    private fun marker(path: String, id: String? = null): File {
        val marker = File(temp.root, "$path/.stfolder").apply { mkdirs() }
        if (id != null) {
            File(marker, "syncthing-folder-3b2f01.txt")
                .writeText("# This directory is a Syncthing folder marker.\n# Do not delete.\n\nfolderID: $id\ncreated: 2026-10-01T10:00:00+02:00\n")
        } else {
            File(marker, "DO_NOT_DELETE.txt").writeText("x")
        }
        return marker.parentFile!!
    }

    @Test fun `segnale nella cartella, con e senza identificativo`() {
        assertEquals("abc-12", Segnali.read(marker("a", "abc-12"))?.id)
        val fork = Segnali.read(marker("b"))
        assertEquals("b", fork?.root?.name)
        assertNull(fork?.id)
    }

    @Test fun `segnale in una cartella superiore`() {
        val root = marker("Foto")
        val deep = File(root, "2026/mare").apply { mkdirs() }
        assertEquals(root, Segnali.find(File(deep, "a.jpg"))?.root)
    }

    @Test fun `senza segnale`() {
        assertNull(Segnali.find(temp.newFolder("Niente")))
        // Il nome simile non basta.
        assertNull(Segnali.find(File(temp.root, "Niente/.stfolder2").apply { mkdirs() }))
    }

    @Test fun `il giro trova le cartelle e salta quelle nascoste e Android`() {
        marker("DCIM"); marker("Documenti/Lavoro"); marker(".nascosta"); marker("Android/data/x")
        marker("DCIM/dentro")
        assertEquals(
            setOf("DCIM", "Lavoro"), Segnali.scan(listOf(temp.root)).map { it.root.name }.toSet()
        )
    }

    @Test fun `file in arrivo, non quelli di quest'app né quelli vecchi`() {
        val root = marker("c")
        val now = System.currentTimeMillis()
        File(root, ".syncthing.ortixfile-1.tmp").writeText("x")
        val old = File(root, ".syncthing.vecchio.txt.tmp").apply { writeText("x") }
        assertTrue(old.setLastModified(now - 3_600_000))
        assertFalse(Segnali.isReceiving(root, now))
        File(root, ".syncthing.film.mp4.tmp").writeText("x")
        assertTrue(Segnali.isReceiving(root, System.currentTimeMillis() + 1_000))
    }

    private val key = "chiaveFinta0123456789abcdefghij"
    private val config =
        "<configuration version=\"37\"><folder id=\"x\"/><gui enabled=\"true\"><apikey>$key</apikey></gui></configuration>"

    private fun zip(vararg entries: Pair<String, String>): ByteArray = ByteArrayOutputStream().also {
        ZipOutputStream(it).use { zip ->
            entries.forEach { (name, text) ->
                zip.putNextEntry(ZipEntry(name)); zip.write(text.toByteArray()); zip.closeEntry()
            }
        }
    }.toByteArray()

    private fun read(bytes: ByteArray) = ChiaveEsportata.read(bytes.inputStream())

    @Test fun `chiave dalla configurazione esportata`() {
        assertEquals(key, (read(zip("cert.pem" to "x", "config.xml" to config)) as ChiaveEsportata.Trovata).key)
        assertEquals(key, (read(config.toByteArray()) as ChiaveEsportata.Trovata).key)
        assertFalse(key in read(config.toByteArray()).toString())
        assertEquals(ChiaveEsportata.Assente, read(zip("altro.txt" to "x")))
        assertEquals(ChiaveEsportata.Assente, read(ByteArray(0)))
        assertEquals(ChiaveEsportata.Assente, read("<html/>".toByteArray()))
        assertEquals(ChiaveEsportata.Assente, read("<!DOCTYPE a>$config".toByteArray()))
    }

    @Test fun `archivio con password`() {
        // Il primo bit dei flag, nell'intestazione locale, dice che la voce è cifrata.
        val bytes = zip("config.xml" to config)
        bytes[6] = (bytes[6].toInt() or 1).toByte()
        assertEquals(ChiaveEsportata.Protetta, read(bytes))
    }

    @Test fun `solo ciò che somiglia a una chiave`() {
        assertTrue(ChiaveEsportata.looksLikeKey(key))
        for (text in listOf("", "ciao", "una frase copiata per caso", "https://example.org/pagina"))
            assertFalse(ChiaveEsportata.looksLikeKey(text))
    }

    private fun folder(state: SyncState, vararg devices: Pair<String, Boolean>) = FileSync(
        state, devices.map { (name, connected) ->
            DeviceStatus(StDevice(name, name, false), DeviceState.PROBABLE, connected, null)
        }, directory = true
    )

    private fun summary(
        configured: Boolean, problem: Problema?, vararg folders: FileSync, running: Boolean? = null
    ) = Riepilogo.of(configured, problem, folders.toList(), running, true)

    @Test fun `solo il segnale non dice mai aggiornata`() {
        for (running in listOf(true, false, null)) {
            val s = summary(false, null, folder(SyncState.LINKED), running = running)
            assertEquals(StatoComune.COLLEGATA, s.state)
            assertEquals("Collegata a Syncthing", s.title)
        }
        assertEquals(StatoComune.NON_COLLEGATA, summary(false, null).state)
    }

    @Test fun `un problema di collegamento non ha mai un titolo rassicurante`() {
        val updated = folder(SyncState.FOLDER_ALIGNED, "Pc" to true)
        for (problem in Problema.entries - Problema.NON_RAGGIUNGIBILE) {
            val s = summary(true, problem, updated)
            assertEquals("Collegamento a Syncthing da controllare", s.title)
            assertTrue(s.hasError)
        }
    }

    @Test fun `quadro con la chiave`() {
        val updated = folder(SyncState.FOLDER_ALIGNED, "Pc" to true, "Raspberry" to false)
        assertEquals("Aggiornata su Pc", summary(true, null, updated).title)
        val both = folder(SyncState.FOLDER_ALIGNED, "Pc" to true, "Raspberry" to true)
        val onlyPi = folder(SyncState.FOLDER_ALIGNED, "Raspberry" to true)
        assertEquals("Aggiornata su Pc", summary(true, null, both, updated).title)
        // Nessun dispositivo le ha tutte: si rimanda alle singole cartelle.
        assertEquals(StatoComune.COLLEGATA, summary(true, null, updated, onlyPi).state)
        assertEquals(
            StatoComune.IN_SINCRONIZZAZIONE,
            summary(true, null, updated, folder(SyncState.IN_PROGRESS)).state
        )
        assertEquals(
            StatoComune.COLLEGATA, summary(true, null, updated, folder(SyncState.LINKED)).state
        )
        assertEquals(StatoComune.SPENTO, summary(true, Problema.NON_RAGGIUNGIBILE, updated).state)
        val wrong = summary(true, Problema.CHIAVE_ERRATA, updated)
        assertTrue(wrong.hasError)
        assertFalse(wrong.state == StatoComune.AGGIORNATA)
        assertTrue(summary(true, null, folder(SyncState.ERROR)).hasError)
    }
}
