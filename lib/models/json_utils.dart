/// Helpers for parsing JSON returned by the CareerMate backend.
/// Callable results arrive as `Map<Object?, Object?>`, so values are read defensively.
library;

Map<String, dynamic> asJsonMap(Object? value) {
  if (value is Map) {
    return value.map((key, v) => MapEntry(key.toString(), v));
  }
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asJsonList(Object? value) {
  if (value is List) return value.map(asJsonMap).toList();
  return const [];
}

List<String> asStringList(Object? value) {
  if (value is List) {
    return value.whereType<Object>().map((e) => e.toString()).toList();
  }
  return const [];
}

String asString(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

double asDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

double? asNullableDouble(Object? value) =>
    value is num ? value.toDouble() : null;

DateTime? asDate(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;
