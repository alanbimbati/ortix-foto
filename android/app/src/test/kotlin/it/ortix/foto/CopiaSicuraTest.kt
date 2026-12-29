package it.ortix.foto

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream

class CopiaSicuraTest {
    private val foto = ByteArray(200_000) { (it * 31).toByte() }

    @Test
    fun `una copia intera passa il controllo`() {
        val file = File.createTempFile("copia", ".jpg").apply { deleteOnExit() }
        val impronta = file.outputStream().use { CopiaSicura.copia(foto.inputStream(), it) }
        assertEquals(foto.size.toLong(), impronta.byte)
        CopiaSicura.verifica(file.inputStream(), impronta)
        assertArrayEquals(foto, file.readBytes())
    }

    @Test
    fun `una copia corta, diversa o illeggibile non passa`() {
        val impronta = CopiaSicura.copia(foto.inputStream(), ByteArrayOutputStream())
        val diversa = foto.copyOf().also { it[150_000] = 0; it[150_001] = 1 }
        for (copia in listOf(foto.copyOf(foto.size - 1), ByteArray(0), diversa)) {
            assertThrows(IOException::class.java) { CopiaSicura.verifica(copia.inputStream(), impronta) }
        }
        assertThrows(IOException::class.java) { CopiaSicura.verifica(null, impronta) }
        assertThrows(IOException::class.java) { CopiaSicura.verifica(foto.inputStream(), null) }
    }

    @Test
    fun `un originale illeggibile non diventa un file vuoto`() {
        assertThrows(IOException::class.java) { CopiaSicura.copia(null, ByteArrayOutputStream()) }
    }

    @Test
    fun `una lettura interrotta è un errore`() {
        val aMeta = object : InputStream() {
            var letti = 0
            override fun read(): Int = if (letti++ < 1000) 7 else throw IOException("scheda tolta")
        }
        assertThrows(IOException::class.java) { CopiaSicura.copia(aMeta, ByteArrayOutputStream()) }
    }
}
