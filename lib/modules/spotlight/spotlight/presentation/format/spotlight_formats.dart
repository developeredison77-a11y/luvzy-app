import 'package:intl/intl.dart';

/// Parses a calendar date (`YYYY-MM-DD`) without any timezone shift.
DateTime? parseCalendarDate(String date) {
  final parts = date.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime.utc(y, m, d);
}

String isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// [date] moved by [days] calendar days.
String addDays(String date, int days) {
  final parsed = parseCalendarDate(date);
  return parsed == null ? date : isoDate(parsed.add(Duration(days: days)));
}

/// A calendar date in the page's language ("Mon, 12 Nov"). Falls back to
/// the raw text when it cannot be read.
String formatCalendarDay(String localeName, String date) {
  final parsed = parseCalendarDate(date);
  return parsed == null ? date : DateFormat.MMMEd(localeName).format(parsed);
}

/// A calendar date with its year ("12 Nov 2026").
String formatCalendarDate(String localeName, String date) {
  final parsed = parseCalendarDate(date);
  return parsed == null ? date : DateFormat.yMMMd(localeName).format(parsed);
}

/// A short day and month ("12 Nov").
String formatDayMonth(String localeName, String date) {
  final parsed = parseCalendarDate(date);
  return parsed == null ? date : DateFormat.MMMd(localeName).format(parsed);
}

/// A coin count with digit grouping for the page's language.
String formatCoins(String localeName, int value) {
  try {
    return NumberFormat.decimalPattern(
      localeName == 'en' ? 'en_IN' : localeName.replaceAll('-', '_'),
    ).format(value);
  } on Object {
    return '$value';
  }
}
