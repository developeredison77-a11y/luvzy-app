import 'package:intl/intl.dart' show DateFormat;

import '../../../../../core/text/text.dart';

/// When a rating was given: "Just now", "12 min ago", "2 hours ago" (under 3
/// hours), "Yesterday, 8:45 PM", then "Dec 5" this year, else "Dec 5, 2025".
String ratingTimeLabel(DateTime at, DateTime now) {
  final l10n = appText;
  final locale = l10n.localeName;
  final local = at.toLocal();
  final current = now.toLocal();
  final ago = current.difference(local);
  // A clock a little ahead of the server still reads as just now.
  if (ago > const Duration(minutes: -2) && ago < const Duration(hours: 3)) {
    if (ago < const Duration(minutes: 1)) return l10n.callsTimeJustNow;
    if (ago < const Duration(hours: 1)) {
      return l10n.callsTimeMinutesAgo(ago.inMinutes);
    }
    return l10n.callsTimeHoursAgo(ago.inHours);
  }
  final time = DateFormat.jm(locale).format(local);
  final day = DateTime.utc(local.year, local.month, local.day);
  final today = DateTime.utc(current.year, current.month, current.day);
  final days = today.difference(day).inDays;
  if (days == 0) return l10n.callsTimeToday(time);
  if (days == 1) return l10n.callsTimeYesterday(time);
  if (local.year == current.year) return DateFormat.MMMd(locale).format(local);
  return DateFormat.yMMMd(locale).format(local);
}

/// A talk time: "45s", "2m 15s" or "1h 5m".
String ratingDurationLabel(int seconds) {
  final l10n = appText;
  final safe = seconds < 0 ? 0 : seconds;
  if (safe < 60) return l10n.callsDurationSeconds(safe);
  if (safe < 3600) return l10n.callsDurationMinutes(safe ~/ 60, safe % 60);
  return l10n.callsDurationHours(safe ~/ 3600, (safe % 3600) ~/ 60);
}
