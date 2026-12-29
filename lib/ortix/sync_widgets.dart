import 'dart:async';

import 'package:aves/model/entry/entry.dart';
import 'package:aves/model/filters/container/album_group.dart';
import 'package:aves/model/filters/filters.dart';
import 'package:aves/model/selection.dart';
import 'package:aves/ortix/album_bar.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/sync_page.dart';
import 'package:aves/ortix/testi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Un'icona diversa per ogni stato: il colore non è mai l'unico indizio.
IconData syncIcon(String name) => switch (name) {
  'COLLEGATA' => Icons.link,
  'FUORI' => Icons.link_off,
  'SPENTO' => Icons.cloud_off_outlined,
  'IGNORATO' => Icons.block,
  'IN_CORSO' => Icons.sync,
  'DA_CONTROLLARE' => Icons.cloud_outlined,
  'COPIATO' => Icons.cloud_done,
  'ULTIMO_NOTO' => Icons.history,
  'SOLO_QUI' => Icons.smartphone,
  'CONFLITTO' => Icons.call_split,
  'ERRORE' => Icons.error_outline,
  'ALLINEATA' => Icons.checklist,
  _ => Icons.help_outline,
};

Color syncColor(SyncTint tint, Brightness brightness) {
  final dark = brightness == .dark;
  return switch (tint) {
    .verde => dark ? const Color(0xFF81C995) : const Color(0xFF1E8E3E),
    .blu => dark ? const Color(0xFF8AB4F8) : const Color(0xFF1A73E8),
    .arancio => dark ? const Color(0xFFFDD663) : const Color(0xFFB06000),
    .rosso => dark ? const Color(0xFFF28B82) : const Color(0xFFD93025),
    .grigio => dark ? const Color(0xFF9AA0A6) : const Color(0xFF5F6368),
    .tenue => const Color(0x409AA0A6),
  };
}

/// Tiene aggiornato lo stato di un percorso finché è sullo schermo.
class const SyncStatusBuilder({
  super.key,
  required final String path,
  final bool directory = false,
  // cambia quando cambia il file, così uno stato vecchio non vale più
  final int? version,
  final bool detail = false,
  final Duration delay = Duration.zero,
  required final Widget Function(BuildContext context, SyncInfo? info) builder,
}) extends StatefulWidget {
  @override
  State<SyncStatusBuilder> createState() => _SyncStatusBuilderState();
}

class _SyncStatusBuilderState extends State<SyncStatusBuilder> {
  SyncInfo? _info;
  Timer? _timer;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    syncService.addListener(_load);
    _start();
  }

  @override
  void didUpdateWidget(covariant SyncStatusBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.version != widget.version) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    syncService.removeListener(_load);
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _info = widget.detail ? null : syncService.cached(widget.path, directory: widget.directory, version: widget.version);
    if (_info == null) _timer = Timer(widget.delay, _loadWhenCalm);
  }

  // durante lo scorrimento veloce non si chiede niente: le miniature passano prima della risposta
  void _loadWhenCalm() {
    if (!mounted) return;
    if (Scrollable.recommendDeferredLoadingForContext(context)) {
      _timer = Timer(widget.delay, _loadWhenCalm);
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    final info = widget.detail
        ? await syncService.details(widget.path, directory: widget.directory) //
        : await syncService.status(widget.path, directory: widget.directory, version: widget.version);
    if (mounted && request == _request) setState(() => _info = info);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _info);
}

/// Bollino sulle miniature delle foto e degli album.
class const SyncBadge({
  super.key,
  required final String path,
  final bool directory = false,
  final int? version,
  final double size = 14,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SyncStatusBuilder(
        path: path,
        directory: directory,
        version: version,
        delay: const Duration(milliseconds: 150),
        builder: (context, info) {
          if (info == null || !info.show) return const SizedBox();
          return Semantics(
            label: 'Syncthing: ${info.text}',
            child: Container(
              margin: const EdgeInsets.all(3),
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: Color(0xB3000000), shape: BoxShape.circle),
              child: Icon(syncIcon(info.icon), size: size, color: syncColor(info.tint, Brightness.dark)),
            ),
          );
        },
      ),
    );
  }
}

class const EntrySyncBadge({
  super.key,
  required final AvesEntry entry,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final path = entry.path;
    // il cestino sta fuori dalle cartelle sincronizzate
    if (path == null || entry.trashed) return const SizedBox();
    // in alto a destra, durante la selezione, c'è il segno di spunta
    if (context.select<Selection<AvesEntry>?, bool>((v) => v?.isSelecting ?? false)) return const SizedBox();
    return Align(
      alignment: .topEnd,
      child: SyncBadge(path: path, version: entry.dateModifiedMillis),
    );
  }
}

class const AlbumSyncBadge({
  super.key,
  required final String path,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (context.select<Selection<FilterGridItem<AlbumBaseFilter>>?, bool>((v) => v?.isSelecting ?? false)) return const SizedBox();
    // con la chiave parla Syncthing; senza, quello che sanno Ortix e il segnale nella cartella
    return SyncStatusBuilder(
      path: path,
      directory: true,
      builder: (context, info) => info != null && info.show
          ? SyncBadge(path: path, directory: true, size: 16)
          : AlbumShareBuilder(
              path: path,
              builder: (context, share, ortix) {
                if (share == null || !share.isShared) return const SizedBox();
                return IgnorePointer(
                  child: Semantics(
                    label: share.label(parlaItaliano(context)),
                    child: Container(
                      margin: const EdgeInsets.all(3),
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(color: Color(0xB3000000), shape: BoxShape.circle),
                      child: const Icon(Icons.people_outline, size: 16, color: Color(0xFF8FD86E)),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class const SyncBars({
  super.key,
  required final List<SyncDevice> devices,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ExcludeSemantics(
      child: Row(
        spacing: 4,
        children: devices
            .map(
              (v) => Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                  child: LinearProgressIndicator(
                    value: v.fill,
                    minHeight: 6,
                    color: syncColor(v.tint, brightness),
                    backgroundColor: syncColor(SyncTint.tenue, brightness),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

/// Stato, motivo e dispositivi, per intero.
class const SyncDetails({
  super.key,
  required final SyncInfo info,
  final String? title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final brightness = theme.brightness;
    final reason = info.reason;
    final limit = info.limit;
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        if (title != null) Text(title!, style: theme.textTheme.titleSmall),
        Row(
          crossAxisAlignment: .start,
          spacing: 12,
          children: [
            Icon(syncIcon(info.icon), color: syncColor(info.tint, brightness)),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                spacing: 4,
                children: [
                  Text(info.text),
                  if (reason != null) Text(reason, style: small),
                  if (limit != null && !(reason ?? '').contains(limit)) Text(limit, style: small),
                ],
              ),
            ),
          ],
        ),
        if (info.devices.isNotEmpty) ...[
          SyncBars(devices: info.devices),
          ...info.devices.map(
            (v) => Row(
              crossAxisAlignment: .start,
              spacing: 12,
              children: [
                SizedBox(
                  width: 24,
                  child: Icon(Icons.devices, size: 16, color: syncColor(v.tint == .tenue ? .grigio : v.tint, brightness)),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: v.name,
                          style: const TextStyle(fontWeight: .bold),
                        ),
                        TextSpan(text: '\n${v.text ?? ''}', style: small),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Nelle informazioni di una foto: la foto e la sua cartella.
class const SyncSection({
  super.key,
  required final AvesEntry entry,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final path = entry.path;
    final directory = entry.directory;
    if (path == null || directory == null || entry.trashed) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      child: SyncStatusBuilder(
        path: path,
        version: entry.dateModifiedMillis,
        detail: true,
        builder: (context, info) {
          if (info == null) return const SizedBox();
          return Column(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              Text('Syncthing', style: Theme.of(context).textTheme.titleMedium),
              SyncDetails(info: info),
              SyncStatusBuilder(
                path: directory,
                directory: true,
                detail: true,
                builder: (context, folder) => folder == null || !folder.show ? const SizedBox() : SyncDetails(info: folder, title: t(context, 'Cartella «${directory.split('/').last}»', 'Folder “${directory.split('/').last}”')),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => SyncPage.open(context),
                    child: Text(t(context, 'Apri la pagina Syncthing', 'Open the Syncthing page')),
                  ),
                  TextButton(
                    onPressed: syncService.recheck,
                    child: Text(t(context, 'Ricontrolla', 'Check again')),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
