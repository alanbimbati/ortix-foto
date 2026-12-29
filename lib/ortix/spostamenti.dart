import 'dart:async';

import 'package:aves/model/settings/settings.dart';
import 'package:aves/ortix/conferme.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/widgets/dialogs/aves_confirmation_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Conferma di uno spostamento. Compare la prima volta, e ancora la prima volta che si esce da una
/// cartella sincronizzata; poi non più, a meno che l'utente non la voglia sempre.
Future<bool> confermaSpostamento({
  required BuildContext context,
  required String message,
  required List<String> paths,
  required String? destination,
}) async {
  final every = settings.confirmEveryMove;
  final first = !settings.moveExplained;
  if (!every && !first && settings.syncMoveExplained) return true;

  final checking = syncService.consequences(paths, moving: true, destination: destination);
  if (!every && !first) {
    final warning = await checking;
    if (warning == null || !warning.disappears) return true;
    if (!context.mounted) return false;
  }

  final confirmed = await confermaOriginali(
    context: context,
    message: message,
    ok: t(context, 'Sposta', 'Move'),
    warning: checking,
    note: every
        ? null
        : t(
            context,
            'Lo chiedo solo la prima volta: i prossimi spostamenti partono subito. Per cambiare: Impostazioni, Cartelle e Syncthing.',
            'I only ask the first time: the next moves start right away. To change this: Settings, Folders and Syncthing.',
          ),
  );
  // un annullamento non conta: la prossima volta si richiede
  if (confirmed) {
    settings.moveExplained = true;
    if ((await checking)?.disappears ?? false) settings.syncMoveExplained = true;
  }
  return confirmed;
}

/// Scegliere di nuovo «solo la prima volta» fa ricomparire la conferma al prossimo spostamento.
void impostaConfermaSpostamenti(bool every) {
  settings.confirmEveryMove = every;
  settings.moveExplained = false;
  settings.syncMoveExplained = false;
}

String _spiegazione(BuildContext context) => t(
  context,
  'Android chiede il permesso ogni volta che un\'app modifica o sposta foto fatte da altre app. '
      'Per non vedere più la sua richiesta, consenti a Ortix Foto di gestire i contenuti multimediali nella prossima schermata.\n\n'
      'Varrà anche quando elimini o modifichi una foto: lì resta la conferma di Ortix Foto. '
      'Non dà accesso ad altri file, e puoi toglierlo quando vuoi.',
  'Android asks for permission every time an app changes or moves photos taken by other apps. '
      'To stop seeing its request, allow Ortix Foto to manage media in the next screen.\n\n'
      'It will also apply when you delete or change a photo: there, Ortix Foto still asks. '
      'It gives no access to other files, and you can turn it off at any time.',
);

/// Una volta sola, quando Android sta per mostrare la sua richiesta. Comunque vada, lo spostamento
/// continua: senza il permesso compare la richiesta di Android, una per gruppo di foto.
Future<void> proponiGestioneContenuti(BuildContext context) async {
  if (settings.mediaManagementOffered) return;
  if (await storagePermissionService.getMediaManagement() != false || !context.mounted) return;

  final accepted = await showConfirmationDialog(
    context: context,
    message: _spiegazione(context),
    ok: t(context, 'Continua', 'Continue'),
    cancel: t(context, 'NO, GRAZIE', 'NO, THANKS'),
  );
  settings.mediaManagementOffered = true;
  if (accepted) await apriGestioneContenuti();
}

/// Apre la schermata di Android e aspetta il ritorno nell'app.
Future<void> apriGestioneContenuti() async {
  final back = Completer<void>();
  var left = false;
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      if (state != .resumed) {
        left = true;
      } else if (left && !back.isCompleted) {
        back.complete();
      }
    },
  );
  try {
    if (await storagePermissionService.openMediaManagementSettings()) await back.future;
  } finally {
    listener.dispose();
  }
}

/// Voce delle impostazioni: dice com'è adesso il permesso e apre la schermata di Android per cambiarlo.
class const GestioneContenutiTile({super.key, required final String title}) extends StatefulWidget {
  @override
  State<GestioneContenutiTile> createState() => _GestioneContenutiTileState();
}

class _GestioneContenutiTileState extends State<GestioneContenutiTile> {
  bool? _granted;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final granted = await storagePermissionService.getMediaManagement();
    if (mounted) setState(() => _granted = granted);
  }

  Future<void> _open() async {
    if (_granted == false &&
        !await showConfirmationDialog(
          context: context,
          message: _spiegazione(context),
          ok: t(context, 'Continua', 'Continue'),
        )) {
      return;
    }
    await apriGestioneContenuti();
    await _read();
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(widget.title),
    subtitle: switch (_granted) {
      true => Text(t(context, 'Non compaiono: Ortix Foto può gestire foto e video', 'Not shown: Ortix Foto can manage photos and videos')),
      false => Text(t(context, 'Compaiono a ogni spostamento o modifica', 'Shown at every move or change')),
      null => null,
    },
    onTap: _open,
  );
}
