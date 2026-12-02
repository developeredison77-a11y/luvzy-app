import 'english_text.dart';

const _months = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];

/// "19 Nov · 4:05 PM" in local time.
String shortDateTime(DateTime value) {
  final at = value.toLocal();
  final l10n = EnglishText.instance;
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  return l10n.t('calls.when.format', {
    'day': at.day,
    'month': l10n.t('common.month_short.${_months[at.month - 1]}'),
    'hour': hour,
    'minute': at.minute.toString().padLeft(2, '0'),
    'period': l10n.t(at.hour < 12 ? 'common.time.am' : 'common.time.pm'),
  });
}

/// "Just now", "5m ago", "3h ago" or "2d ago"; empty when unknown.
String timeAgo(DateTime? value, {DateTime? now}) {
  if (value == null) return '';
  final l10n = EnglishText.instance;
  final diff = (now ?? DateTime.now()).difference(value);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) {
    return l10n.t('stories.viewer.minutes_ago', {'minutes': diff.inMinutes});
  }
  if (diff.inHours < 24) {
    return l10n.t('stories.viewer.hours_ago', {'hours': diff.inHours});
  }
  return l10n.t('stories.viewer.days_ago', {'days': diff.inDays});
}
