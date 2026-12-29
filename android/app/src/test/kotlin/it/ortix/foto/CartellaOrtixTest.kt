package it.ortix.foto

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CartellaOrtixTest {
    private val cartella = "/storage/emulated/0/DCIM"
    private val foto = listOf("$cartella/Camera/a.jpg")

    @Test
    fun avvisaSoloSeCondivisaEseIFileEscono() {
        assertEquals("DCIM", CartellaOrtix.tocca("collegata", cartella, foto, null))
        assertEquals("DCIM", CartellaOrtix.tocca("spento", cartella, foto, "/storage/emulated/0/Pictures"))
        assertNull(CartellaOrtix.tocca("collegata", cartella, foto, "$cartella/Altro"))
        assertNull(CartellaOrtix.tocca("non_collegata", cartella, foto, null))
        assertNull(CartellaOrtix.tocca("non_disponibile", null, foto, null))
        assertNull(CartellaOrtix.tocca("aggiornata", cartella, listOf("/storage/emulated/0/DCIMx/a.jpg"), null))
    }

    @Test
    fun laCartellaInteraContaAncheSeContenutaNellaSelezione() {
        assertEquals("DCIM", CartellaOrtix.tocca("aggiornata", cartella, listOf("/storage/emulated/0"), null))
    }
}
