import 'package:flutter/foundation.dart';

enum FilterUpdatePhase { idle, waiting, loading, failed }

/// 服务端筛选结果与当前 UI 筛选条件之间的同步状态。
///
/// 筛选条件始终先写入业务 State；[waiting] 是尾随防抖窗口，[loading] 是实际
/// 请求中。两者期间分页条目仍是上一次成功结果，页面应保留列表；只有实际请求
/// 持续一小段时间后，结果区才需要显示进度反馈。
@immutable
class FilterUpdateState {
  const FilterUpdateState._(this.phase, this.errorMessage);

  const FilterUpdateState.idle() : this._(FilterUpdatePhase.idle, null);

  const FilterUpdateState.waiting() : this._(FilterUpdatePhase.waiting, null);

  const FilterUpdateState.loading() : this._(FilterUpdatePhase.loading, null);

  const FilterUpdateState.failed(String message)
    : this._(FilterUpdatePhase.failed, message);

  final FilterUpdatePhase phase;
  final String? errorMessage;

  bool get isIdle => phase == FilterUpdatePhase.idle;
  bool get isWaiting => phase == FilterUpdatePhase.waiting;
  bool get isLoading => phase == FilterUpdatePhase.loading;
  bool get hasFailed => phase == FilterUpdatePhase.failed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FilterUpdateState &&
          other.phase == phase &&
          other.errorMessage == errorMessage;

  @override
  int get hashCode => Object.hash(phase, errorMessage);
}
