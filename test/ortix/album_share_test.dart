import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/sync.dart';
import 'package:flutter_test/flutter_test.dart';

const root = '/storage/emulated/0/DCIM';
const album = '$root/Gita';

OrtixFolder folder(String code, {String path = album, bool shared = true}) => OrtixFolder.fromMap({
  'path': path,
  'code': code,
  'explanation': 'frase di Ortix',
  'shared': shared,
  'devices': [
    {'name': 'Portatile', 'connected': true, 'updated': false},
  ],
  'conflictList': [
    {'copy': 'a.sync-conflict.jpg', 'original': 'a.jpg'},
  ],
});

OrtixStatus ortix({bool installed = true, int contract = 2}) => OrtixStatus.fromMap({'installed': installed, 'contract': contract});

void main() {
  test('titoli del contratto, e Sincronizzata solo con aggiornata', () {
    expect(
      {
        for (final code in ['non_assegnata', 'non_collegata', 'collegata', 'in_corso', 'aggiornata', 'spento', 'attesa', 'errore', 'ignorata', 'sconosciuto']) code: AlbumShare.title(code, true),
      },
      {
        'non_assegnata': 'Nessuna cartella',
        'non_collegata': 'Non collegata',
        'collegata': 'Condivisa · in attesa',
        'in_corso': 'Sincronizzazione in corso',
        'aggiornata': '✓ Sincronizzata',
        'spento': 'Sincronizzazione spenta',
        'attesa': 'Sincronizzazione in attesa',
        'errore': 'Problema con la sincronizzazione',
        'ignorata': 'Esclusa dalla sincronizzazione',
        'sconosciuto': 'Stato non disponibile',
      },
    );
  });

  test('cartella condivisa: stato, frase, dispositivi e conflitti di Ortix', () {
    final share = AlbumShare.of(folder: folder('aggiornata'));
    expect(share.state, AlbumState.synced);
    expect(share.explanation, 'frase di Ortix');
    expect(share.devices.single.name, 'Portatile');
    expect(share.conflicts.single.original, 'a.jpg');
  });

  test('non condivisa, e cartelle di cui Ortix non dice niente', () {
    expect(AlbumShare.of(folder: folder('aggiornata', shared: false)).label(true), 'Non condivisa');
    expect(AlbumShare.of().label(true), 'Non condivisa');
    expect(AlbumShare.of(marker: root).label(true), 'Stato non disponibile');
    expect(AlbumShare.of(folder: folder('aggiornata', shared: false), marker: root).state, AlbumState.unknown);
  });

  test('nell\'elenco vale la cartella stessa, o quella condivisa che la contiene', () {
    final parent = folder('in_corso', path: root);
    expect(AlbumShare.find([parent], '$album/'), parent);
    final own = folder('aggiornata');
    expect(AlbumShare.find([parent, own], album), own);
    expect(AlbumShare.find([folder('non_collegata', path: root, shared: false)], album), null);
    // un nome che comincia uguale non è «dentro»
    expect(AlbumShare.find([parent], '${root}2'), null);
  });

  test('senza Ortix, muto o vecchio: i testi del contratto', () {
    expect(OrtixLack.of(ortix(installed: false, contract: 0), folders: true), OrtixLack.missing);
    expect(OrtixLack.of(ortix(contract: 0), folders: false), OrtixLack.silent);
    expect(OrtixLack.of(ortix(contract: 1), folders: true), OrtixLack.old);
    expect(OrtixLack.of(ortix(contract: 1), folders: false), null);
    expect(OrtixLack.of(ortix(), folders: true), null);
    expect(OrtixLack.missing.text(true), 'Per tenere questi dati uguali sui tuoi dispositivi serve l\'app Ortix.');
    expect(OrtixLack.silent.text(true), 'Ortix non risponde. Aprilo una volta e torna qui; se non basta, aggiornalo.');
    expect(OrtixLack.old.text(true), 'Aggiorna Ortix per vedere lo stato di più cartelle.');
    expect(OrtixLack.openFailed(true), 'Non sono riuscito ad aprire Ortix. Aprilo e riprova.');
  });

  test('parole per dispositivo e conteggio dei conflitti', () {
    String word(bool connected, bool updated) => AlbumShare.deviceLabel(OrtixDevice.fromMap({'name': 'x', 'connected': connected, 'updated': updated}), true);
    expect(word(true, true), 'allineato adesso');
    expect(word(true, false), 'collegato, non ancora allineato');
    expect(word(false, false), 'non collegato');
    expect(AlbumShare.conflictCount(1, true), '1 conflitto');
    expect(AlbumShare.conflictCount(3, true), '3 conflitti');
  });
}
