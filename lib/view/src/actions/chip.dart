import 'package:aves/theme/icons.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:aves_model/aves_model.dart';
import 'package:flutter/widgets.dart';

extension ExtraChipActionView on ChipAction {
  String getText(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      .goToAlbumPage => l10n.chipActionGoToAlbumPage,
      .goToTagPage => l10n.chipActionGoToTagPage,
      .goToExplorerPage => l10n.chipActionGoToExplorerPage,
      .ratingOrGreater || .ratingOrLower =>
        // different data depending on state
        toString(),
      .decompose => l10n.chipActionDecompose,
      .reverse =>
        // different data depending on state
        l10n.chipActionFilterOut,
      .hide => l10n.chipActionHide,
      .show => l10n.showTooltip,
    };
  }

  Widget getIcon() {
    final child = Icon(_getIconData());
    return switch (this) {
      _ => child,
    };
  }

  IconData _getIconData() => switch (this) {
    .goToAlbumPage => AIcons.album,
    .goToTagPage => AIcons.tag,
    .goToExplorerPage => AIcons.explorer,
    .ratingOrGreater || .ratingOrLower => AIcons.rating,
    .decompose => AIcons.split,
    .reverse => AIcons.reverse,
    .hide => AIcons.hide,
    .show => AIcons.show,
  };
}
