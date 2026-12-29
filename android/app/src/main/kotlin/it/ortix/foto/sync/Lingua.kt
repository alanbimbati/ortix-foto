package it.ortix.foto.sync

/** Lingua dei testi di questo pacchetto: la imposta l'interfaccia, che sa quale lingua mostra. */
object Lingua {
    @Volatile var italiano = true
}

fun t(it: String, en: String): String = if (Lingua.italiano) it else en
