import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/sync.dart';
import 'package:flutter_test/flutter_test.dart';

const root = '/storage/emulated/0/DCIM';
const album = '$root/Gita';

OrtixStatus ortix(String code, {String? path = root, bool available = true}) => OrtixStatus.fromMap({
  'available': available,
  'code': code,
  'explanation': 'frase di Ortix',
  'path': path,
  'version': '0.8.1',
  'conflicts': 2,
  'devices': [
    {'name': 'Portatile', 'connected': true, 'updated': false},
  ],
});

void main() {
  test('la cartella seguita da Ortix: parole comuni, e Sincronizzata solo con aggiornata', () {
    final words = {
      for (final code in ['collegata', 'attesa', 'in_corso', 'aggiornata']) code: AlbumShare.of(root, ortix: ortix(code)).label(true),
    };
    expect(words, {
      'collegata': 'Condivisa · in attesa',
      'attesa': 'Condivisa · in attesa',
      'in_corso': 'Sincronizzazione in corso',
      'aggiornata': '✓ Sincronizzata',
    });
    for (final code in ['spento', 'errore', 'ignorata', 'sconosciuto']) {
      final share = AlbumShare.of(root, ortix: ortix(code));
      expect(share.state, AlbumState.problem, reason: code);
      expect(share.label(true), 'frase di Ortix', reason: code);
    }
  });

  test('un album dentro la cartella seguita eredita stato, dispositivi e conflitti', () {
    final share = AlbumShare.of('$album/', ortix: ortix('aggiornata'));
    expect(share.link, AlbumLink.inside);
    expect(share.root, root);
    expect(share.devices.single.name, 'Portatile');
    expect(share.conflicts, 2);
  });

  test('gli altri album: solo il segnale, senza inventare con chi', () {
    const other = '/storage/emulated/0/Pictures/Gita';
    final marked = AlbumShare.of(other, ortix: ortix('aggiornata'), marker: other);
    expect(marked.link, AlbumLink.marked);
    expect(marked.label(true), 'Condivisa');
    expect(marked.devices, isEmpty);
    expect(AlbumShare.of(other, ortix: ortix('aggiornata')).label(true), 'Non condivisa');
    // un nome che comincia uguale non è «dentro»
    expect(AlbumShare.of('${root}2', ortix: ortix('aggiornata')).link, AlbumLink.none);
  });

  test('cartella seguita ma non condivisa', () {
    expect(AlbumShare.of(root, ortix: ortix('non_collegata'), marker: root).state, AlbumState.notShared);
    expect(AlbumShare.of(album, ortix: ortix('non_collegata'), marker: album).link, AlbumLink.marked);
  });

  test('senza Ortix vale il segnale', () {
    final unknown = ortix('non_disponibile', path: null, available: false);
    expect(AlbumShare.of(album, ortix: unknown).link, AlbumLink.none);
    expect(AlbumShare.of(album, ortix: unknown, marker: root).link, AlbumLink.marked);
    expect(AlbumShare.of(album).link, AlbumLink.none);
  });

  test('parole per dispositivo', () {
    String word(bool connected, bool updated) => AlbumShare.deviceLabel(OrtixDevice.fromMap({'name': 'x', 'connected': connected, 'updated': updated}), true);
    expect(word(true, true), 'allineato adesso');
    expect(word(true, false), 'collegato, non ancora allineato');
    expect(word(false, false), 'non collegato');
  });

  test('da quale versione Ortix accetta la cartella', () {
    expect(AlbumShare.canReceiveFolder('0.7.0'), false);
    expect(AlbumShare.canReceiveFolder('0.8.0'), true);
    expect(AlbumShare.canReceiveFolder('0.8.1-debug'), true);
    expect(AlbumShare.canReceiveFolder('1.0'), true);
    expect(AlbumShare.canReceiveFolder(''), false);
  });
}
