import 'package:flutter/foundation.dart';

/// 搜索页的 family 身份，以完整路由 location 隔离不同查询页的状态与在途流。
@immutable
class CatalogSearchScope {
  const CatalogSearchScope(this.key);

  final String key;

  @override
  bool operator ==(Object other) =>
      other is CatalogSearchScope && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
