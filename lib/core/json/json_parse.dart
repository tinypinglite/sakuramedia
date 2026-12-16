/// 统一的 JSON 字段解析助手。
///
/// 后端字段类型偶有漂移（数字以字符串下发、空串当 null 等），集中做宽松解析。
library;

/// 宽松转 `int`：接受 `int` / `num` / 数字字符串；无法解析时返回 [fallback]（默认 0）。
int asInt(dynamic value, {int fallback = 0}) => asIntOrNull(value) ?? fallback;

/// 宽松转 `int?`：接受 `int` / `num` / 数字字符串；无法解析时返回 `null`。
int? asIntOrNull(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

/// 宽松转 `double?`：接受 `int` / `num` / 数字字符串；无法解析时返回 `null`。
double? asDoubleOrNull(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}

/// 宽松转 `bool`：非 bool 返回 `false`。
bool asBool(dynamic value) => value is bool ? value : false;

/// 宽松转 `bool?`：非 bool 返回 `null`。
bool? asBoolOrNull(dynamic value) => value is bool ? value : null;

/// 解析 ISO-8601 时间字符串；非字符串或 trim 后为空时返回 `null`。
DateTime? asDateTime(dynamic value) {
  if (value is! String || value.trim().isEmpty) {
    return null;
  }
  return DateTime.tryParse(value);
}

/// 取字符串；非字符串返回 `null`。
///
/// [trim] 为 `true` 时先 trim，trim 后为空字符串也返回 `null`。
String? asStringOrNull(dynamic value, {bool trim = false}) {
  if (value is! String) {
    return null;
  }
  if (!trim) {
    return value;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// 宽松转 `Map<String, dynamic>?`：非 Map 返回 `null`；键统一转为字符串。
Map<String, dynamic>? asMapOrNull(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((dynamic key, dynamic v) => MapEntry(key.toString(), v));
  }
  return null;
}

/// 同 [asMapOrNull]，但非 Map 时返回空 Map（用于「必有对象」字段的兜底）。
Map<String, dynamic> asMap(dynamic value) =>
    asMapOrNull(value) ?? <String, dynamic>{};

/// 解析对象数组；非 List 返回空列表，非 Map 元素跳过。
List<T> asObjectList<T>(
  dynamic value,
  T Function(Map<String, dynamic> json) fromJson,
) {
  if (value is! List) {
    return <T>[];
  }
  final result = <T>[];
  for (final item in value) {
    final map = asMapOrNull(item);
    if (map != null) {
      result.add(fromJson(map));
    }
  }
  return result;
}

/// 解析可空对象；非 Map 返回 null。
T? asObjectOrNull<T>(
  dynamic value,
  T Function(Map<String, dynamic> json) fromJson,
) {
  final map = asMapOrNull(value);
  return map == null ? null : fromJson(map);
}

/// 解析必有对象；非 Map 视为空对象。
T asObject<T>(dynamic value, T Function(Map<String, dynamic> json) fromJson) =>
    fromJson(asMap(value));

/// 宽松转 `List<int>`：非 List 返回空列表；只保留可转成整数的项。
List<int> asIntList(dynamic value) {
  if (value is! List) {
    return const <int>[];
  }
  return <int>[for (final item in value) ?asIntOrNull(item)];
}

/// 宽松转 `List<String>`：非 List 返回空列表；只保留可转成字符串的项。
///
/// [trim] 为 `true` 时逐项 trim，trim 后为空字符串的项会被丢弃。
List<String> asStringList(dynamic value, {bool trim = false}) {
  if (value is! List) {
    return const <String>[];
  }
  return <String>[
    for (final item in value)
      if (asStringOrNull(item, trim: trim) case final text?) text,
  ];
}

/// 宽松转 `Map<String, String>`：非 Map 返回空 Map；只保留键值都是非空字符串的项。
///
/// [trim] 为 `true` 时逐项 trim，trim 后为空的项会被丢弃。
Map<String, String> asStringMap(dynamic value, {bool trim = false}) {
  final map = asMapOrNull(value);
  if (map == null) {
    return const <String, String>{};
  }
  final result = <String, String>{};
  for (final entry in map.entries) {
    final key = asStringOrNull(entry.key, trim: trim);
    final text = asStringOrNull(entry.value, trim: trim);
    if (key != null && text != null) {
      result[key] = text;
    }
  }
  return result;
}
