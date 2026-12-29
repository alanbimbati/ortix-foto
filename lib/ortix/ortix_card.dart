import 'package:aves/ortix/album_share.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/testi.dart';
import 'package:material_ui/material_ui.dart';

/// Lo stato della cartella secondo l'app Ortix.
class const OrtixCard({super.key, required final OrtixStatus status}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Text(t(context, 'Cartella secondo Ortix', 'Folder according to Ortix'), style: theme.textTheme.titleLarge),
        Text(status.explanation),
        if (status.path case final path?) Text(path, style: theme.textTheme.bodySmall),
        for (final device in status.devices)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.devices),
            title: Text(device.name),
            subtitle: Text(AlbumShare.deviceLabel(device, parlaItaliano(context))),
          ),
        if (status.conflicts > 0) Text(t(context, 'Conflitti da risolvere in Ortix: ${status.conflicts}', 'Conflicts to solve in Ortix: ${status.conflicts}')),
        if (status.ignored > 0) Text(t(context, 'File che restano solo su questo telefono: ${status.ignored}', 'Files that stay on this phone only: ${status.ignored}')),
        if (status.version != null && !status.available)
          TextButton(onPressed: syncService.openOrtix, child: Text(t(context, 'Apri Ortix', 'Open Ortix')))
        else if (status.version == null)
          Text(
            t(
              context,
              'Per condividere gli album installa l\'app Ortix e abbina l\'altro dispositivo. Poi apri un album e tocca «Condividi album».',
              'To share albums install the Ortix app and pair the other device. Then open an album and tap “Share album”.',
            ),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => syncService.askOrtix(share: status.path != null),
                child: Text(
                  status.path == null ? t(context, 'Scegli la cartella in Ortix', 'Choose the folder in Ortix') : t(context, 'Condividi da Ortix', 'Share from Ortix'),
                ),
              ),
              TextButton(onPressed: syncService.openOrtix, child: Text(t(context, 'Apri Ortix', 'Open Ortix'))),
            ],
          ),
      ],
    );
  }
}
