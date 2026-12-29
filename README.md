# Ortix Foto

Galleria per Android, leggera, che mostra solo le foto e i video di **DCIM** e **Pictures** e dice se sono già arrivati su un altro dispositivo con **Syncthing**.

È un **fork modificato e non ufficiale** di [Aves](https://github.com/deckerst/aves), di Thibault Deckers. L'autore di Aves non è legato a Ortix Foto e non la sostiene.

## Che cosa fa

- Al primo avvio mostra DCIM e Pictures con le loro sottocartelle, sulla memoria interna e sulla scheda SD. Il resto non viene letto. Altre cartelle si aggiungono da *Impostazioni → Cartelle e Syncthing*.
- Foto e video, album, date, ricerca, preferiti, cestino, condivisione, rotazione, ritaglio, metadati.
- Prima di eliminare o modificare un originale chiede sempre conferma. Prima di spostare la chiede la prima volta; dalle impostazioni si può volere ogni volta. Il ritaglio salva una copia. Il cestino non si svuota da solo.
- Riconosce le cartelle di Syncthing. Con la chiave API, facoltativa, dice su quali dispositivi è arrivata ogni foto. È verde solo una copia che Syncthing conferma in quel momento; prima della versione 2.2 di Syncthing anche la conferma è «da controllare».
- Tema chiaro e scuro, italiano e inglese.
- Nessun servizio Google, nessuna pubblicità, nessun tracciamento. La rete serve solo a parlare con Syncthing sullo stesso telefono.

## Compilare

Serve Flutter 3.50.3 con JDK 21. La firma arriva dalle variabili `ORTIX_STORE_FILE`, `ORTIX_STORE_PASSWORD`, `ORTIX_KEY_ALIAS` e `ORTIX_KEY_PASSWORD`, oppure da `android/key.properties`.

```sh
flutter gen-l10n
flutter test
flutter build apk --release --split-per-abi --target-platform android-arm64
```

Le prove su emulatore sono nella cartella `prove`.

## Licenza

[BSD a 3 clausole](LICENSE). Copyright (c) 2020 Thibault Deckers per Aves; le modifiche di Ortix Foto hanno la stessa licenza.

---

**English.** Ortix Foto is a light Android gallery that only shows photos and videos from DCIM and Pictures, and tells whether they have reached another device through Syncthing. It is a **modified, unofficial fork** of [Aves](https://github.com/deckerst/aves) by Thibault Deckers, who is not affiliated with Ortix Foto and does not endorse it. BSD 3-Clause licence.
