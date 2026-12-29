enum EntryAction {
  info,
  addShortcut,
  copyToClipboard,
  delete,
  restore,
  convert,
  rename,
  copy,
  move,
  share,
  toggleFavourite,
  // raster
  rotateCCW,
  rotateCW,
  flip,
  crop,
  // vector
  // video
  lockViewer,
  videoSetSpeed,
  videoABRepeat,
  videoToggleMute,
  videoSettings,
  videoTogglePlay,
  videoReplay10,
  videoSkip10,
  videoShowPreviousFrame,
  videoShowNextFrame,
  // external
  edit,
  open,
  openVideoPlayer,
  openMap,
  setAs,
  // platform
  rotateScreen,
  // metadata
  editDate,
  editLocation,
  editTitleDescription,
  editRating,
  editTags,
  removeMetadata,
  exportMetadata,
  // metadata / GeoTIFF
  // metadata / motion photo
  convertMotionPhotoToStillImage,
  viewMotionPhotoVideo,
  // generic
  settings,
}

class EntryActions {
  static const topLevel = <EntryAction>[
    .info,
    .share,
    .crop,
    .edit,
    .rename,
    .delete,
    .copy,
    .move,
    .toggleFavourite,
    .rotateScreen,
  ];

  static const export = <EntryAction>[
    ...exportInternal,
    ...exportExternal,
  ];

  static const exportInternal = <EntryAction>[
    .convert,
    .addShortcut,
    .copyToClipboard,
  ];

  static const exportExternal = <EntryAction>[
    .open,
    .openMap,
    .setAs,
  ];

  static const pageActions = <EntryAction>{
    .videoToggleMute,
    .videoSetSpeed,
    .videoABRepeat,
    .videoSettings,
    ...videoPlayback,
    ...orientationActions,
  };

  static const orientationActions = <EntryAction>[
    .rotateCCW,
    .rotateCW,
    .flip,
  ];

  static const trashed = <EntryAction>[
    .delete,
    .restore,
  ];

  static const video = <EntryAction>[
    .videoToggleMute,
    .videoSetSpeed,
    .videoABRepeat,
    .videoSettings,
    .lockViewer,
  ];

  static const videoPlayback = <EntryAction>[
    .videoReplay10,
    .videoShowPreviousFrame,
    .videoTogglePlay,
    .videoShowNextFrame,
    .videoSkip10,
  ];

  static const commonMetadataActions = <EntryAction>[
    .editDate,
    .editLocation,
    .editTitleDescription,
    .editRating,
    .editTags,
    .removeMetadata,
    .exportMetadata,
  ];

  static const formatSpecificMetadataActions = <EntryAction>[
    .convertMotionPhotoToStillImage,
    .viewMotionPhotoVideo,
  ];
}
