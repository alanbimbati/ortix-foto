import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/ortix_card.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/sync_widgets.dart';
import 'package:aves/ortix/testi.dart';
import 'package:material_ui/material_ui.dart';

/// Lo stato di un album, riletto ogni volta che Ortix o Syncthing avvisano.
class const AlbumShareBuilder({
  super.key,
  required final String path,
  /// Chiede a Ortix dispositivi e conflitti di questa cartella; la griglia usa solo l'elenco.
  final bool detail = false,
  required final Widget Function(BuildContext context, AlbumShare? share, OrtixStatus? ortix) builder,
}) extends StatefulWidget {
  @override
  State<AlbumShareBuilder> createState() => _AlbumShareBuilderState();
}

class _AlbumShareBuilderState extends State<AlbumShareBuilder> {
  AlbumShare? _share;
  OrtixStatus? _ortix;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    syncService.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(covariant AlbumShareBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _share = null;
      _load();
    }
  }

  @override
  void dispose() {
    syncService.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final ortix = await syncService.ortix();
    final marker = await syncService.syncRoot(widget.path);
    OrtixFolder? folder;
    if (ortix != null && ortix.contract >= 2) {
      folder = widget.detail ? await syncService.ortixFolder(widget.path) : AlbumShare.find(ortix.folders, widget.path);
    }
    if (mounted && request == _request) {
      setState(() {
        _ortix = ortix;
        _share = AlbumShare.of(folder: folder, marker: marker);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _share, _ortix);
}

IconData _icon(AlbumState state) => switch (state) {
  AlbumState.notShared => Icons.link_off,
  AlbumState.waiting || AlbumState.pending => Icons.hourglass_empty,
  AlbumState.syncing => Icons.sync,
  AlbumState.synced => Icons.cloud_done,
  AlbumState.off => Icons.cloud_off_outlined,
  AlbumState.problem => Icons.error_outline,
  AlbumState.excluded => Icons.block,
  AlbumState.unknown => Icons.help_outline,
};

Color _color(AlbumState state, ColorScheme scheme) => switch (state) {
  AlbumState.synced => scheme.primary,
  AlbumState.problem => scheme.error,
  AlbumState.syncing => syncColor(SyncTint.blu, scheme.brightness),
  _ => scheme.onSurfaceVariant,
};

/// La seconda riga: con chi, oppure perché non si sa.
String _second(BuildContext context, AlbumShare share) {
  if (share.devices.isNotEmpty) {
    final names = share.devices.map((v) => v.name).join(', ');
    return t(context, 'con $names', 'with $names');
  }
  return switch (share.state) {
    AlbumState.notShared => t(context, 'Resta solo su questo telefono', 'Stays on this phone only'),
    AlbumState.unknown when share.explanation == null => t(context, 'È una cartella di Syncthing', 'It is a Syncthing folder'),
    _ => share.explanation ?? '',
  };
}

/// Sotto il titolo di un album: stato, con chi e «Condividi».
class const AlbumShareBar({super.key, required final String path}) extends StatelessWidget {
  static double preferredHeight(TextScaler textScaler) => textScaler.scale(40) + 16;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: preferredHeight(MediaQuery.textScalerOf(context)),
      child: AlbumShareBuilder(
        path: path,
        detail: true,
        builder: (context, share, ortix) {
          if (share == null) return const SizedBox();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _showDetails(context, path),
                    child: Row(
                      spacing: 8,
                      children: [
                        Icon(_icon(share.state), color: _color(share.state, scheme)),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: .center,
                            crossAxisAlignment: .start,
                            children: [
                              Text(share.label(parlaItaliano(context)), style: theme.textTheme.bodyMedium, maxLines: 1, overflow: .ellipsis),
                              Text(_second(context, share), style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: .ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => _shareAlbum(context, path, ortix),
                  child: Text(t(context, 'Condividi', 'Share')),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Il nome di una cartella, per le frasi e per il titolo dell'album in Ortix.
String _name(String path) => path.split('/').lastWhere((v) => v.isNotEmpty, orElse: () => path);

/// La condivisione la fa Ortix: qui si passa la cartella. Se non può riceverla, il riquadro dice perché.
Future<void> _shareAlbum(BuildContext context, String path, OrtixStatus? ortix) async {
  if (ortix == null || OrtixLack.of(ortix, folders: true) != null) {
    await _showDetails(context, path);
    return;
  }
  if (path == ortix.path) {
    await askOrtixOrTell(context, OrtixRequest.condividi);
  } else {
    await askOrtixOrTell(context, OrtixRequest.album, path: path, title: _name(path));
  }
}

Future<void> _showDetails(BuildContext context, String path) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: AlbumShareBuilder(
        path: path,
        detail: true,
        builder: (context, share, ortix) {
          if (share == null) return const SizedBox();
          final theme = Theme.of(context);
          final lack = ortix == null ? null : OrtixLack.of(ortix, folders: true);
          return Column(
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Text(_name(path), style: theme.textTheme.titleLarge),
              Text(path, style: theme.textTheme.bodySmall),
              Text(t(context, 'Sincronizzazione', 'Syncing'), style: theme.textTheme.titleMedium),
              Text(share.label(parlaItaliano(context))),
              if (share.explanation case final explanation? when explanation != share.label(parlaItaliano(context))) Text(explanation),
              if (lack != null)
                OrtixLackBox(lack: lack)
              else ...[
                if (share.state == AlbumState.unknown && share.explanation == null)
                  Text(
                    t(
                      context,
                      'Questa cartella è già di Syncthing, ma Ortix non ne dà ancora lo stato a Ortix Foto. Tocca «Condividi» e, in Ortix, «Fai vedere lo stato a Ortix Foto».',
                      'This folder already belongs to Syncthing, but Ortix does not give Ortix Foto its status yet. Tap “Share” and then, in Ortix, “Fai vedere lo stato a Ortix Foto”.',
                    ),
                  ),
                OrtixDetails(devices: share.devices, conflicts: share.conflicts, shared: share.isShared),
                const OpenOrtixButton(),
              ],
            ],
          );
        },
      ),
    ),
  ),
);
