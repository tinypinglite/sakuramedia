import 'package:flutter/foundation.dart';

/// 诊断项属于哪个组件类别。决定用哪套 hint 文案、走哪个探针。
enum DiagnosticItemKind { mediaLibrary, metadataSource, indexer, joyTag }

/// 单项诊断项当前的运行时状态。
///
/// - [disabled]: 对应功能未启用，不跑探测。
/// - [notTested]: 从未跑过（默认态、页面刚打开）。
/// - [probing]: 正在检测。
/// - [healthy]: 检测通过。
/// - [warning]: 业务上通过但带告警（例如硬链接不支持、索引器未在线校验）。
/// - [unhealthy]: 检测失败或抛异常。
/// - [blocked]: 前置依赖没通过（例如媒体库空 → 索引器无法测），不跑请求直接标灰。
enum DiagnosticItemStatus {
  disabled,
  notTested,
  probing,
  healthy,
  warning,
  unhealthy,
  blocked,
}

/// 一组状态的汇总规则，[DiagnosticCategoryState.aggregate] 和
/// [SystemDiagnosticsState.overallStatus] 共用同一份优先级：
/// 有任意 unhealthy → unhealthy；否则有 warning → warning；否则有 probing →
/// probing；否则全 healthy（不含 blocked）→ healthy；全 blocked（不含
/// healthy）→ blocked；healthy 与 blocked 混合（半通半挡）→ warning；
/// 全部为 disabled → disabled；其他（含 notTested、空列表）→ notTested。
DiagnosticItemStatus mergeDiagnosticStatuses(
  Iterable<DiagnosticItemStatus> statuses,
) {
  var hasDisabled = false;
  var hasOther = false;
  var hasWarning = false;
  var hasProbing = false;
  var hasHealthy = false;
  var hasBlocked = false;
  for (final status in statuses) {
    if (status != DiagnosticItemStatus.disabled) hasOther = true;
    switch (status) {
      case DiagnosticItemStatus.disabled:
        hasDisabled = true;
      case DiagnosticItemStatus.unhealthy:
        return DiagnosticItemStatus.unhealthy;
      case DiagnosticItemStatus.warning:
        hasWarning = true;
      case DiagnosticItemStatus.probing:
        hasProbing = true;
      case DiagnosticItemStatus.healthy:
        hasHealthy = true;
      case DiagnosticItemStatus.blocked:
        hasBlocked = true;
      case DiagnosticItemStatus.notTested:
        break;
    }
  }
  if (hasDisabled && !hasOther) return DiagnosticItemStatus.disabled;
  if (hasWarning) return DiagnosticItemStatus.warning;
  if (hasProbing) return DiagnosticItemStatus.probing;
  if (hasHealthy && !hasBlocked) return DiagnosticItemStatus.healthy;
  if (hasBlocked && !hasHealthy) return DiagnosticItemStatus.blocked;
  if (hasHealthy && hasBlocked) return DiagnosticItemStatus.warning;
  return DiagnosticItemStatus.notTested;
}

/// 一个失败诊断项的「去修复」跳转目标。
///
/// 目前只描述配置页某个分类，用 [configurationTabKey] 保存分类的稳定 key。
@immutable
class DiagnosticFixTarget {
  const DiagnosticFixTarget.configurationTabKey(this.configurationTabKey);

  final String configurationTabKey;

  @override
  bool operator ==(Object other) {
    return other is DiagnosticFixTarget &&
        other.configurationTabKey == configurationTabKey;
  }

  @override
  int get hashCode => configurationTabKey.hashCode;
}

/// 单个诊断项在 UI 上的一份完整快照。
///
/// 不可变；每次状态推进都产出一份新的 [DiagnosticItemState]。
@immutable
class DiagnosticItemState {
  const DiagnosticItemState({
    required this.kind,
    required this.itemKey,
    required this.displayName,
    required this.status,
    this.elapsedMs,
    this.summary,
    this.cause,
    this.fixHint,
    this.fixTarget,
    this.blockedByLabel,
  });

  final DiagnosticItemKind kind;

  /// 稳定 key，用于 widget key + 测试锚点。
  final String itemKey;

  /// 面向用户展示的行名，例如「下载器 · 家庭 NAS」。
  final String displayName;

  final DiagnosticItemStatus status;

  /// 探针执行耗时（毫秒）。
  final int? elapsedMs;

  /// 状态短句。
  final String? summary;

  /// 两段展开：哪坏了。
  final String? cause;

  /// 两段展开：怎么改。
  final String? fixHint;

  final DiagnosticFixTarget? fixTarget;

  /// blocked 态下用来告诉用户「被谁挡住」，例如 "媒体库"。
  final String? blockedByLabel;

  factory DiagnosticItemState.notTested({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.notTested,
    );
  }

  factory DiagnosticItemState.probing({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.probing,
    );
  }

  /// 对应功能未启用，不跑探测。
  factory DiagnosticItemState.disabled({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    String? summary,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.disabled,
      summary: summary,
    );
  }

  factory DiagnosticItemState.healthy({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    int? elapsedMs,
    String? summary,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.healthy,
      elapsedMs: elapsedMs,
      summary: summary,
    );
  }

  factory DiagnosticItemState.warning({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    int? elapsedMs,
    String? summary,
    String? cause,
    String? fixHint,
    DiagnosticFixTarget? fixTarget,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.warning,
      elapsedMs: elapsedMs,
      summary: summary,
      cause: cause,
      fixHint: fixHint,
      fixTarget: fixTarget,
    );
  }

  factory DiagnosticItemState.unhealthy({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    int? elapsedMs,
    String? summary,
    required String cause,
    required String fixHint,
    DiagnosticFixTarget? fixTarget,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.unhealthy,
      elapsedMs: elapsedMs,
      summary: summary,
      cause: cause,
      fixHint: fixHint,
      fixTarget: fixTarget,
    );
  }

  /// 前置依赖未通过；`blockedByLabel` 必填，让 UI 能说清「被谁挡住」。
  factory DiagnosticItemState.blocked({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    required String blockedByLabel,
    required String summary,
  }) {
    assert(
      blockedByLabel.isNotEmpty,
      'blocked 态必须给出 blockedByLabel，否则用户看不到「被谁挡住」',
    );
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: DiagnosticItemStatus.blocked,
      blockedByLabel: blockedByLabel,
      summary: summary,
    );
  }

  DiagnosticItemState copyWith({
    DiagnosticItemStatus? status,
    String? summary,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: status ?? this.status,
      elapsedMs: elapsedMs,
      summary: summary ?? this.summary,
      cause: cause,
      fixHint: fixHint,
      fixTarget: fixTarget,
      blockedByLabel: blockedByLabel,
    );
  }
}
