enum ExplorerAction {
  addShortcut,
  setHome,
  hide,
}

class ExplorerActions {
  // `null` items are converted to dividers
  static const appBarItemBrowsing = <ExplorerAction?>[
    null,
    .hide,
    .addShortcut,
    .setHome,
  ];
}
