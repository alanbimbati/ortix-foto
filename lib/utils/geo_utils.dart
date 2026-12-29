import 'dart:math';

import 'package:aves_utils/aves_utils.dart';
import 'package:latlong2/latlong.dart';

class GeoUtils {
  static LatLng getLatLngCenter(List<LatLng> points) {
    double x = 0;
    double y = 0;
    double z = 0;

    points.forEach((point) {
      final lat = point.latitudeInRad;
      final lng = point.longitudeInRad;
      x += cos(lat) * cos(lng);
      y += cos(lat) * sin(lng);
      z += sin(lat);
    });

    final pointCount = points.length;
    x /= pointCount;
    y /= pointCount;
    z /= pointCount;

    final lng = atan2(y, x);
    final hyp = sqrt(x * x + y * y);
    final lat = atan2(z, hyp);
    return LatLng(radianToDeg(lat), radianToDeg(lng));
  }

  static bool contains(LatLng sw, LatLng ne, LatLng? point) {
    if (point == null) return false;
    final lat = point.latitude;
    final lng = point.longitude;
    final south = sw.latitude;
    final north = ne.latitude;
    final west = sw.longitude;
    final east = ne.longitude;
    return (south <= lat && lat <= north) && (west <= east ? (west <= lng && lng <= east) : (west <= lng || lng <= east));
  }

}

String toGeoUri(LatLng latLng, {double? zoom}) {
  final latitude = roundToPrecision(latLng.latitude, decimals: 6);
  final longitude = roundToPrecision(latLng.longitude, decimals: 6);
  var uri = 'geo:$latitude,$longitude?q=$latitude,$longitude';
  if (zoom != null) {
    uri += '&z=$zoom';
  }
  return uri;
}
