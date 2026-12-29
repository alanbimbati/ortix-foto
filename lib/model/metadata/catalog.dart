import 'package:aves/model/entry/extensions/keys.dart';
import 'package:flutter/foundation.dart';

typedef DateAndZone = (int dateMillis, int? timeZoneOffsetMinutes);

class CatalogMetadata({
  required final int id,
  final int? dateMillis,
  final int? timeZoneOffsetMinutes,
  final bool isAnimated = false,
  var bool isFlipped = false,
  final bool isGeotiff = false,
  final bool is360 = false,
  final bool isMultiPage = false,
  final bool isMotionPhoto = false,
  final bool isHdr = false,
  final bool isSlowMotion = false,
  double? latitude,
  double? longitude,
  var int rating = 0,
  final String? xmpSubjects,
  final String? xmpTitle,
}) {
  double? latitude, longitude;

  // less lenient than Flutter's `precisionErrorTolerance` (1e-10)
  static const double _precisionErrorTolerance = 1e-9;

  static const _isAnimatedMask = 1 << 0;
  static const _isFlippedMask = 1 << 1;
  static const _isGeotiffMask = 1 << 2;
  static const _is360Mask = 1 << 3;
  static const _isMultiPageMask = 1 << 4;
  static const _isMotionPhotoMask = 1 << 5;
  static const _isHdr = 1 << 6; // for images: embedded HDR gainmap, for videos: HDR color transfer
  static const _isSlowMotion = 1 << 7;

  this {
    // Geocoder throws an `IllegalArgumentException` when a coordinate has a funky value like `1.7056881853375E7`
    // We also exclude zero coordinates, taking into account precision errors (e.g. {5.952380952380953e-11,-2.7777777777777777e-10}),
    // but Flutter's `precisionErrorTolerance` (1e-10) is slightly too lenient for this case.
    if (latitude != null && longitude != null && (latitude.abs() > _precisionErrorTolerance || longitude.abs() > _precisionErrorTolerance)) {
      // funny case: some files have latitude and longitude reverse
      // (e.g. a Japanese location at lat~=133 and long~=34, which is a valid longitude but an invalid latitude)
      // so we should check and assign both coordinates at once
      if (latitude >= -90.0 && latitude <= 90.0 && longitude >= -180.0 && longitude <= 180.0) {
        this.latitude = latitude;
        this.longitude = longitude;
      }
    }
  }

  CatalogMetadata copyWith({
    int? id,
    int? dateMillis,
    int? timeZoneOffsetMinutes,
    bool? isAnimated,
    bool? isMultiPage,
    bool? isSlowMotion,
    double? latitude,
    double? longitude,
  }) {
    return CatalogMetadata(
      id: id ?? this.id,
      dateMillis: dateMillis ?? this.dateMillis,
      timeZoneOffsetMinutes: timeZoneOffsetMinutes ?? this.timeZoneOffsetMinutes,
      isAnimated: isAnimated ?? this.isAnimated,
      isFlipped: isFlipped,
      isGeotiff: isGeotiff,
      is360: is360,
      isMultiPage: isMultiPage ?? this.isMultiPage,
      isMotionPhoto: isMotionPhoto,
      isHdr: isHdr,
      isSlowMotion: isSlowMotion ?? this.isSlowMotion,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      rating: rating,
      xmpSubjects: xmpSubjects,
      xmpTitle: xmpTitle,
    );
  }

  factory fromMap(Map map) {
    final flags = map[EntryFields.flags] ?? 0;
    return CatalogMetadata(
      id: map[EntryFields.id],
      dateMillis: map[EntryFields.dateMillis] ?? 0,
      timeZoneOffsetMinutes: map[EntryFields.timeZoneOffsetMinutes],
      isAnimated: flags & _isAnimatedMask != 0,
      isFlipped: flags & _isFlippedMask != 0,
      isGeotiff: flags & _isGeotiffMask != 0,
      is360: flags & _is360Mask != 0,
      isMultiPage: flags & _isMultiPageMask != 0,
      isMotionPhoto: flags & _isMotionPhotoMask != 0,
      isHdr: flags & _isHdr != 0,
      isSlowMotion: flags & _isSlowMotion != 0,
      latitude: map[EntryFields.latitude],
      longitude: map[EntryFields.longitude],
      rating: map[EntryFields.rating] ?? 0,
      xmpSubjects: map[EntryFields.xmpSubjects] ?? '',
      xmpTitle: map[EntryFields.xmpTitle] ?? '',
    );
  }

  Map<String, Object?> toMap() {
    return {
      EntryFields.id: id,
      EntryFields.dateMillis: dateMillis,
      EntryFields.timeZoneOffsetMinutes: timeZoneOffsetMinutes,
      EntryFields.flags:
          (isAnimated ? _isAnimatedMask : 0) |
          (isFlipped ? _isFlippedMask : 0) |
          (isGeotiff ? _isGeotiffMask : 0) |
          (is360 ? _is360Mask : 0) |
          (isMultiPage ? _isMultiPageMask : 0) |
          (isMotionPhoto ? _isMotionPhotoMask : 0) |
          (isHdr ? _isHdr : 0) |
          (isSlowMotion ? _isSlowMotion : 0),
      EntryFields.latitude: latitude,
      EntryFields.longitude: longitude,
      EntryFields.rating: rating,
      EntryFields.xmpSubjects: xmpSubjects,
      EntryFields.xmpTitle: xmpTitle,
    };
  }

  Map<String, Object?> toDbMap() => toMap();

  @override
  String toString() =>
      '$runtimeType#${shortHash(this)}{id=$id, dateMillis=$dateMillis timeZoneOffsetMinutes=$timeZoneOffsetMinutes'
      ', isAnimated=$isAnimated, isFlipped=$isFlipped, isGeotiff=$isGeotiff, is360=$is360, isMultiPage=$isMultiPage'
      ', isMotionPhoto=$isMotionPhoto, isHdr=$isHdr, isSlowMotion=$isSlowMotion'
      ', latitude=$latitude, longitude=$longitude, rating=$rating, xmpSubjects=$xmpSubjects, xmpTitle=$xmpTitle}';
}
