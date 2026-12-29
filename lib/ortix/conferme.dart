import 'dart:async';

import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/widgets/dialogs/aves_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Chiede conferma prima di toccare gli originali. Non si può disattivare: solo gli spostamenti
/// la chiedono una volta sola, vedi `spostamenti.dart`. Se [syncPaths] non è
/// vuoto, il pulsante resta spento finché non si sa che cosa succede sugli altri dispositivi.
Future<bool> confermaOriginali({
  required BuildContext context,
  required String message,
  required String ok,
  Iterable<String?> syncPaths = const [],
  // al posto di [syncPaths], se l'avviso è già stato chiesto
  Future<SyncWarning?>? warning,
  String? note,
}) async {
  final paths = syncPaths.nonNulls.toList();
  final pending = warning ?? (paths.isEmpty ? null : syncService.consequences(paths, moving: false));
  final confirmed = await showAvesDialog<bool>(
    context: context,
    builder: (context) => _ConfermaDialog(message: message, ok: ok, warning: pending, note: note),
    routeSettings: const RouteSettings(name: AvesDialog.confirmationRouteName),
  );
  return confirmed ?? false;
}

/// Ruotare e capovolgere scrivono nell'originale: cambia l'orientamento, non i pixel né gli altri metadati.
Future<bool> confermaRotazione(BuildContext context, int count) => confermaOriginali(
  context: context,
  message: count == 1
      ? t(context, 'Modificare l\'originale? Cambia solo l\'orientamento: qualità, data e luogo restano.', 'Change the original? Only the orientation changes: quality, date and place stay.')
      : t(context, 'Modificare $count originali? Cambia solo l\'orientamento: qualità, data e luogo restano.', 'Change $count originals? Only the orientation changes: quality, date and place stay.'),
  ok: t(context, 'Modifica', 'Change'),
);

/// Voto ed etichette scelti al volo dal pulsante rapido.
Future<bool> confermaMetadati(BuildContext context) => confermaOriginali(
  context: context,
  message: t(context, 'Scrivere questa informazione nel file originale?', 'Write this information in the original file?'),
  ok: t(context, 'Scrivi', 'Write'),
);

class const _ConfermaDialog({
  required final String message,
  required final String ok,
  required final Future<SyncWarning?>? warning,
  required final String? note,
}) extends StatefulWidget {
  @override
  State<_ConfermaDialog> createState() => _ConfermaDialogState();
}

class _ConfermaDialogState extends State<_ConfermaDialog> {
  late bool _checking = widget.warning != null;
  String? _warning;

  @override
  void initState() {
    super.initState();
    if (_checking) unawaited(_check());
  }

  Future<void> _check() async {
    final warning = await widget.warning;
    if (!mounted) return;
    setState(() {
      _checking = false;
      _warning = warning?.text;
    });
  }

  @override
  Widget build(BuildContext context) {
    final warning = _warning;
    final note = widget.note;
    return AvesDialog(
      scrollableContent: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 16,
            children: [
              Text(widget.message),
              if (_checking) Text(t(context, 'Controllo della sincronizzazione…', 'Checking sync…')),
              if (warning != null)
                Text(
                  warning,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (note != null) Text(note, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
      actions: [
        const CancelButton<bool>(result: false),
        TextButton(
          onPressed: _checking ? null : () => Navigator.maybeOf(context)?.pop(true),
          child: Text(widget.ok.toUpperCase()),
        ),
      ],
    );
  }
}
