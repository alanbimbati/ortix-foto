import 'package:aves/locale/aves_locale.dart';
import 'package:aves/locale/calendar/ops/base.dart';
import 'package:aves/locale/calendar/ops/gregorian.dart';

extension ExtraIntl4xCalendar on ACalendar {
  int get maxDaysInYear => 366;

  int get maxDaysInMonth => 31;

  CalendarOps get ops {
    return GregorianCalendarOps.instance;
  }
}
