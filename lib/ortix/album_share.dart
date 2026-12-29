import 'package:aves/ortix/sync.dart';

/// Che cosa si sa della condivisione di un album. Ortix parla di una cartella sola, quella che ha
/// dato all'app; delle altre si vede solo il segnale di Syncthing: di più non si dice.
enum AlbumLink {
  /// L'album è la cartella che Ortix segue per l'app, ed è condivisa.
  followed,

  /// L'album viaggia dentro la cartella che Ortix segue.
  inside,

  /// C'è il segnale di Syncthing, ma con chi lo sa solo Ortix.
  marked,

  /// Nessuna cartella sincronizzata lo contiene.
  none,
}

enum AlbumState { notShared, waiting, syncing, synced, shared, problem }

class AlbumShare {
  final AlbumLink link;
  final AlbumState state;

  /// La cartella che viaggia: l'album stesso o una che lo contiene.
  final String? root;

  /// Vuoto quando non si sa con chi.
  final List<OrtixDevice> devices;
  final int conflicts;

  /// Frase di Ortix per gli stati senza una parola comune.
  final String? explanation;

  const new(this.link, this.state, {this.root, this.devices = const [], this.conflicts = 0, this.explanation});

  bool get isShared => link != AlbumLink.none;

  factory of(String album, {OrtixStatus? ortix, String? marker}) {
    final path = _trim(album);
    final followed = ortix != null && ortix.available ? ortix.path : null;
    if (followed != null) {
      final root = _trim(followed);
      final here = path == root;
      final within = path.startsWith('$root/');
      final shared = !const {'', 'non_disponibile', 'non_assegnata', 'non_collegata'}.contains(ortix!.code);
      if ((here || within) && shared) {
        final state = switch (ortix.code) {
          'collegata' || 'attesa' => AlbumState.waiting,
          'in_corso' => AlbumState.syncing,
          // «Sincronizzata» solo con questo codice
          'aggiornata' => AlbumState.synced,
          _ => AlbumState.problem,
        };
        return AlbumShare(
          here ? AlbumLink.followed : AlbumLink.inside,
          state,
          root: root,
          devices: ortix.devices,
          conflicts: ortix.conflicts,
          explanation: state == AlbumState.problem ? ortix.explanation : null,
        );
      }
      // Ortix sa che la sua cartella non è condivisa: un segnale rimasto lì non conta.
      if (here && ortix.code == 'non_collegata') return const AlbumShare(AlbumLink.none, AlbumState.notShared);
    }
    if (marker != null) return AlbumShare(AlbumLink.marked, AlbumState.shared, root: _trim(marker));
    return const AlbumShare(AlbumLink.none, AlbumState.notShared);
  }

  static String _trim(String path) => path.replaceFirst(RegExp(r'/+$'), '');

  /// Le stesse parole di tutte le app Ortix.
  String label(bool italian) => switch (state) {
    AlbumState.notShared => italian ? 'Non condivisa' : 'Not shared',
    AlbumState.waiting => italian ? 'Condivisa · in attesa' : 'Shared · waiting',
    AlbumState.syncing => italian ? 'Sincronizzazione in corso' : 'Syncing',
    AlbumState.synced => italian ? '✓ Sincronizzata' : '✓ Synced',
    AlbumState.shared => italian ? 'Condivisa' : 'Shared',
    AlbumState.problem => explanation ?? (italian ? 'Da controllare in Ortix' : 'Check in Ortix'),
  };

  static String deviceLabel(OrtixDevice device, bool italian) => device.updated
      ? (italian ? 'allineato adesso' : 'up to date now')
      : device.connected
      ? (italian ? 'collegato, non ancora allineato' : 'connected, not up to date yet')
      : (italian ? 'non collegato' : 'not connected');

  /// La prima versione di Ortix che accetta la cartella proposta da un'app.
  static bool canReceiveFolder(String version) {
    final parts = version.split('.').map((v) => int.tryParse(v.split(RegExp(r'[^0-9]')).first) ?? 0).toList();
    final major = parts.isNotEmpty ? parts[0] : 0;
    return major > 0 || (parts.length > 1 && parts[1] >= 8);
  }
}
