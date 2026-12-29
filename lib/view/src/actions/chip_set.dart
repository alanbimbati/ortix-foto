import 'package:aves/theme/icons.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:aves_model/aves_model.dart';
import 'package:material_ui/material_ui.dart';

extension ExtraChipSetActionView on ChipSetAction {
  String getText(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      // general
      .changeLayout => l10n.menuActionConfigureView,
      .select => l10n.menuActionSelect,
      .selectAllNone =>
        // different data depending on toggle state
        l10n.menuActionSelectAll,
      // browsing
      .searchCollection => MaterialLocalizations.of(context).searchFieldLabel,
      .toggleTitleSearch =>
        // different data depending on toggle state
        l10n.collectionActionShowTitleSearch,
      .createGroup => l10n.chipActionCreateGroup,
      .createAlbum => l10n.chipActionCreateAlbum,
      // browsing or selecting
      // selecting (single/multiple filters)
      .delete => l10n.chipActionDelete,
      .remove => l10n.chipActionRemove,
      .hide => l10n.chipActionHide,
      .pin => l10n.chipActionPin,
      .unpin => l10n.chipActionUnpin,
      .group => l10n.chipActionGroup,
      .showCollection => l10n.chipActionShowCollection,
      // selecting (single filter)
      .rename => l10n.chipActionRename,
      .setCover => l10n.chipActionSetCover,
    };
  }

  Widget getIcon() => Icon(_getIconData());

  IconData _getIconData() {
    return switch (this) {
      // general
      .changeLayout => AIcons.changeLayout,
      .select => AIcons.select,
      .selectAllNone =>
        // different data depending on toggle state
        AIcons.selected,
      // browsing
      .searchCollection => AIcons.search,
      .toggleTitleSearch =>
        // different data depending on toggle state
        AIcons.showTitleFilter,
      .createGroup => AIcons.add,
      .createAlbum => AIcons.add,
      // browsing or selecting
      // selecting (single/multiple filters)
      .delete => AIcons.delete,
      .remove => AIcons.remove,
      .hide => AIcons.hide,
      .pin => AIcons.pin,
      .unpin => AIcons.unpin,
      .group => AIcons.group,
      .showCollection => AIcons.allCollection,
      // selecting (single filter)
      .rename => AIcons.rename,
      .setCover => AIcons.setCover,
    };
  }
}
