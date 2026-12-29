import 'dart:async';

import 'package:aves/model/settings/settings.dart';
import 'package:aves/model/source/collection_source.dart';
import 'package:aves/ortix/folder_filter.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/widgets/common/basic/scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Quali cartelle leggere oltre a DCIM, Pictures e Ortix/Foto.
class FoldersPage extends StatefulWidget {
  static const routeName = '/settings/folders';

  const new({super.key});

  @override
  State<FoldersPage> createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> {
  late final CollectionSource _source;
  final List<String> _initial = settings.extraFolders;
  late final Future<Map<String, int>> _found = mediaStoreService.getOtherFolders(FolderFilter.currentDefaults());

  @override
  void initState() {
    super.initState();
    // Va preso subito: alla chiusura della pagina il contesto non si può più interrogare.
    _source = context.read<CollectionSource>();
  }

  @override
  void dispose() {
    if (!_same(_initial, settings.extraFolders)) unawaited(_reload(_source));
    super.dispose();
  }

  static bool _same(List<String> a, List<String> b) => a.length == b.length && a.every(b.contains);

  /// Rilegge l'archivio con le cartelle nuove, dopo l'eventuale lettura già in corso.
  static Future<void> _reload(CollectionSource source) async {
    if (!source.isReady) {
      final ready = Completer<void>();
      void onChange() {
        if (source.isReady && !ready.isCompleted) ready.complete();
      }

      source.stateNotifier.addListener(onChange);
      await ready.future;
      source.stateNotifier.removeListener(onChange);
    }
    await source.init(scope: CollectionSource.fullScope);
  }

  void _toggle(String path, bool selected) {
    final folders = settings.extraFolders..remove(path);
    if (selected) folders.add(path);
    setState(() => settings.extraFolders = folders);
  }

  @override
  Widget build(BuildContext context) {
    final extra = settings.extraFolders;
    return AvesScaffold(
      appBar: AppBar(title: Text(titolo(context))),
      body: SafeArea(
        child: FutureBuilder<Map<String, int>>(
          future: _found,
          builder: (context, snapshot) {
            final found = snapshot.data ?? {};
            final paths = {...extra, ...found.keys}.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
            return ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    t(
                      context,
                      'Ortix Foto legge solo queste cartelle, con le loro sottocartelle. Tutto il resto non entra nell\'app.',
                      'Ortix Foto only reads these folders, with their subfolders. Everything else stays out of the app.',
                    ),
                  ),
                ),
                ...FolderFilter.currentDefaults().map(
                  (v) => ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: Text(v.split('/').last),
                    subtitle: Text(v),
                    trailing: Text(t(context, 'Sempre', 'Always')),
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    t(context, 'Altre cartelle con foto o video', 'Other folders with photos or videos'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (paths.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(t(context, 'Non ce ne sono.', 'There are none.')),
                  ),
                ...paths.map((path) {
                  final count = found[path];
                  return CheckboxListTile(
                    value: extra.contains(path),
                    onChanged: (v) => _toggle(path, v ?? false),
                    title: Text(_name(context, path)),
                    subtitle: Text(count == null ? path : '$path\n${_count(context, count)}'),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Le radici non hanno un nome leggibile: «0» o il codice della scheda.
  static String _name(BuildContext context, String path) => switch (path.split('/')) {
    ['', 'storage', 'emulated', _] => t(context, 'Tutta la memoria interna', 'All internal storage'),
    ['', 'storage', _] => t(context, 'Tutta la scheda SD', 'The whole SD card'),
    final parts => parts.last,
  };

  static String _count(BuildContext context, int n) => n == 1 ? t(context, '1 elemento', '1 item') : t(context, '$n elementi', '$n items');

  static String titolo(BuildContext context) => t(context, 'Cartelle da mostrare', 'Folders to show');
}
