import 'package:intl/intl.dart' show NumberFormat;

import '../../../../../core/text/formats.dart';

/// Rupees from the server's paise, in the page's language: whole rupees
/// without decimals, otherwise two decimals (₹20, ₹49.50). Display only;
/// the server decides every amount.
String formatMoneyMinor(String localeName, int minor, String currency) {
  final symbol = currency == 'INR' ? '₹' : '$currency ';
  final decimals = minor % 100 == 0 ? 0 : 2;
  final value = minor / 100;
  for (final locale in [_numberLocale(localeName), 'en_IN']) {
    try {
      return cachedNumberFormat(
        'currency|$currency|$symbol|$decimals',
        locale,
        () => NumberFormat.currency(
          locale: locale,
          name: currency,
          symbol: symbol,
          decimalDigits: decimals,
        ),
      ).format(value);
    } on Object {
      continue;
    }
  }
  return '$symbol$value';
}

/// A coin count with digit grouping for the page's language.
String formatCoins(String localeName, int coins) {
  try {
    final locale = _numberLocale(localeName);
    return cachedNumberFormat(
      'decimal',
      locale,
      () => NumberFormat.decimalPattern(locale),
    ).format(coins);
  } on Object {
    return '$coins';
  }
}

String _numberLocale(String localeName) =>
    localeName == 'en' ? 'en_IN' : localeName.replaceAll('-', '_');

/// A date and time in the page's language.
String formatWhen(String localeName, DateTime value) =>
    yMMMdJmFormat(localeName).format(value.toLocal());
