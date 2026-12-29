package it.ortix.foto

import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest

/**
 * Quando Android non sa spostare un file da sé (altra memoria, cartella fuori da quelle standard) lo si copia
 * e poi si elimina l'originale. Qui si controlla che la copia sia intera: finché non lo è, l'originale resta.
 */
object CopiaSicura {
    class Impronta(val byte: Long, val sha256: ByteArray)

    /** Copia, chiude [input] e dice che cosa ha letto. Un originale illeggibile è un errore, non un file vuoto. */
    fun copia(input: InputStream?, output: OutputStream): Impronta {
        input ?: throw IOException("originale non leggibile")
        val impronta = input.use { leggi(it, output) }
        output.flush()
        try {
            // sul disco davvero, prima che qualcuno elimini l'originale
            (output as? FileOutputStream)?.fd?.sync()
        } catch (_: IOException) {
            // alcune memorie non lo permettono; la copia viene comunque riletta
        }
        return impronta
    }

    /** Rilegge la copia, chiude [input] e lancia un errore se è diversa da [attesa]. */
    fun verifica(input: InputStream?, attesa: Impronta?) {
        input ?: throw IOException("copia non leggibile")
        val trovata = input.use { leggi(it, null) }
        if (attesa == null || trovata.byte != attesa.byte || !trovata.sha256.contentEquals(attesa.sha256)) {
            throw IOException("copia diversa dall'originale: ${trovata.byte} byte invece di ${attesa?.byte}")
        }
    }

    private fun leggi(input: InputStream, output: OutputStream?): Impronta {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(1 shl 16)
        var byte = 0L
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            digest.update(buffer, 0, n)
            output?.write(buffer, 0, n)
            byte += n
        }
        return Impronta(byte, digest.digest())
    }
}
