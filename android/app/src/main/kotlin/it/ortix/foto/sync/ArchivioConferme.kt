package it.ortix.foto.sync

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

/** Ricorda quando Syncthing ha confermato l'ultima volta una versione su un dispositivo. */
class ArchivioConferme(context: Context) :
    SQLiteOpenHelper(context, "ortix_conferme.db", null, 2) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE conferme (cartella TEXT NOT NULL, file TEXT NOT NULL, " +
                "dispositivo TEXT NOT NULL, versione TEXT NOT NULL, quando INTEGER NOT NULL, " +
                "PRIMARY KEY (cartella, file, dispositivo)) WITHOUT ROWID"
        )
    }

    override fun onConfigure(db: SQLiteDatabase) {
        db.enableWriteAheadLogging()
    }

    override fun onOpen(db: SQLiteDatabase) {
        // Perdere le ultime conferme per uno spegnimento improvviso è innocuo: si richiedono.
        db.execSQL("PRAGMA synchronous=NORMAL")
    }

    /**
     * La 0.1.1 salvava le conferme senza sapere se la versione di Syncthing poteva sbagliarsi, e la
     * 0.2.0 le ha tenute insieme alle sue. Non si possono distinguere: si buttano tutte, e quelle
     * vere tornano al primo controllo.
     */
    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        db.execSQL("DROP TABLE IF EXISTS conferme")
        onCreate(db)
    }

    fun load(folder: String, file: String): Map<String, Confirmation> =
        readableDatabase.rawQuery(
            "SELECT dispositivo, versione, quando FROM conferme WHERE cartella = ? AND file = ?",
            arrayOf(folder, file)
        ).use {
            buildMap {
                while (it.moveToNext()) {
                    put(it.getString(0), Confirmation(it.getString(1).split(","), it.getLong(2)))
                }
            }
        }

    fun save(
        folder: String,
        file: String,
        devices: List<String>,
        version: List<String>,
        at: Long
    ) {
        if (devices.isEmpty()) return
        val db = writableDatabase
        db.beginTransactionNonExclusive()
        try {
            for (device in devices) {
                db.insertWithOnConflict(
                    "conferme", null, ContentValues().apply {
                        put("cartella", folder)
                        put("file", file)
                        put("dispositivo", device)
                        put("versione", version.joinToString(","))
                        put("quando", at)
                    }, SQLiteDatabase.CONFLICT_REPLACE
                )
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    fun forget(folder: String, file: String, device: String) {
        writableDatabase.delete(
            "conferme", "cartella = ? AND file = ? AND dispositivo = ?",
            arrayOf(folder, file, device)
        )
    }

    fun clear() {
        writableDatabase.delete("conferme", null, null)
    }
}
