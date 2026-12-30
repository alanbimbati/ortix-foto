import 'package:aves/ortix/sync.dart';

/// Lo stato di una cartella con le parole comuni a tutte le app Ortix (contratto 2, punto 5).
enum AlbumState { notShared, waiting, syncing, synced, off, pending, problem, excluded, unknown }

class AlbumShare {
  final AlbumState state;

  /// La frase di Ortix, da mostrare così com'è.
  final String? explanation;
  final List<OrtixDevice> devices;
  final List<OrtixConflict> conflicts;

  const new(this.state, {this.explanation, this.devices = const [], this.conflicts = const []});

  /// C'è qualcosa che viaggia, o potrebbe: serve per il bollino.
  bool get isShared => state != AlbumState.notShared;

  /// [folder] è quello che Ortix dice dell'album, se lo fa vedere. [marker] è la cartella con
  /// `.stfolder` che lo contiene: senza Ortix, o per le cartelle di altri, è tutto quello che si sa.
  factory of({OrtixFolder? folder, String? marker}) {
    if (folder != null && folder.shared) {
      return AlbumShare(
        stateOf(folder.code),
        explanation: folder.explanation,
        devices: folder.devices,
        conflicts: folder.conflicts,
      );
    }
    // Un segnale senza risposta di Ortix: non si può dire né «condivisa» né «non condivisa».
    if (marker != null) return const AlbumShare(AlbumState.unknown);
    return const AlbumShare(AlbumState.notShared);
  }

  /// La cartella di [path] nell'elenco di Ortix: la stessa, o quella condivisa che la contiene.
  static OrtixFolder? find(List<OrtixFolder> folders, String path) {
    final target = _trim(path);
    OrtixFolder? best;
    for (final folder in folders) {
      final root = _trim(folder.path);
      if (root == target) return folder;
      if (folder.shared && target.startsWith('$root/') && root.length > _trim(best?.path ?? '').length) best = folder;
    }
    return best;
  }

  static String _trim(String path) => path.replaceFirst(RegExp(r'/+$'), '');

  static AlbumState stateOf(String code) => switch (code) {
    'collegata' => AlbumState.waiting,
    'in_corso' => AlbumState.syncing,
    // «Sincronizzata» solo con questo codice
    'aggiornata' => AlbumState.synced,
    'spento' => AlbumState.off,
    'attesa' => AlbumState.pending,
    'errore' => AlbumState.problem,
    'ignorata' => AlbumState.excluded,
    'non_collegata' => AlbumState.notShared,
    _ => AlbumState.unknown,
  };

  /// Il titolo breve di un codice di Ortix.
  static String title(String code, bool italian) => switch (code) {
    'non_assegnata' => italian ? 'Nessuna cartella' : 'No folder',
    'non_collegata' => italian ? 'Non collegata' : 'Not linked',
    _ => AlbumShare(stateOf(code)).label(italian),
  };

  String label(bool italian) => switch (state) {
    AlbumState.notShared => italian ? 'Non condivisa' : 'Not shared',
    AlbumState.waiting => italian ? 'Condivisa · in attesa' : 'Shared · waiting',
    AlbumState.syncing => italian ? 'Sincronizzazione in corso' : 'Syncing',
    AlbumState.synced => italian ? '✓ Sincronizzata' : '✓ Synced',
    AlbumState.off => italian ? 'Sincronizzazione spenta' : 'Syncing is off',
    AlbumState.pending => italian ? 'Sincronizzazione in attesa' : 'Syncing is waiting',
    AlbumState.problem => italian ? 'Problema con la sincronizzazione' : 'Syncing problem',
    AlbumState.excluded => italian ? 'Esclusa dalla sincronizzazione' : 'Excluded from syncing',
    AlbumState.unknown => italian ? 'Stato non disponibile' : 'Status not available',
  };

  static String deviceLabel(OrtixDevice device, bool italian) => device.updated
      ? (italian ? 'allineato adesso' : 'up to date now')
      : device.connected
      ? (italian ? 'collegato, non ancora allineato' : 'connected, not up to date yet')
      : (italian ? 'non collegato' : 'not connected');

  static String conflictCount(int n, bool italian) => italian ? (n == 1 ? '1 conflitto' : '$n conflitti') : (n == 1 ? '1 conflict' : '$n conflicts');
}

/// Perché Ortix non può rispondere (contratto 2, punto 4).
enum OrtixLack {
  missing,
  silent,
  old;

  /// Con [folders] servono più cartelle, cioè il contratto 2.
  static OrtixLack? of(OrtixStatus status, {required bool folders}) {
    if (!status.installed) return OrtixLack.missing;
    if (status.contract == 0) return OrtixLack.silent;
    if (folders && status.contract == 1) return OrtixLack.old;
    return null;
  }

  String text(bool italian) => switch (this) {
    OrtixLack.missing => italian ? 'Per tenere questi dati uguali sui tuoi dispositivi serve l\'app Ortix.' : 'Keeping this data identical on your devices needs the Ortix app.',
    OrtixLack.silent => italian ? 'Ortix non risponde. Aprilo una volta e torna qui; se non basta, aggiornalo.' : 'Ortix is not answering. Open it once and come back here; if that is not enough, update it.',
    OrtixLack.old => italian ? 'Aggiorna Ortix per vedere lo stato di più cartelle.' : 'Update Ortix to see the status of several folders.',
  };

  static String openFailed(bool italian) => italian ? 'Non sono riuscito ad aprire Ortix. Aprilo e riprova.' : 'I could not open Ortix. Open it and try again.';
}
