import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/sync_widgets.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/widgets/dialogs/aves_confirmation_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Lo stato di un album, riletto ogni volta che Ortix o Syncthing avvisano.
class const AlbumShareBuilder({
  super.key,
  required final String path,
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
    if (mounted && request == _request) {
      setState(() {
        _ortix = ortix;
        _share = AlbumShare.of(widget.path, ortix: ortix, marker: marker);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _share, _ortix);
}

IconData _icon(AlbumState state) => switch (state) {
  AlbumState.notShared => Icons.link_off,
  AlbumState.waiting => Icons.hourglass_empty,
  AlbumState.syncing => Icons.sync,
  AlbumState.synced => Icons.cloud_done,
  AlbumState.shared => Icons.people_outline,
  AlbumState.problem => Icons.error_outline,
};

Color _color(AlbumState state, ColorScheme scheme) => switch (state) {
  AlbumState.synced || AlbumState.shared => scheme.primary,
  AlbumState.problem => scheme.error,
  AlbumState.syncing => syncColor(SyncTint.blu, scheme.brightness),
  _ => scheme.onSurfaceVariant,
};

/// Con chi, in una riga.
String _with(BuildContext context, AlbumShare share) {
  if (share.link == AlbumLink.none) return t(context, 'Resta solo su questo telefono', 'Stays on this phone only');
  if (share.link == AlbumLink.marked || share.devices.isEmpty) return t(context, 'Con chi lo sa Ortix', 'Ortix knows with whom');
  final names = share.devices.map((v) => v.name).join(', ');
  return t(context, 'con $names', 'with $names');
}

/// Sotto il titolo di un album: stato, con chi e «Condividi album».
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
                              Text(
                                _with(context, share),
                                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => _shareAlbum(context, path, share, ortix),
                  child: Text(t(context, 'Condividi album', 'Share album')),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Il nome di una cartella, per le frasi.
String _name(String path) => path.split('/').lastWhere((v) => v.isNotEmpty, orElse: () => path);

Future<void> _explain(BuildContext context, String message) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    content: SingleChildScrollView(child: Text(message)),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
  ),
);

/// La condivisione la fa Ortix: qui si passa la cartella, dopo aver detto che cosa succede.
Future<void> _shareAlbum(BuildContext context, String path, AlbumShare share, OrtixStatus? ortix) async {
  final version = ortix?.version;
  if (version == null) {
    await _explain(
      context,
      t(
        context,
        'Per condividere un album serve l\'app Ortix, che tiene uguali le cartelle tra i tuoi dispositivi con Syncthing. Installala, abbina l\'altro dispositivo e torna qui.\n\nSenza, Ortix Foto funziona come sempre e le foto restano su questo telefono.',
        'Sharing an album needs the Ortix app, which keeps folders identical on your devices with Syncthing. Install it, pair the other device and come back here.\n\nWithout it, Ortix Foto works as usual and your photos stay on this phone.',
      ),
    );
    return;
  }
  if (!AlbumShare.canReceiveFolder(version) || !(ortix?.available ?? false)) {
    await _explain(
      context,
      t(
        context,
        'Ortix $version non sa ancora ricevere un album da Ortix Foto. Aggiorna Ortix alla versione 0.8.1 o successiva.',
        'Ortix $version cannot receive an album from Ortix Foto yet. Update Ortix to version 0.8.1 or later.',
      ),
    );
    return;
  }
  // La cartella già seguita, o quella che la contiene: Ortix apre direttamente la scelta dei dispositivi.
  if (share.link == AlbumLink.followed || share.link == AlbumLink.inside) {
    await syncService.askOrtix(share: true);
    return;
  }
  final album = _name(path);
  final previous = ortix!.path;
  final ok = await showConfirmationDialog(
    context: context,
    message: [
      t(
        context,
        'Ortix si apre con la cartella «$album»: scegli con chi e tocca «Conferma».\n\nNon è una copia di sicurezza: quello che elimini da un lato sparisce anche dall\'altro.',
        'Ortix opens with the folder “$album”: choose with whom and tap “Conferma” (confirm).\n\nThis is not a backup: what you delete on one side disappears from the other too.',
      ),
      if (previous != null && previous != path)
        t(
          context,
          'Lo stato dettagliato passerà da «${_name(previous)}» a «$album». La condivisione di «${_name(previous)}» resta com\'è.',
          'Detailed status moves from “${_name(previous)}” to “$album”. Sharing of “${_name(previous)}” stays as it is.',
        ),
    ].join('\n\n'),
    ok: t(context, 'Apri Ortix', 'Open Ortix'),
  );
  if (!ok) return;
  if (!await syncService.askOrtix(share: false, path: path) && context.mounted) {
    await _explain(context, t(context, 'Ortix non si è aperto. Aprilo e riprova.', 'Ortix did not open. Open it and try again.'));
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
        builder: (context, share, ortix) {
          if (share == null) return const SizedBox();
          final theme = Theme.of(context);
          final italian = parlaItaliano(context);
          final root = share.root;
          return Column(
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Text(_name(path), style: theme.textTheme.titleLarge),
              Text(path, style: theme.textTheme.bodySmall),
              Text(share.label(italian), style: theme.textTheme.titleMedium),
              if (share.link == AlbumLink.inside) Text(t(context, 'Viaggia dentro «${_name(root!)}».', 'Travels inside “${_name(root)}”.')),
              if (share.link == AlbumLink.marked)
                Text(
                  t(
                    context,
                    '«${_name(root!)}» è una cartella di Syncthing. Con chi è condivisa e se è allineata si vede in Ortix.',
                    '“${_name(root)}” is a Syncthing folder. Ortix shows with whom it is shared and whether it is up to date.',
                  ),
                ),
              if (share.link == AlbumLink.none) Text(_with(context, share)),
              for (final device in share.devices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.devices),
                  title: Text(device.name),
                  subtitle: Text(AlbumShare.deviceLabel(device, italian)),
                ),
              if (share.conflicts > 0) Text(t(context, 'Conflitti da risolvere in Ortix: ${share.conflicts}', 'Conflicts to solve in Ortix: ${share.conflicts}')),
              if (ortix?.version != null)
                OutlinedButton(
                  onPressed: syncService.openOrtix,
                  child: Text(t(context, 'Apri Ortix', 'Open Ortix')),
                ),
            ],
          );
        },
      ),
    ),
  ),
);
