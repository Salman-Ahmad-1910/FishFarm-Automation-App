import 'package:intl/intl.dart';

/// Every date and time in the app is farm time (GMT+5), 12-hour, whatever the
/// phone's own time zone is set to.
class FarmTime {
  FarmTime._();

  static const Duration offset = Duration(hours: 5);

  /// The farm's wall clock at the moment [t].
  static DateTime of(DateTime t) => t.toUtc().add(offset);

  static String _format(String pattern, DateTime t) =>
      DateFormat(pattern).format(of(t));

  /// 26/12/2026, 03:05:09 PM
  static String dateTime(DateTime t) => _format('dd/MM/yyyy, hh:mm:ss a', t);

  /// 26/12, 03:05 PM
  static String short(DateTime t) => _format('dd/MM, hh:mm a', t);

  /// Saturday, 26/12/2026
  static String day(DateTime t) => _format('EEEE, dd/MM/yyyy', t);

  /// 26/12/2026
  static String date(DateTime t) => _format('dd/MM/yyyy', t);

  /// 26/12
  static String dayMonth(DateTime t) => _format('dd/MM', t);

  /// 03:05 PM
  static String time(DateTime t) => _format('hh:mm a', t);
}
