import 'package:flutter/painting.dart';

import 'plural_rules.dart';

/// A catalogue value: a plain string, or a map of CLDR plural categories.
typedef MessageValue = Object;

/// Translates the `{"t": "<key>"}` parameter form.
typedef KeyTranslator = String Function(String key);

final _placeholder = RegExp(r'\{([A-Za-z_][A-Za-z0-9_]*)\}');

/// Whether [value] is a well-formed catalogue value: a string, or a map of
/// string forms that includes `other`.
bool isValidMessageValue(Object? value) {
  if (value is String) return true;
  if (value is Map) {
    return value[PluralCategory.other] is String &&
        value.values.every((form) => form is String);
  }
  return false;
}

/// Picks the text to format from [value]. Plural values select their form
/// with `params['count']`; a missing or unreadable count uses `other`.
String? selectForm(
  MessageValue value,
  Map<String, Object?>? params,
  PluralRule rule,
) {
  if (value is String) return value;
  if (value is! Map) return null;
  final count = _asNumber(params?['count']);
  final category = count == null ? PluralCategory.other : rule.select(count);
  final form = value[category] ?? value[PluralCategory.other];
  return form is String ? form : null;
}

/// Replaces `{name}` placeholders in [template]. A placeholder with no value
/// is left as written so a missing parameter is visible, never silent.
String interpolate(
  String template,
  Map<String, Object?>? params, {
  KeyTranslator? translate,
}) {
  if (params == null || params.isEmpty || !template.contains('{')) {
    return template;
  }
  return template.replaceAllMapped(_placeholder, (match) {
    final name = match.group(1)!;
    if (!params.containsKey(name)) return match.group(0)!;
    return paramText(params[name], translate: translate) ?? match.group(0)!;
  });
}

/// The text for one parameter value: strings as they are, numbers without
/// grouping (Latin digits), and `{"t": "key"}` translated.
String? paramText(Object? value, {KeyTranslator? translate}) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is num) return _plainNumber(value);
  if (value is Map && value['t'] is String && translate != null) {
    return translate(value['t'] as String);
  }
  return value.toString();
}

/// Like [interpolate], but the placeholders named in [spans] are replaced by
/// the given inline spans (for links and bold text). Other placeholders are
/// filled from [params].
TextSpan interpolateSpans(
  String template,
  Map<String, InlineSpan> spans,
  Map<String, Object?>? params, {
  KeyTranslator? translate,
}) {
  final children = <InlineSpan>[];
  var cursor = 0;
  void addText(String text) {
    if (text.isNotEmpty) children.add(TextSpan(text: text));
  }

  for (final match in _placeholder.allMatches(template)) {
    addText(
      interpolate(
        template.substring(cursor, match.start),
        params,
        translate: translate,
      ),
    );
    final name = match.group(1)!;
    final span = spans[name];
    if (span != null) {
      children.add(span);
    } else {
      addText(interpolate(match.group(0)!, params, translate: translate));
    }
    cursor = match.end;
  }
  addText(
    interpolate(template.substring(cursor), params, translate: translate),
  );
  return TextSpan(children: children);
}

num? _asNumber(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim());
  return null;
}

String _plainNumber(num value) {
  if (value is int || value == value.truncateToDouble()) {
    return value.truncate().toString();
  }
  return value.toString();
}
