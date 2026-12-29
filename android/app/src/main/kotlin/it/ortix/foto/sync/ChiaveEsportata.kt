package it.ortix.foto.sync

import org.w3c.dom.Element
import org.xml.sax.SAXException
import java.io.BufferedInputStream
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.util.zip.ZipException
import java.util.zip.ZipInputStream
import javax.xml.parsers.DocumentBuilderFactory
import javax.xml.parsers.ParserConfigurationException

/**
 * Prende la sola chiave API dalla configurazione che l'utente ha esportato da Syncthing-Fork
 * (`config.zip`) o da un `config.xml`. Tutto resta in memoria: niente viene estratto su disco.
 */
object ChiaveEsportata {
    /** Percorso predefinito di Syncthing-Fork, relativo alla memoria interna. */
    const val DEFAULT_PATH = "backups/syncthing/config.zip"
    private const val CONFIG = "config.xml"
    private const val MAX_BYTES = 8 * 1024 * 1024

    sealed interface Esito
    class Trovata(val key: String) : Esito {
        override fun toString() = "Trovata"
    }
    /** L'archivio ha una password. */
    data object Protetta : Esito
    data object Assente : Esito

    fun read(input: InputStream): Esito = try {
        val stream = BufferedInputStream(input)
        stream.mark(4)
        val isZip = stream.read() == 'P'.code && stream.read() == 'K'.code
        stream.reset()
        val xml = if (isZip) config(ZipInputStream(stream)) else limited(stream)
        xml?.let { apiKey(it) }?.let { Trovata(it) } ?: Assente
    } catch (e: ZipException) {
        // ZipInputStream non legge le voci cifrate e lo dice con questa eccezione.
        Protetta
    } catch (e: SAXException) {
        Assente
    } catch (e: ParserConfigurationException) {
        Assente
    } catch (e: IOException) {
        Assente
    }

    /** Vero se il testo ha l'aspetto di una chiave, per non mandare a Syncthing altri appunti. */
    fun looksLikeKey(text: String): Boolean = KEY.matches(text)

    private val KEY = Regex("[A-Za-z0-9_-]{16,128}")

    private fun config(zip: ZipInputStream): ByteArray? {
        while (true) {
            val entry = zip.nextEntry ?: return null
            if (entry.name == CONFIG) return limited(zip)
        }
    }

    private fun limited(input: InputStream): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(8_192)
        while (true) {
            val count = input.read(buffer)
            if (count < 0) return output.toByteArray()
            output.write(buffer, 0, count)
            if (output.size() > MAX_BYTES) throw IOException("Troppo grande")
        }
    }

    private fun apiKey(xml: ByteArray): String? {
        // Una configurazione vera non ha DOCTYPE: rifiutarlo evita entità esterne.
        if ("<!DOCTYPE" in xml.toString(Charsets.UTF_8)) return null
        val root = DocumentBuilderFactory.newInstance().newDocumentBuilder()
            .parse(ByteArrayInputStream(xml)).documentElement
        if (root.tagName != "configuration") return null
        val gui = root.children("gui").firstOrNull() ?: return null
        return gui.children("apikey").firstOrNull()?.textContent?.trim()?.takeIf { looksLikeKey(it) }
    }

    private fun Element.children(name: String): List<Element> =
        (0 until childNodes.length).mapNotNull { childNodes.item(it) as? Element }
            .filter { it.tagName == name }
}
