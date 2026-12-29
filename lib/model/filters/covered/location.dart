import 'package:aves/model/filters/filters.dart';
import 'package:aves/theme/icons.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:flutter/widgets.dart';

// solo con/senza coordinate: niente nomi di luoghi, che richiederebbero un servizio di rete
class const LocationFilter._private({super.reversed = false}) extends CollectionFilter {
  static const type = 'location';

  static const unlocated = LocationFilter._private();
  static const located = LocationFilter._private(reversed: true);

  @override
  List<Object?> get props => [reversed];

  factory fromMap(Map<String, Object?> json) => (json['reversed'] as bool? ?? false) ? located : unlocated;

  @override
  Map<String, Object?> toJsonMap() => {
    'type': type,
    if (reversed) 'reversed': reversed,
  };

  @override
  EntryPredicate get positiveTest =>
      (entry) => !entry.hasGps;

  @override
  bool get exclusiveProp => true;

  @override
  String get universalLabel => type;

  @override
  String getLabel(BuildContext context) => context.l10n.filterNoLocationLabel;

  @override
  Widget? iconBuilder(BuildContext context, double size, {bool allowGenericIcon = true}) => Icon(AIcons.locationUnlocated, size: size);

  @override
  String get category => type;

  @override
  String get key => '$type-$reversed';
}
