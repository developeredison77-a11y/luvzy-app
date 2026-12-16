import 'package:intl/intl.dart';

final Map<String, DateFormat> _dateFormats = {};
final Map<String, NumberFormat> _numberFormats = {};

/// A [DateFormat] built once per [key] and [locale], so list rows do not
/// re-parse the pattern and re-resolve the locale on every build.
///
/// [DateFormat.add_jm] and friends mutate the instance, so build a combined
/// format fully inside [create] and give it its own [key]; never call
/// `add_*` on the returned (shared) instance.
DateFormat cachedDateFormat(
  String key,
  String locale,
  DateFormat Function() create,
) => _dateFormats.putIfAbsent('$key|$locale', create);

/// A [NumberFormat] built once per [key] and [locale]. Configure any mutable
/// field (such as the fraction digits) inside [create] only. [key] must also
/// carry every argument that changes the result (currency, digits).
NumberFormat cachedNumberFormat(
  String key,
  String locale,
  NumberFormat Function() create,
) => _numberFormats.putIfAbsent('$key|$locale', create);

/// Cached `DateFormat.jm` ("8:45 PM").
DateFormat jmFormat(String locale) =>
    cachedDateFormat('jm', locale, () => DateFormat.jm(locale));

/// Cached `DateFormat.MMMd` ("Dec 5").
DateFormat mmmdFormat(String locale) =>
    cachedDateFormat('MMMd', locale, () => DateFormat.MMMd(locale));

/// Cached `DateFormat.yMMMd` ("Dec 5, 2025").
DateFormat yMMMdFormat(String locale) =>
    cachedDateFormat('yMMMd', locale, () => DateFormat.yMMMd(locale));

/// Cached `DateFormat.yMMMMd` ("December 5, 2025").
DateFormat yMMMMdFormat(String locale) =>
    cachedDateFormat('yMMMMd', locale, () => DateFormat.yMMMMd(locale));

/// Cached `DateFormat.yMMMd(locale).add_jm()`, built once under its own key.
DateFormat yMMMdJmFormat(String locale) => cachedDateFormat(
  'yMMMd+jm',
  locale,
  () => DateFormat.yMMMd(locale).add_jm(),
);

/// Cached `DateFormat.MMMd(locale).add_jm()`, built once under its own key.
DateFormat mmmdJmFormat(String locale) =>
    cachedDateFormat('MMMd+jm', locale, () => DateFormat.MMMd(locale).add_jm());
