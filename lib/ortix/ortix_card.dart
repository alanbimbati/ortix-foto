import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/testi.dart';
import 'package:material_ui/material_ui.dart';

/// «Apri Ortix».
class const OpenOrtixButton({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: syncService.openOrtix,
    child: Text(t(context, 'Apri Ortix', 'Open Ortix')),
  );
}

/// Il riquadro per quando Ortix manca, tace o è vecchio.
class const OrtixLackBox({super.key, required final OrtixLack lack}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .start,
    spacing: 8,
    children: [
      Text(lack.text(parlaItaliano(context))),
      if (lack != OrtixLack.missing) const OpenOrtixButton(),
    ],
  );
}

/// Dispositivi, conflitti e l'avviso, uguali per la cartella dell'app e per gli album.
class const OrtixDetails({
  super.key,
  required final List<OrtixDevice> devices,
  required final List<OrtixConflict> conflicts,
  required final bool shared,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final italian = parlaItaliano(context);
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        for (final device in devices)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.devices),
            title: Text(device.name),
            subtitle: Text(AlbumShare.deviceLabel(device, italian)),
          ),
        if (conflicts.isNotEmpty) ...[
          Text(AlbumShare.conflictCount(conflicts.length, italian), style: Theme.of(context).textTheme.titleSmall),
          for (final conflict in conflicts) Text('${conflict.copy} – ${conflict.original}', style: small),
        ],
        if (shared)
          Text(
            t(context, 'Non è una copia di sicurezza: quello che elimini qui sparisce anche di là.', 'This is not a backup: what you delete here disappears there too.'),
            style: small,
          ),
      ],
    );
  }
}

/// La richiesta a Ortix, con il testo comune se non si apre.
Future<void> askOrtixOrTell(BuildContext context, OrtixRequest request, {String? path, String? title}) async {
  if (await syncService.askOrtix(request, path: path, title: title) || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(OrtixLack.openFailed(parlaItaliano(context))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        const OpenOrtixButton(),
      ],
    ),
  );
}

/// La cartella dell'app secondo Ortix.
class const OrtixCard({super.key, required final OrtixStatus status}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final italian = parlaItaliano(context);
    final lack = OrtixLack.of(status, folders: false);
    final path = status.path;
    final shared = path != null && AlbumShare.stateOf(status.code) != AlbumState.notShared;
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Text(t(context, 'Sincronizzazione', 'Syncing'), style: theme.textTheme.titleLarge),
        if (lack != null)
          OrtixLackBox(lack: lack)
        else ...[
          Text(AlbumShare.title(status.code, italian), style: theme.textTheme.titleMedium),
          // a volte la frase di Ortix è uguale al titolo
          if (status.explanation != AlbumShare.title(status.code, italian)) Text(status.explanation),
          if (path != null) Text(path, style: theme.textTheme.bodySmall),
          OrtixDetails(devices: status.devices, conflicts: status.conflicts, shared: shared),
          // il resto delle cartelle serve alla griglia: qui si dice solo che per vederle serve il contratto 2
          if (status.contract == 1) const OrtixLackBox(lack: OrtixLack.old),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => askOrtixOrTell(context, OrtixRequest.cartella, path: path),
                child: Text(t(context, 'Usa la cartella di Ortix', 'Use the Ortix folder')),
              ),
              if (path != null)
                OutlinedButton(
                  onPressed: () => askOrtixOrTell(context, OrtixRequest.condividi),
                  child: Text(t(context, 'Condividi', 'Share')),
                ),
              if (shared)
                TextButton(
                  onPressed: () => askOrtixOrTell(context, OrtixRequest.revoca),
                  child: Text(t(context, 'Smetti di condividere', 'Stop sharing')),
                ),
              if (status.contract > 1) const OpenOrtixButton(),
            ],
          ),
        ],
      ],
    );
  }
}
