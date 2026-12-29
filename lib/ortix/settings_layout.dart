import 'package:aves/ortix/settings_section.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/widgets/common/basic/scaffold.dart';
import 'package:aves/widgets/settings/accessibility/accessibility.dart';
import 'package:aves/widgets/settings/common/tiles/sub_page.dart';
import 'package:aves/widgets/settings/display/display.dart';
import 'package:aves/widgets/settings/privacy/privacy.dart';
import 'package:aves/widgets/settings/settings_definition.dart';
import 'package:aves/widgets/settings/settings_page.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:material_ui/material_ui.dart';

/// Disposizione sul telefono: in vista le voci di ogni giorno, le altre sotto «Avanzate».
/// Ricerca e TV continuano a usare tutte le sezioni.
bool _inVista(SettingsTile tile) => switch (tile) {
  FoldersTile() || SyncTile() || ConfirmMoveTile() || SettingsTilePrivacyEnableBin() || SettingsTileDisplayThemeBrightness() => true,
  _ => false,
};

List<Widget> impostazioniInVista(BuildContext context, ValueNotifier<String?> expandedNotifier) => [
  ...[
    FoldersTile(),
    SyncTile(),
    ConfirmMoveTile(),
    SettingsTilePrivacyEnableBin(),
    SettingsTileDisplayThemeBrightness(),
  ].map((v) => v.build(context)),
  AccessibilitySection().build(context, expandedNotifier),
  SettingsSubPageTile(
    title: _avanzate,
    routeName: AvanzatePage.routeName,
    builder: (context) => const AvanzatePage(),
  ),
];

String _avanzate(BuildContext context) => t(context, 'Avanzate', 'Advanced');

class AvanzatePage extends StatefulWidget {
  static const routeName = '/settings/advanced';

  const new({super.key});

  @override
  State<AvanzatePage> createState() => _AvanzatePageState();
}

class _AvanzatePageState extends State<AvanzatePage> {
  final ValueNotifier<String?> _expandedNotifier = ValueNotifier(null);

  @override
  void dispose() {
    _expandedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AvesScaffold(
      appBar: AppBar(title: Text(_avanzate(context))),
      body: SafeArea(
        bottom: false,
        child: AnimationLimiter(
          child: SettingsListView(
            children: SettingsPage.sections
                .where((v) => v is! AccessibilitySection)
                .map((v) => v.build(context, _expandedNotifier, where: (tile) => !_inVista(tile)))
                .toList(),
          ),
        ),
      ),
    );
  }
}
