import 'package:aves/ortix/folders_page.dart';
import 'package:aves/ortix/spostamenti.dart';
import 'package:aves/ortix/sync_page.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/theme/colors.dart';
import 'package:aves/widgets/settings/common/tile_leading.dart';
import 'package:aves/widgets/settings/common/tiles/single_selection.dart';
import 'package:aves/widgets/settings/common/tiles/sub_page.dart';
import 'package:aves/widgets/settings/settings_definition.dart';
import 'package:aves_model/aves_model.dart';
import 'package:material_ui/material_ui.dart';

class OrtixSection extends SettingsSection {
  @override
  String get key => 'ortix';

  @override
  Widget icon(BuildContext context) => const SettingsTileLeading(
    icon: Icons.folder_outlined,
    color: AvesColorsData.defaultAccent,
  );

  @override
  String title(BuildContext context) => t(context, 'Cartelle e Syncthing', 'Folders and Syncthing');

  @override
  Future<List<SettingsTile>> tiles(BuildContext context) async => [
    FoldersTile(),
    SyncTile(),
    ConfirmMoveTile(),
    if (await storagePermissionService.getMediaManagement() != null) _MediaManagementTile(),
    _KeyTile(),
  ];
}

class FoldersTile extends SettingsTile {
  @override
  List<String> get settingKeys => [SettingKeys.extraFoldersKey];

  @override
  String title(BuildContext context) => t(context, 'Cartelle da mostrare', 'Folders to show');

  @override
  Widget build(BuildContext context) => SettingsSubPageTile(
    title: title,
    routeName: FoldersPage.routeName,
    builder: (context) => const FoldersPage(),
  );
}

class SyncTile extends SettingsTile {
  @override
  List<String> get settingKeys => [];

  @override
  String title(BuildContext context) => t(context, 'Stato di Syncthing', 'Syncthing status');

  @override
  Widget build(BuildContext context) => SettingsSubPageTile(
    title: title,
    routeName: SyncPage.routeName,
    builder: (context) => const SyncPage(),
  );
}

class ConfirmMoveTile extends SettingsTile {
  @override
  List<String> get settingKeys => [SettingKeys.confirmEveryMoveKey];

  @override
  String title(BuildContext context) => t(context, 'Conferma prima di spostare', 'Confirm before moving');

  @override
  Widget build(BuildContext context) => SettingsSelectionListTile<bool>(
    values: const [false, true],
    getName: (context, every) => every ? t(context, 'Ogni volta', 'Every time') : t(context, 'Solo la prima volta', 'Only the first time'),
    selector: (context, s) => s.confirmEveryMove,
    onSelection: impostaConfermaSpostamenti,
    tileTitle: title,
    dialogTitle: title(context),
    optionSubtitleBuilder: (every) => every ? null : t(context, 'Scegliendola di nuovo, la conferma ricompare al prossimo spostamento.', 'Choosing it again brings the question back at the next move.'),
  );
}

class _MediaManagementTile extends SettingsTile {
  @override
  List<String> get settingKeys => [];

  @override
  String title(BuildContext context) => t(context, 'Richieste di Android', 'Android requests');

  @override
  Widget build(BuildContext context) => GestioneContenutiTile(title: title(context));
}

class _KeyTile extends SettingsTile {
  @override
  List<String> get settingKeys => [];

  @override
  String title(BuildContext context) => t(context, 'Chiave API di Syncthing', 'Syncthing API key');

  @override
  Widget build(BuildContext context) => SettingsSubPageTile(
    title: title,
    routeName: SyncPage.keyRouteName,
    builder: (context) => const SyncPage(keyOnly: true),
  );
}
