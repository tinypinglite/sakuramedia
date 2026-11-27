import 'package:flutter/foundation.dart';

/// 演员列表页的 family 身份，隔离桌面与移动各自的筛选、分页状态。
@immutable
class ActorSummaryScope {
  const ActorSummaryScope._(this._key);

  const ActorSummaryScope.desktop() : this._('desktop:actors:list');
  const ActorSummaryScope.mobile() : this._('mobile:actors:list');

  final String _key;

  @override
  bool operator ==(Object other) =>
      other is ActorSummaryScope && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}
