import 'package:flutter/foundation.dart';

/// 榜单页的 family 身份，隔离桌面与移动各自的筛选、分页状态。
@immutable
class RankingSummaryScope {
  const RankingSummaryScope._(this._key);

  const RankingSummaryScope.desktop() : this._('desktop:rankings:list');
  const RankingSummaryScope.mobile() : this._('mobile:rankings:list');

  final String _key;

  bool get isMobile => this == const RankingSummaryScope.mobile();

  @override
  bool operator ==(Object other) =>
      other is RankingSummaryScope && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}
