import 'package:aves/locale/aves_locale.dart';
import 'package:aves/model/filters/date.dart';

/// Capisce una data scritta nella ricerca: «2023», «maggio 2023», «05/2023», «12/5/2023», «2023-05-12», «25 dicembre».
/// [monthNames] sono i dodici mesi nella lingua dell'app; bastano le prime tre lettere.
/// Con [bothOrders] una data come 5/6/2023 vale sia giorno/mese sia mese/giorno.
List<DateFilter> parseDateQuery(String query, {required List<String> monthNames, bool bothOrders = false}) {
  final parts = query.trim().toLowerCase().split(RegExp(r'[\s/.\-]+')).where((v) => v.isNotEmpty).toList();
  if (parts.isEmpty || parts.length > 3) return const [];

  bool isYear(String v) => RegExp(r'^(1[89]|20|21)\d\d$').hasMatch(v);
  int? small(String v) => RegExp(r'^\d{1,2}$').hasMatch(v) ? int.parse(v) : null;
  int? named(String v) {
    if (v.length < 3 || small(v) != null) return null;
    final i = monthNames.indexWhere((name) => name.toLowerCase().startsWith(v));
    return i < 0 ? null : i + 1;
  }

  DateFilter? year(String y) => DateFilter(ACalendar.gregorian, DateLevel.y, DateTime(int.parse(y)));
  DateFilter? month(String y, int? m) => m == null || m < 1 || m > 12 ? null : DateFilter(ACalendar.gregorian, DateLevel.ym, DateTime(int.parse(y), m));
  DateFilter? day(String? y, int? m, int? d) {
    if (m == null || d == null || m < 1 || m > 12 || d < 1) return null;
    // Senza anno vale anche il 29 febbraio.
    final date = DateTime(y != null ? int.parse(y) : 2000, m, d);
    if (date.month != m || date.day != d) return null;
    return DateFilter(ACalendar.gregorian, y != null ? DateLevel.ymd : DateLevel.md, date);
  }

  List<DateFilter> numericDay(String? y, String a, String b) {
    final dayFirst = day(y, small(b), small(a));
    final monthFirst = day(y, small(a), small(b));
    return [?dayFirst, if (dayFirst == null || (bothOrders && a != b)) ?monthFirst];
  }

  switch (parts) {
    case [final y] when isYear(y):
      return [?year(y)];
    case [final y, final m] when isYear(y):
      return [?month(y, small(m) ?? named(m))];
    case [final m, final y] when isYear(y):
      return [?month(y, small(m) ?? named(m))];
    case [final a, final b]:
      final m = named(b) ?? named(a);
      return m != null ? [?day(null, m, small(a) ?? small(b))] : numericDay(null, a, b);
    case [final y, final m, final d] when isYear(y):
      return [?day(y, small(m) ?? named(m), small(d))];
    case [final a, final b, final y] when isYear(y):
      final m = named(b) ?? named(a);
      return m != null ? [?day(y, m, small(a) ?? small(b))] : numericDay(y, a, b);
  }
  return const [];
}
