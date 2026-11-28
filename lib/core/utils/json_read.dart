/// Small helpers for reading loosely typed API JSON without throwing.
Map<String, Object?> asMap(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : const {};

List<Object?> asList(Object? value) => value is List ? value : const [];

int asInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

int? asIntOrNull(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String asString(Object? value, [String fallback = '']) =>
    value == null ? fallback : '$value';

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  final text = '$value';
  return text.isEmpty ? null : text;
}

bool asBool(Object? value) => value == true || value == 1 || value == '1';

DateTime? asDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
