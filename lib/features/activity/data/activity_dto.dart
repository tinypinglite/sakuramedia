import 'dart:convert';

import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

class ActivityBootstrapDto {
  const ActivityBootstrapDto({
    required this.notifications,
    required this.unreadCount,
    required this.activeTaskRuns,
    required this.taskRuns,
  });

  final PaginatedResponseDto<ActivityNotificationDto> notifications;
  final int unreadCount;
  final List<TaskRunDto> activeTaskRuns;
  final PaginatedResponseDto<TaskRunDto> taskRuns;

  factory ActivityBootstrapDto.fromJson(Map<String, dynamic> json) {
    return ActivityBootstrapDto(
      notifications: PaginatedResponseDto<ActivityNotificationDto>.fromJson(
        asMap(json['notifications']),
        ActivityNotificationDto.fromJson,
      ),
      unreadCount: asInt(json['unread_count']),
      activeTaskRuns: asObjectList(
        json['active_task_runs'],
        TaskRunDto.fromJson,
      ),
      taskRuns: PaginatedResponseDto<TaskRunDto>.fromJson(
        asMap(json['task_runs']),
        TaskRunDto.fromJson,
      ),
    );
  }
}

class ActivityNotificationDto {
  const ActivityNotificationDto({
    required this.id,
    required this.category,
    required this.title,
    required this.content,
    required this.eventType,
    required this.dedupeKey,
    required this.resourceType,
    required this.resourceId,
    required this.isRead,
    required this.createdAt,
    required this.updatedAt,
    required this.relatedTaskRunId,
    required this.relatedResourceType,
    required this.relatedResourceId,
  });

  final int id;
  final String category;
  final String title;
  final String content;
  final String? eventType;
  final String? dedupeKey;
  final String? resourceType;
  final int? resourceId;
  final bool isRead;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? relatedTaskRunId;
  final String? relatedResourceType;
  final int? relatedResourceId;

  ActivityNotificationDto copyWith({bool? isRead}) {
    return ActivityNotificationDto(
      id: id,
      category: category,
      title: title,
      content: content,
      eventType: eventType,
      dedupeKey: dedupeKey,
      resourceType: resourceType,
      resourceId: resourceId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      updatedAt: updatedAt,
      relatedTaskRunId: relatedTaskRunId,
      relatedResourceType: relatedResourceType,
      relatedResourceId: relatedResourceId,
    );
  }

  factory ActivityNotificationDto.fromJson(Map<String, dynamic> json) {
    return ActivityNotificationDto(
      id: asInt(json['id']),
      category: json['category'] as String? ?? '',
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      eventType: json['event_type'] as String?,
      dedupeKey: json['dedupe_key'] as String?,
      resourceType: json['resource_type'] as String?,
      resourceId: asIntOrNull(json['resource_id']),
      isRead: json['is_read'] as bool? ?? false,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
      relatedTaskRunId: asIntOrNull(json['related_task_run_id']),
      relatedResourceType: json['related_resource_type'] as String?,
      relatedResourceId: asIntOrNull(json['related_resource_id']),
    );
  }

  /// 值相等：轮询/已读回写用它判断是否实质变化，未变则跳过写回，
  /// 避免定时 tick 凭空重建订阅者。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ActivityNotificationDto &&
        other.id == id &&
        other.category == category &&
        other.title == title &&
        other.content == content &&
        other.eventType == eventType &&
        other.dedupeKey == dedupeKey &&
        other.resourceType == resourceType &&
        other.resourceId == resourceId &&
        other.isRead == isRead &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.relatedTaskRunId == relatedTaskRunId &&
        other.relatedResourceType == relatedResourceType &&
        other.relatedResourceId == relatedResourceId;
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    title,
    content,
    eventType,
    dedupeKey,
    resourceType,
    resourceId,
    isRead,
    createdAt,
    updatedAt,
    relatedTaskRunId,
    relatedResourceType,
    relatedResourceId,
  );
}

/// 批量设置已读状态接口的返回体。
///
/// 后端 `PATCH /system/notifications`（`ids` 或 `all` 指定目标）
/// 返回 `{ updated_count, unread_count }`，前端直接拿 [unreadCount] 刷新角标。
class NotificationReadResultDto {
  const NotificationReadResultDto({
    required this.updatedCount,
    required this.unreadCount,
  });

  final int updatedCount;
  final int unreadCount;

  factory NotificationReadResultDto.fromJson(Map<String, dynamic> json) {
    return NotificationReadResultDto(
      updatedCount: asInt(json['updated_count']),
      unreadCount: asInt(json['unread_count']),
    );
  }
}

class JobMetadataDto {
  const JobMetadataDto({
    required this.taskKey,
    this.pluginId,
    required this.logName,
    required this.cliName,
    required this.cliHelp,
    required this.cronSetting,
    required this.cronExpr,
    required this.manualTriggerAllowed,
    this.disabledReason,
    required this.paramsSchema,
    required this.lastTaskRun,
  });

  final String taskKey;
  final String? pluginId;
  final String logName;
  final String cliName;
  final String cliHelp;
  final String cronSetting;
  final String cronExpr;
  final bool manualTriggerAllowed;
  final String? disabledReason;
  final Map<String, dynamic>? paramsSchema;
  final TaskRunDto? lastTaskRun;

  /// 配置了定时表达式即为自动任务（会被调度器按计划触发）。
  bool get isScheduled => cronExpr.trim().isNotEmpty;

  /// 最近一次运行失败，或完成带警告。
  bool get needsAttention => lastTaskRun?.needsAttention ?? false;

  factory JobMetadataDto.fromJson(Map<String, dynamic> json) {
    return JobMetadataDto(
      taskKey: json['task_key'] as String? ?? '',
      pluginId: json['plugin_id'] as String?,
      logName: json['log_name'] as String? ?? '',
      cliName: json['cli_name'] as String? ?? '',
      cliHelp: json['cli_help'] as String? ?? '',
      cronSetting: json['cron_setting'] as String? ?? '',
      cronExpr: json['cron_expr'] as String? ?? '',
      manualTriggerAllowed: json['manual_trigger_allowed'] as bool? ?? false,
      disabledReason: json['disabled_reason'] as String?,
      paramsSchema: asMapOrNull(json['params_schema']),
      lastTaskRun: asObjectOrNull(json['last_task_run'], TaskRunDto.fromJson),
    );
  }
}

class ManualJobTriggerResponseDto {
  const ManualJobTriggerResponseDto({
    required this.taskRunId,
    required this.taskKey,
    required this.state,
  });

  final int taskRunId;
  final String taskKey;
  final String state;

  factory ManualJobTriggerResponseDto.fromJson(Map<String, dynamic> json) {
    return ManualJobTriggerResponseDto(
      taskRunId: asInt(json['task_run_id']),
      taskKey: json['task_key'] as String? ?? '',
      state: json['state'] as String? ?? '',
    );
  }
}

class TaskRunDto {
  const TaskRunDto({
    required this.id,
    required this.taskKey,
    required this.taskName,
    required this.triggerType,
    required this.state,
    required this.progressCurrent,
    required this.progressTotal,
    required this.progressText,
    required this.resultText,
    required this.resultSummary,
    required this.errorMessage,
    required this.startedAt,
    required this.finishedAt,
    required this.createdAt,
    required this.updatedAt,
    this.hasWarning = false,
  });

  final int id;
  final String taskKey;
  final String taskName;
  final String triggerType;
  final String state;
  final int? progressCurrent;
  final int? progressTotal;
  final String? progressText;
  final String? resultText;
  final Map<String, dynamic>? resultSummary;
  final String? errorMessage;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 后端在 `completed` 结果里带警告（如部分文件失败 / 跳过超阈值）时置位。
  /// 旧后端不下发该字段，解析为 `false`。
  final bool hasWarning;

  bool get isActive => state == 'pending' || state == 'running';

  /// 需要用户关注：失败，或完成但带警告。
  bool get needsAttention => state == 'failed' || hasWarning;

  bool get hasDeterminateProgress =>
      progressCurrent != null && progressTotal != null && progressTotal! > 0;

  double? get progressValue {
    if (!hasDeterminateProgress) {
      return null;
    }
    return (progressCurrent! / progressTotal!).clamp(0.0, 1.0);
  }

  /// `library_import` 任务里尚未解决的失败文件数（不含主动跳过项）；其他任务或无明细时为 0。
  ///
  /// 失败项在后端重试成功后会被标记为 `resolved`，任务中心轮询到新 summary 后
  /// 计数自然回落，处理入口随之消失。
  int get unresolvedFailedFileCount => _failedFileItems
      .where((item) => item['kind'] != 'skipped' && item['state'] != 'resolved')
      .length;

  /// `library_import` 任务里被主动跳过的文件数（如文件过小/格式不支持），仅信息展示。
  int get skippedFileCount =>
      _failedFileItems.where((item) => item['kind'] == 'skipped').length;

  /// 媒体迁移任务保存的逐文件结果数量；旧任务没有 `file_details`，返回 0。
  int get mediaTransferFileCount {
    if (taskKey != 'media_storage_transfer') return 0;
    final details = asMapOrNull(resultSummary?['file_details']);
    final count = details?['count'];
    return count is int ? count : 0;
  }

  /// 仅终态且后端保存了逐文件明细时提供查看入口。
  bool get canViewMediaTransferFiles => !isActive && mediaTransferFileCount > 0;

  Iterable<Map<String, dynamic>> get _failedFileItems sync* {
    if (taskKey != 'library_import') return;
    final failedFiles = resultSummary?['failed_files'];
    if (failedFiles is! List) return;
    for (final item in failedFiles) {
      final map = asMapOrNull(item);
      if (map != null) yield map;
    }
  }

  String? displaySummary(AppLocalizations l10n) {
    if (state == 'failed' &&
        errorMessage != null &&
        errorMessage!.trim().isNotEmpty) {
      return errorMessage;
    }
    final mediaTransferSummary = _mediaTransferSummary(l10n);
    if (mediaTransferSummary != null) {
      return mediaTransferSummary;
    }
    final batchOperationSummary = _batchOperationSummary(l10n);
    if (batchOperationSummary != null) {
      return batchOperationSummary;
    }
    if (resultText != null && resultText!.trim().isNotEmpty) {
      return resultText;
    }
    if (progressText != null && progressText!.trim().isNotEmpty) {
      return progressText;
    }
    return null;
  }

  /// `batch_operation` 任务完成后的「成功 X 项 · 失败 Y 项」摘要。
  String? _batchOperationSummary(AppLocalizations l10n) {
    if (taskKey != 'batch_operation' || resultSummary == null) {
      return null;
    }
    final succeeded = resultSummary!['succeeded_count'];
    final failed = resultSummary!['failed_count'];
    if (succeeded is! int || failed is! int) {
      return null;
    }
    final fragments = <String>[
      if (succeeded > 0) l10n.activitySummarySucceeded(succeeded),
      if (failed > 0) l10n.activitySummaryFailed(failed),
    ];
    return fragments.isEmpty ? null : fragments.join(' · ');
  }

  String? _mediaTransferSummary(AppLocalizations l10n) {
    if (taskKey != 'media_storage_transfer' || resultSummary == null) {
      return null;
    }
    final summary = resultSummary!;
    final fragments = <String>[];
    void addCount(String key, String Function(int count) label) {
      final value = summary[key];
      if (value is int && value > 0) fragments.add(label(value));
    }

    addCount('transferred_count', l10n.activitySummaryTransferred);
    addCount('skipped_count', l10n.activitySummarySkipped);
    addCount('failed_count', l10n.activitySummaryTransferFailed);
    addCount('cleanup_incomplete_count', l10n.activitySummaryCleanupIncomplete);
    final unexecuted = summary['unexecuted_media_ids'];
    if (unexecuted is List && unexecuted.isNotEmpty) {
      fragments.add(l10n.activitySummaryUnexecuted(unexecuted.length));
    }
    return fragments.isEmpty ? null : fragments.join(' · ');
  }

  factory TaskRunDto.fromJson(Map<String, dynamic> json) {
    return TaskRunDto(
      id: asInt(json['id']),
      taskKey: json['task_key'] as String? ?? '',
      taskName: json['task_name'] as String? ?? '',
      triggerType: json['trigger_type'] as String? ?? '',
      state: json['state'] as String? ?? '',
      progressCurrent: asIntOrNull(json['progress_current']),
      progressTotal: asIntOrNull(json['progress_total']),
      progressText: json['progress_text'] as String?,
      resultText: json['result_text'] as String?,
      resultSummary: asMapOrNull(json['result_summary']),
      errorMessage: json['error_message'] as String?,
      startedAt: asDateTime(json['started_at']),
      finishedAt: asDateTime(json['finished_at']),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
      hasWarning: json['has_warning'] as bool? ?? false,
    );
  }

  /// 值相等：任务中心轮询拿它判断快照是否实质变化，未变则不写回 state，
  /// 避免 3 秒 tick 凭空重建订阅者。必须覆盖全部字段。
  ///
  /// [resultSummary] 只做 JSON 文本比对（同一次快照序列化稳定），避免深比较成本。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TaskRunDto &&
        other.id == id &&
        other.taskKey == taskKey &&
        other.taskName == taskName &&
        other.triggerType == triggerType &&
        other.state == state &&
        other.progressCurrent == progressCurrent &&
        other.progressTotal == progressTotal &&
        other.progressText == progressText &&
        other.resultText == resultText &&
        _jsonMapsEqual(other.resultSummary, resultSummary) &&
        other.errorMessage == errorMessage &&
        other.startedAt == startedAt &&
        other.finishedAt == finishedAt &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.hasWarning == hasWarning;
  }

  @override
  int get hashCode => Object.hash(
    id,
    taskKey,
    state,
    progressCurrent,
    progressTotal,
    progressText,
    resultText,
    errorMessage,
    startedAt,
    finishedAt,
    createdAt,
    updatedAt,
    hasWarning,
  );
}

bool _jsonMapsEqual(Map<String, dynamic>? a, Map<String, dynamic>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  return jsonEncode(a) == jsonEncode(b);
}
