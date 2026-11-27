import 'package:flutter/foundation.dart';

/// 以完整路由 location 区分图搜页面实例。
@immutable
class ImageSearchScope {
  const ImageSearchScope(this.key);

  final String key;

  @override
  bool operator ==(Object other) =>
      other is ImageSearchScope && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
