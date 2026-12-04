import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 按任务标识映射表意图标；插件任务默认回退扩展图标。
IconData activityJobIcon(String taskKey, {bool isPlugin = false}) {
  if (isPlugin) return Icons.extension_outlined;
  return switch (taskKey) {
    'actor_subscription_sync' => Icons.favorite_border_rounded,
    'subscribed_movie_auto_download' => Icons.cloud_download_outlined,
    'download_task_sync' => Icons.sync_rounded,
    'download_task_auto_import' => Icons.drive_file_move_outlined,
    'media_thumbnail_generation' => Icons.photo_library_outlined,
    'image_search_index' => Icons.image_search_outlined,
    'movie_visual_appeal_sync' => Icons.photo_filter_outlined,
    'media_file_scan' => Icons.folder_open_rounded,
    'library_import' => Icons.library_add_outlined,
    'media_storage_transfer' => Icons.swap_horiz_rounded,
    'movie_heat_update' || 'movie_stats_sync' => Icons.trending_up_rounded,
    'daily_recommendations' ||
    'movie_recommendation_refresh' => Icons.auto_awesome_outlined,
    'movie_similarity_recompute' => Icons.hub_outlined,
    'strm_export_sync' => Icons.output_rounded,
    _ => Icons.tune_rounded,
  };
}

/// 将常见 5 段 cron 表达式转成自然语言调度描述；空串视为手动任务，复杂表达式原样保留。
String activityHumanizeCron(String cronExpr, AppLocalizations l10n) {
  final trimmed = cronExpr.trim();
  if (trimmed.isEmpty) return l10n.activityJobManualTask;

  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length != 5) return trimmed;

  final minute = parts[0];
  final hour = parts[1];
  final dayOfMonth = parts[2];
  final month = parts[3];
  final dayOfWeek = parts[4];

  if (dayOfMonth == '*' && month == '*') {
    if (dayOfWeek == '*') {
      final everyMinutes = _parseStep(minute, min: 1, max: 59);
      if (everyMinutes != null && hour == '*') {
        return l10n.activityCronEveryMinutes(everyMinutes);
      }

      final minuteVal = _parseIntInRange(minute, 0, 59);
      final everyHours = _parseStep(hour, min: 1, max: 23);
      if (minuteVal == 0 && everyHours != null) {
        return l10n.activityCronEveryHours(everyHours);
      }

      if (minuteVal != null && hour == '*') {
        return l10n.activityCronHourlyAt(_twoDigits(minuteVal));
      }

      final hourVal = _parseIntInRange(hour, 0, 23);
      if (minuteVal != null && hourVal != null) {
        return l10n.activityCronDailyAt(
          '${_twoDigits(hourVal)}:${_twoDigits(minuteVal)}',
        );
      }
    } else {
      final minuteVal = _parseIntInRange(minute, 0, 59);
      final hourVal = _parseIntInRange(hour, 0, 23);
      final weekdayVal = _parseIntInRange(dayOfWeek, 0, 7);
      if (minuteVal != null && hourVal != null && weekdayVal != null) {
        return l10n.activityCronWeeklyAt(
          _weekdayLabel(weekdayVal % 7, l10n),
          '${_twoDigits(hourVal)}:${_twoDigits(minuteVal)}',
        );
      }
    }
  }

  return trimmed;
}

/// 仅显示本地 `HH:mm`，适用于已经按日分组的历史时间线。
String? activityFormatClockTime(DateTime? value) {
  if (value == null) return null;
  final local = value.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

/// 当天显示 `HH:mm`，跨天显示 `MM/dd HH:mm`。
String? activityFormatCompactTime(DateTime? value, {DateTime? now}) {
  if (value == null) return null;
  final local = value.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  if (local.year == reference.year &&
      local.month == reference.month &&
      local.day == reference.day) {
    return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
  }
  return formatAppDateTimeCompact(local);
}

/// 将起止时间差格式化为可读耗时；时间缺失或倒挂返回 `null`。
String? activityFormatDuration(
  DateTime? startedAt,
  DateTime? finishedAt,
  AppLocalizations l10n,
) {
  if (startedAt == null || finishedAt == null) return null;
  final diff = finishedAt.difference(startedAt);
  if (diff.isNegative) return null;

  final totalSeconds = diff.inSeconds;
  if (totalSeconds < 60) {
    return l10n.activityDurationSeconds(totalSeconds);
  }
  final totalMinutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  if (totalMinutes < 60) {
    return l10n.activityDurationMinutesSeconds(
      totalMinutes,
      _twoDigits(seconds),
    );
  }
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  return l10n.activityDurationHoursMinutes(hours, minutes);
}

/// 历史时间线的日分组标题：「今天 · 2026 年 12 月 3 日」「昨天 · ...」或完整日期。
String activityDateGroupLabel(
  DateTime date,
  AppLocalizations l10n, {
  DateTime? now,
}) {
  final local = date.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(reference.year, reference.month, reference.day);
  final yesterday = today.subtract(const Duration(days: 1));
  final full = l10n.activityDateFull(day.year, day.month, day.day);
  if (day == today) return '${l10n.activityDateToday} · $full';
  if (day == yesterday) return '${l10n.activityDateYesterday} · $full';
  return full;
}

/// 取运行记录用于展示与日分组的主时间戳。
DateTime? activityTaskRunTimestamp(TaskRunDto run) =>
    run.finishedAt ?? run.startedAt ?? run.createdAt;

/// 提取本地自然日键（截断时分秒），用于按日归组。
DateTime? activityDayKey(DateTime? value) {
  if (value == null) return null;
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// 清理进行中任务的进度文案：数值进度已单独展示时，去掉末尾重复的 `(current/total)`。
String activityCleanProgressText(TaskRunDto run) {
  final raw = run.progressText?.trim() ?? '';
  if (raw.isEmpty || !run.hasDeterminateProgress) return raw;
  final counter = '${run.progressCurrent}/${run.progressTotal}';
  final cleaned = raw
      .replaceFirst(RegExp('\\s*[（(]\\s*$counter\\s*[）)]\\s*\$'), '')
      .replaceFirst(RegExp('\\s+$counter\\s*\$'), '')
      .trim();
  return cleaned.isEmpty ? raw : cleaned;
}

int? _parseStep(String field, {required int min, required int max}) {
  if (!field.startsWith('*/')) return null;
  return _parseIntInRange(field.substring(2), min, max);
}

int? _parseIntInRange(String field, int min, int max) {
  final value = int.tryParse(field);
  if (value == null || value < min || value > max) return null;
  return value;
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _weekdayLabel(int weekdayIndex, AppLocalizations l10n) {
  return switch (weekdayIndex) {
    0 => l10n.activityWeekdaySun,
    1 => l10n.activityWeekdayMon,
    2 => l10n.activityWeekdayTue,
    3 => l10n.activityWeekdayWed,
    4 => l10n.activityWeekdayThu,
    5 => l10n.activityWeekdayFri,
    _ => l10n.activityWeekdaySat,
  };
}
