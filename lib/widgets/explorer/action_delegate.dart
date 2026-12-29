import 'package:aves/app_mode.dart';
import 'package:aves/model/device.dart';
import 'package:aves/model/entry/entry.dart';
import 'package:aves/model/filters/path.dart';
import 'package:aves/model/settings/settings.dart';
import 'package:aves/model/source/collection_lens.dart';
import 'package:aves/model/source/collection_source.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/widgets/common/action_mixins/feedback.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:aves/widgets/dialogs/add_shortcut_dialog.dart';
import 'package:aves/widgets/dialogs/aves_dialog.dart';
import 'package:aves/widgets/explorer/page.dart';
import 'package:aves/widgets/filter_grids/common/action_delegates/chip.dart';
import 'package:aves_model/aves_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ExplorerActionDelegate({
  required final VolumeRelativeDirectory directory,
}) with FeedbackMixin {
  bool isVisible(
    ExplorerAction action, {
    required AppMode appMode,
  }) {
    final isMain = appMode == .main;
    final useTvLayout = settings.useTvLayout;
    switch (action) {
      case .addShortcut:
        return isMain && device.canPinShortcut;
      case .setHome:
        return isMain && !useTvLayout;
      case .hide:
        return isMain;
    }
  }

  bool canApply(ExplorerAction action) {
    switch (action) {
      case .addShortcut:
      case .setHome:
      case .hide:
        return true;
    }
  }

  void onActionSelected(BuildContext context, ExplorerAction action) {
    reportService.log('$runtimeType handles $action');
    switch (action) {
      case .addShortcut:
        _addShortcut(context);
      case .setHome:
        _setHome(context);
      case .hide:
        _hide(context);
    }
  }

  PathFilter _getPathFilter() => PathFilter(directory.dirPath);

  CollectionLens _getPathCollection(BuildContext context) {
    return CollectionLens(
      source: context.read<CollectionSource>(),
      filters: {_getPathFilter()},
    );
  }

  Future<void> _addShortcut(BuildContext context) async {
    final collection = _getPathCollection(context);
    final filter = _getPathFilter();
    final defaultName = filter.getLabel(context);

    final result = await showAvesDialog<(AvesEntry?, String)>(
      context: context,
      builder: (context) => AddShortcutDialog(
        defaultName: defaultName,
        collection: collection,
      ),
      routeSettings: const RouteSettings(name: AddShortcutDialog.routeName),
    );
    if (result == null) return;

    final (coverEntry, name) = result;
    if (name.isEmpty) return;

    await appService.pinToHomeScreen(name, coverEntry, route: ExplorerPage.routeName, path: filter.path);
    if (!device.showPinShortcutFeedback) {
      showFeedback(context, FeedbackType.info, context.l10n.genericSuccessFeedback);
    }
  }

  void _setHome(BuildContext context) async {
    settings.setHome(HomePageSetting.explorer, customExplorerPath: directory.dirPath);
    showFeedback(context, FeedbackType.info, context.l10n.genericSuccessFeedback);
  }

  void _hide(BuildContext context) {
    final chipActionDelegate = ChipActionDelegate();
    const action = ChipAction.hide;
    final pathFilter = _getPathFilter();
    if (chipActionDelegate.isVisible(action, filter: pathFilter)) {
      chipActionDelegate.onActionSelected(context, pathFilter, action);
    }
  }
}
