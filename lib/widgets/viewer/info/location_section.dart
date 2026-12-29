import 'package:aves/model/entry/entry.dart';
import 'package:aves/model/entry/extensions/location.dart';
import 'package:aves/model/settings/enums/coordinate_format.dart';
import 'package:aves/model/settings/settings.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/theme/icons.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:aves/widgets/common/identity/buttons/outlined_button.dart';
import 'package:aves/widgets/dialogs/aves_dialog.dart';
import 'package:aves/widgets/viewer/info/common.dart';
import 'package:material_ui/material_ui.dart';

// coordinates only: the map itself is left to the app chosen by the user
class LocationSection extends StatelessWidget {
  final AvesEntry entry;
  final bool showTitle;

  const new({
    super.key,
    required this.entry,
    required this.showTitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: entry.metadataChangeNotifier,
      builder: (context, child) {
        final latLng = entry.latLng;
        if (latLng == null) return const SizedBox();

        final l10n = context.l10n;
        return Column(
          crossAxisAlignment: .start,
          children: [
            if (showTitle) const SectionRow(icon: AIcons.location),
            InfoRowGroup(
              info: {
                l10n.viewerInfoLabelCoordinates: settings.coordinateFormat.format(context, latLng),
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AvesOutlinedButton(
                label: l10n.entryActionOpenMap,
                onPressed: () => _openMapApp(context),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openMapApp(BuildContext context) async {
    final latLng = entry.latLng;
    if (latLng == null) return;

    final success = await appService.openMap(latLng);
    if (!success && context.mounted) await showNoMatchingAppDialog(context);
  }
}
