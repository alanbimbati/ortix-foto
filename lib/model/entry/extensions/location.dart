import 'package:aves/model/entry/entry.dart';
import 'package:latlong2/latlong.dart';

extension ExtraAvesEntryLocation on AvesEntry {
  LatLng? get latLng => hasGps ? LatLng(catalogMetadata!.latitude!, catalogMetadata!.longitude!) : null;
}
