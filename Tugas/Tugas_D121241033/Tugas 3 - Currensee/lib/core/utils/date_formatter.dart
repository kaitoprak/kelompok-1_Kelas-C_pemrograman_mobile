import 'package:intl/intl.dart';

/// Date formatting and API date range utilities.
class DateFormatter {
  DateFormatter._();

  static final DateFormat _apiFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _shortFormat = DateFormat('dd MMM');
  static final DateFormat _monthYearFormat = DateFormat('MMM yyyy');

  /// Formats a [DateTime] into YYYY-MM-DD for Frankfurter API queries.
  static String toApiDate(DateTime date) => _apiFormat.format(date);

  /// Formats an API date string (YYYY-MM-DD) into a readable label.
  static String formatApiDate(String apiDate) {
    final parsed = DateTime.tryParse(apiDate);
    if (parsed == null) return apiDate;
    return _displayFormat.format(parsed);
  }

  /// Formats an API date string into a compact axis label.
  static String formatShortDate(String apiDate, {bool includeYear = false}) {
    final parsed = DateTime.tryParse(apiDate);
    if (parsed == null) return apiDate;
    return includeYear
        ? _monthYearFormat.format(parsed)
        : _shortFormat.format(parsed);
  }

  /// Returns a greeting suited to the current time of day.
  static String timeGreeting([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
