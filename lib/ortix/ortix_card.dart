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
            subtitle: Text(
              device.updated
                  ? t(context, 'Collegato e aggiornato', 'Connected and up to date')
                  : device.connected
                  ? t(context, 'Collegato, non ancora aggiornato', 'Connected, not up to date yet')
                  : t(context, 'Non collegato adesso', 'Not connected now'),
            ),
          ),
        if (status.conflicts > 0) Text(t(context, 'Conflitti da risolvere in Ortix: ${status.conflicts}', 'Conflicts to solve in Ortix: ${status.conflicts}')),
        if (status.ignored > 0) Text(t(context, 'File che restano solo su questo telefono: ${status.ignored}', 'Files that stay on this phone only: ${status.ignored}')),
        OutlinedButton(
          onPressed: () => syncService.askOrtix(share: status.path != null),
          child: Text(
            status.path == null ? t(context, 'Scegli la cartella in Ortix', 'Choose the folder in Ortix') : t(context, 'Condividi da Ortix', 'Share from Ortix'),
          ),
        ),
      ],
    );
  }
}
