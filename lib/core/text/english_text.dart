import 'package:flutter/painting.dart';
import 'package:intl/intl.dart';

import 'english.g.dart';
import 'message_format.dart';
import 'plural_rules.dart';

/// The application's fixed English copy. No account or device language state.
class EnglishText {
  const EnglishText._();
  static const instance = EnglishText._();
  String get code => 'en';
  bool get isEnglish => true;
  bool get isRtl => false;

  String number(num value, {bool grouping = true}) {
    final formatter = NumberFormat.decimalPattern('en_IN');
    if (!grouping) formatter.turnOffGrouping();
    return formatter.format(value);
  }

  bool has(String key) => fallbackEnMessages.containsKey(key);

  String t(String key, [Map<String, Object?>? params]) {
    final value = fallbackEnMessages[key];
    if (value == null) return key;
    final selected = selectForm(value, params, PluralRule.oneI1V0);
    if (selected == null) return key;
    return interpolate(selected, params, translate: (key) => t(key));
  }

  TextSpan spans(
    String key,
    Map<String, InlineSpan> spans, [
    Map<String, Object?>? params,
  ]) {
    final value = fallbackEnMessages[key];
    final selected = value == null
        ? null
        : selectForm(value, params, PluralRule.oneI1V0);
    return interpolateSpans(
      selected ?? key,
      spans,
      params,
      translate: (key) => t(key),
    );
  }
}
