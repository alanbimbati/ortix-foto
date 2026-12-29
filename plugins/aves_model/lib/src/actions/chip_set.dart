enum ChipSetAction {
  // general
  changeLayout,
  select,
  selectAllNone,
  // browsing
  searchCollection,
  toggleTitleSearch,
  createGroup,
  createAlbum,
  // browsing or selecting
  // selecting (single/multiple filters)
  delete,
  remove,
  hide,
  pin,
  unpin,
  group,
  showCollection,
  // selecting (single filter)
  rename,
  setCover,
}

class ChipSetActions {
  static const appBarGeneral = <ChipSetAction>[
    .changeLayout,
    .select,
    .selectAllNone,
  ];

  // `null` items are converted to dividers
  static const appBarItemBrowsing = <ChipSetAction?>[
    .toggleTitleSearch,
    .searchCollection,
    null,
    ..._contextBrowsing,
    null,
    ..._filterCreation,
  ];

  // `null` items are converted to dividers
  static const appBarTvItemSelecting = <ChipSetAction?>[
    .showCollection,
    .setCover,
    .pin,
    .unpin,
    .hide,
    null,
    ..._contextBrowsing,
  ];

  // `null` items are converted to dividers
  static const bottomBarSelecting = <ChipSetAction?>[
    .showCollection,
    .setCover,
    .pin,
    .unpin,
    .group,
    .hide,
    null,
    .delete,
    .remove,
    .rename,
    null,
  ];

  static const _contextBrowsing = <ChipSetAction>[
  ];

  static const _filterCreation = <ChipSetAction>[
    .createAlbum,
  ];

  static const browsingQuickActions = <ChipSetAction>[
    .searchCollection,
  ];

  static const selectionQuickActions = <ChipSetAction>[
    .setCover,
    .pin,
    .unpin,
    .showCollection,
  ];
}
