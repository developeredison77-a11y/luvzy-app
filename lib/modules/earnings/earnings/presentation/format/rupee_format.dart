import 'package:intl/intl.dart' show NumberFormat;

import '../../../../../core/text/formats.dart';

/// The server's rupee amount ("1240.50", 12.5 or paise-free number) in the
/// page's language: whole rupees without decimals, otherwise two decimals.
/// "—" when the server has no figure. Display only; the server computes
/// every amount.
String formatRupees(String localeName, Object? value) {
  final amount = value is num ? value.toDouble() : _parse(value);
  if (amount == null) return '—';
  final decimals = amount == amount.roundToDouble() ? 0 : 2;
  for (final locale in [
    localeName == 'en' ? 'en_IN' : localeName.replaceAll('-', '_'),
    'en_IN',
  ]) {
    try {
      return cachedNumberFormat(
        'inr|$decimals',
        locale,
        () => NumberFormat.currency(
          locale: locale,
          name: 'INR',
          symbol: '₹',
          decimalDigits: decimals,
        ),
      ).format(amount);
    } on Object {
      continue;
    }
  }
  return '₹$amount';
}

double? _parse(Object? value) =>
    value == null ? null : double.tryParse('$value');

/// A short axis label for a chart bar ("1.5K").
String formatCompact(String localeName, double value) {
  try {
    final locale = localeName == 'en'
        ? 'en_IN'
        : localeName.replaceAll('-', '_');
    return cachedNumberFormat(
      'compact',
      locale,
      () => NumberFormat.compact(locale: locale),
    ).format(value.round());
  } on Object {
    return '${value.round()}';
  }
}

/// A calendar date in the page's language.
String formatDay(String localeName, DateTime value) =>
    yMMMdFormat(localeName).format(value.toLocal());

/// A chart day ("14 Nov") in the page's language.
String formatChartDay(String localeName, DateTime value) =>
    mmmdFormat(localeName).format(value);
