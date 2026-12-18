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

/// 解析任务显示名；`cliHelp` 为空时回退 `taskKey`。
String activityResolvedJobName(JobMetadataDto job) {
  final name = job.cliHelp.trim();
  return name.isEmpty ? job.taskKey : name;
}

enum ActivitySimpleCronKind { everyMinutes, everyHours, hourlyAt, dailyAt, weeklyAt }

typedef ActivityParsedCron = ({
  ActivitySimpleCronKind kind,
  int? minutes,
  int? hours,
  int? minute,
  int? hour,
  int? weekday,
});

/// 解析常见 5 段 cron 表达式为结构化字段；不支持的复杂表达式返回 `null`。
ActivityParsedCron? activityParseSimpleCron(String cronExpr) {
  final parts = cronExpr.trim().split(RegExp(r'\s+'));
  if (parts.length != 5) return null;

  final minute = parts[0];
  final hour = parts[1];
  final dayOfMonth = parts[2];
  final month = parts[3];
  final dayOfWeek = parts[4];
  if (dayOfMonth != '*' || month != '*') return null;

  if (dayOfWeek == '*') {
    final everyMinutes = _parseStep(minute, min: 1, max: 59);
    if (everyMinutes != null && hour == '*') {
      return (
        kind: ActivitySimpleCronKind.everyMinutes,
        minutes: everyMinutes,
        hours: null,
        minute: null,
        hour: null,
        weekday: null,
      );
    }

    final minuteVal = _parseIntInRange(minute, 0, 59);
    final everyHours = _parseStep(hour, min: 1, max: 23);
    if (minuteVal == 0 && everyHours != null) {
      return (
        kind: ActivitySimpleCronKind.everyHours,
        minutes: null,
        hours: everyHours,
        minute: 0,
        hour: null,
        weekday: null,
      );
    }

    if (minuteVal != null && hour == '*') {
      return (
        kind: ActivitySimpleCronKind.hourlyAt,
        minutes: null,
        hours: null,
        minute: minuteVal,
        hour: null,
        weekday: null,
      );
    }

    final hourVal = _parseIntInRange(hour, 0, 23);
    if (minuteVal != null && hourVal != null) {
      return (
        kind: ActivitySimpleCronKind.dailyAt,
        minutes: null,
        hours: null,
        minute: minuteVal,
        hour: hourVal,
        weekday: null,
      );
    }
    return null;
  }

  final minuteVal = _parseIntInRange(minute, 0, 59);
  final hourVal = _parseIntInRange(hour, 0, 23);
  final weekdayVal = _parseIntInRange(dayOfWeek, 0, 7);
  if (minuteVal != null && hourVal != null && weekdayVal != null) {
    return (
      kind: ActivitySimpleCronKind.weeklyAt,
      minutes: null,
      hours: null,
      minute: minuteVal,
      hour: hourVal,
      weekday: weekdayVal % 7,
    );
  }
  return null;
}

/// 将常见 5 段 cron 表达式转成自然语言调度描述；空串视为手动任务，复杂表达式原样保留。
String activityHumanizeCron(String cronExpr, AppLocalizations l10n) {
  final trimmed = cronExpr.trim();
  if (trimmed.isEmpty) return l10n.activityJobManualTask;

  final parsed = activityParseSimpleCron(trimmed);
  if (parsed == null) return trimmed;
  return switch (parsed.kind) {
    ActivitySimpleCronKind.everyMinutes => l10n.activityCronEveryMinutes(
      parsed.minutes!,
    ),
    ActivitySimpleCronKind.everyHours => l10n.activityCronEveryHours(
      parsed.hours!,
    ),
    ActivitySimpleCronKind.hourlyAt => l10n.activityCronHourlyAt(
      activityTwoDigits(parsed.minute!),
    ),
    ActivitySimpleCronKind.dailyAt => l10n.activityCronDailyAt(
      '${activityTwoDigits(parsed.hour!)}:${activityTwoDigits(parsed.minute!)}',
    ),
    ActivitySimpleCronKind.weeklyAt => l10n.activityCronWeeklyAt(
      activityWeekdayLabel(parsed.weekday!, l10n),
      '${activityTwoDigits(parsed.hour!)}:${activityTwoDigits(parsed.minute!)}',
    ),
  };
}

/// 仅显示本地 `HH:mm`，适用于已经按日分组的历史时间线。
String? activityFormatClockTime(DateTime? value) {
  if (value == null) return null;
  final local = value.toLocal();
  return '${activityTwoDigits(local.hour)}:${activityTwoDigits(local.minute)}';
}

/// 当天显示 `HH:mm`，跨天显示 `MM/dd HH:mm`。
String? activityFormatCompactTime(DateTime? value, {DateTime? now}) {
  if (value == null) return null;
  final local = value.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  if (local.year == reference.year &&
      local.month == reference.month &&
      local.day == reference.day) {
    return '${activityTwoDigits(local.hour)}:${activityTwoDigits(local.minute)}';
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
      activityTwoDigits(seconds),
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

String activityTwoDigits(int value) => value.toString().padLeft(2, '0');

String activityWeekdayLabel(int weekdayIndex, AppLocalizations l10n) {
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
