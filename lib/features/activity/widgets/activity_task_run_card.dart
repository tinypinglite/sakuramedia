import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/activity/widgets/task_run_full_result_section.dart';
import 'package:sakuramedia/features/media/widgets/import_failed_items_dialog.dart';
import 'package:sakuramedia/features/media/widgets/media_transfer_result_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

/// 单条任务运行记录：支持历史时间线分组内嵌行（[embedded]）与独立卡片（单任务历史弹窗）。
class ActivityTaskRunCard extends StatelessWidget {
  const ActivityTaskRunCard({
    super.key,
    required this.taskRun,
    this.highlighted = false,
    this.backgroundColor,
    this.embedded = false,
    this.showFullResult = false,
  });

  final TaskRunDto taskRun;
  final bool highlighted;
  final Color? backgroundColor;
  final bool embedded;
  final bool showFullResult;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final content = _TaskRunRowBody(
      taskRun: taskRun,
      embedded: embedded,
      showFullResult: showFullResult,
    );

    if (embedded) {
      return Container(
        key: Key('activity-task-${taskRun.id}'),
        color: highlighted
            ? colors.selectionSurface.withValues(alpha: 0.45)
            : backgroundColor,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.lg,
          vertical: spacing.md,
        ),
        child: content,
      );
    }

    return AppContentCard(
      key: Key('activity-task-${taskRun.id}'),
      backgroundColor: backgroundColor,
      borderColor: highlighted
          ? Theme.of(context).colorScheme.primary
          : colors.borderSubtle,
      borderRadius: context.appRadius.lgBorder,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: content,
    );
  }
}

class _TaskRunRowBody extends StatelessWidget {
  const _TaskRunRowBody({
    required this.taskRun,
    required this.embedded,
    required this.showFullResult,
  });

  final TaskRunDto taskRun;
  final bool embedded;
  final bool showFullResult;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final timestamp = activityTaskRunTimestamp(taskRun);
    final timeLabel = embedded
        ? activityFormatClockTime(timestamp)
        : activityFormatCompactTime(timestamp);
    final duration = activityFormatDuration(
      taskRun.startedAt,
      taskRun.finishedAt,
      l10n,
    );
    final summaryText = taskRun.isActive
        ? activityCleanProgressText(taskRun)
        : (taskRun.displaySummary(l10n) ?? '').trim();
    final hasFailedFilesAction =
        !taskRun.isActive &&
        (taskRun.unresolvedFailedFileCount > 0 || taskRun.skippedFileCount > 0);
    final hasTransferAction = taskRun.canViewMediaTransferFiles;

    final String? subMetric;
    final TextStyle subMetricStyle;
    if (taskRun.isActive && taskRun.hasDeterminateProgress) {
      final percent = formatAppPercent(taskRun.progressValue!, decimals: 0);
      subMetric =
          '${taskRun.progressCurrent}/${taskRun.progressTotal} · $percent';
      subMetricStyle = context.appText.captionStrong.copyWith(
        color: context.appTextPalette.info,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    } else if (duration != null) {
      subMetric = l10n.activityHistoryDuration(duration);
      subMetricStyle = context.appText.captionMuted.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    } else {
      subMetric = null;
      subMetricStyle = context.appText.captionMuted;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 420;
        final statusBadge = _buildStatusBadge(l10n);

        final titleLine = Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(taskRun.taskName, style: context.appText.bodyMid),
            AppBadge(
              label: activityTriggerTypeLabel(taskRun.triggerType, l10n),
              size: AppBadgeSize.compact,
              tone: AppBadgeTone.neutral,
            ),
            ?statusBadge,
          ],
        );

        final trailingTime = (timeLabel != null || subMetric != null)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (timeLabel != null)
                    Text(
                      timeLabel,
                      style: context.appText.captionMid.copyWith(
                        color: context.appTextPalette.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (subMetric != null) ...[
                    SizedBox(height: spacing.xs / 2),
                    Text(subMetric, style: subMetricStyle),
                  ],
                ],
              )
            : null;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusSquircleIcon(taskRun: taskRun),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleLine,
                  if (showFullResult)
                    TaskRunFullResultSection(taskRun: taskRun)
                  else if (summaryText.isNotEmpty) ...[
                    SizedBox(height: spacing.xs),
                    Text(
                      summaryText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: taskRun.state == 'failed'
                          ? context.appText.captionError
                          : context.appText.caption,
                    ),
                  ],
                  if (taskRun.isActive) ...[
                    SizedBox(height: spacing.sm),
                    // 仅在有确定进度时绘制确定进度条；无确定进度用静态轨道，避免无限动画持续吃 GPU。
                    ClipRRect(
                      borderRadius: context.appRadius.pillBorder,
                      child: taskRun.hasDeterminateProgress
                          ? LinearProgressIndicator(
                              minHeight: context
                                  .appComponentTokens
                                  .downloadTaskProgressHeight,
                              value: taskRun.progressValue,
                              backgroundColor: colors.surfaceMuted,
                            )
                          : Container(
                              height: context
                                  .appComponentTokens
                                  .downloadTaskProgressHeight,
                              color: colors.surfaceMuted,
                            ),
                    ),
                  ],
                  if (isNarrow && (timeLabel != null || subMetric != null)) ...[
                    SizedBox(height: spacing.xs),
                    Wrap(
                      spacing: spacing.sm,
                      runSpacing: spacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (timeLabel != null)
                          Text(
                            timeLabel,
                            style: context.appText.captionMuted.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        if (subMetric != null)
                          Text(subMetric, style: subMetricStyle),
                      ],
                    ),
                  ],
                  if (hasFailedFilesAction || hasTransferAction) ...[
                    SizedBox(height: spacing.sm),
                    Wrap(
                      spacing: spacing.sm,
                      runSpacing: spacing.xs,
                      children: [
                        if (hasFailedFilesAction)
                          AppPillButton(
                            key: Key(
                              'activity-task-failed-items-${taskRun.id}',
                            ),
                            label: taskRun.unresolvedFailedFileCount > 0
                                ? l10n.activityHandleFailedFiles(
                                    taskRun.unresolvedFailedFileCount,
                                  )
                                : l10n.activityViewSkippedFiles(
                                    taskRun.skippedFileCount,
                                  ),
                            tone: taskRun.unresolvedFailedFileCount > 0
                                ? AppPillTone.warning
                                : AppPillTone.neutral,
                            size: AppPillSize.prominent,
                            emphasis: AppPillEmphasis.medium,
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => showImportFailedItemsDialog(
                              context: context,
                              taskRunId: taskRun.id,
                              taskName: taskRun.taskName,
                            ),
                          ),
                        if (hasTransferAction)
                          AppPillButton(
                            key: Key(
                              'activity-task-transfer-result-${taskRun.id}',
                            ),
                            label: l10n.activityViewMediaTransferResult(
                              taskRun.mediaTransferFileCount,
                            ),
                            tone: AppPillTone.primary,
                            size: AppPillSize.prominent,
                            emphasis: AppPillEmphasis.medium,
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => showMediaTransferResultDialog(
                              context: context,
                              taskRunId: taskRun.id,
                              taskName: taskRun.taskName,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!isNarrow && trailingTime != null) ...[
              SizedBox(width: spacing.lg),
              trailingTime,
            ],
          ],
        );
      },
    );
  }

  Widget? _buildStatusBadge(AppLocalizations l10n) {
    return buildActivityTaskStatusBadge(taskRun, l10n);
  }
}

/// 统一渲染任务运行状态紧凑徽标，供任务中心列表与设置页同步状态卡片复用。
Widget? buildActivityTaskStatusBadge(
  TaskRunDto taskRun,
  AppLocalizations l10n, {
  bool showCompleted = false,
}) {
  if (taskRun.state == 'failed') {
    return AppBadge(
      label: activityTaskStateLabel(taskRun.state, l10n),
      size: AppBadgeSize.compact,
      tone: AppBadgeTone.error,
    );
  }
  if (taskRun.hasWarning) {
    return AppBadge(
      label: l10n.activityRunCompletedWithWarning,
      size: AppBadgeSize.compact,
      tone: AppBadgeTone.warning,
    );
  }
  if (taskRun.isActive) {
    return AppBadge(
      label: activityTaskStateLabel(taskRun.state, l10n),
      size: AppBadgeSize.compact,
      tone: taskRun.state == 'running'
          ? AppBadgeTone.info
          : AppBadgeTone.neutral,
    );
  }
  if (taskRun.state == 'cancelled') {
    return AppBadge(
      label: activityTaskStateLabel(taskRun.state, l10n),
      size: AppBadgeSize.compact,
      tone: AppBadgeTone.neutral,
    );
  }
  if (showCompleted) {
    return AppBadge(
      label: activityTaskStateLabel(taskRun.state, l10n),
      size: AppBadgeSize.compact,
      tone: taskRun.state == 'completed'
          ? AppBadgeTone.success
          : AppBadgeTone.neutral,
    );
  }
  return null;
}

class _StatusSquircleIcon extends StatelessWidget {
  const _StatusSquircleIcon({required this.taskRun});

  final TaskRunDto taskRun;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final size = context.appSpacing.xxl;
    final (Color bg, Color fg, IconData icon) = switch (taskRun.state) {
      'failed' => (colors.errorSurface, palette.error, Icons.close_rounded),
      'completed' when taskRun.hasWarning => (
        colors.warningSurface,
        palette.warning,
        Icons.warning_amber_rounded,
      ),
      'completed' => (
        colors.successSurface,
        palette.success,
        Icons.check_rounded,
      ),
      'cancelled' => (
        colors.surfaceMuted,
        palette.muted,
        Icons.stop_circle_outlined,
      ),
      'running' => (colors.infoSurface, palette.info, Icons.autorenew_rounded),
      _ => (colors.surfaceMuted, palette.secondary, Icons.schedule_rounded),
    };

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Icon(icon, size: context.appComponentTokens.iconSizeSm, color: fg),
    );
  }
}

String activityTaskTimeSummary(TaskRunDto item, AppLocalizations l10n) {
  if (item.finishedAt != null) {
    return l10n.activityFinishedAt(
      formatUpdatedAtLabel(item.finishedAt) ?? l10n.activityTimeUnknown,
    );
  }
  if (item.startedAt != null) {
    return l10n.activityStartedAt(
      formatUpdatedAtLabel(item.startedAt) ?? l10n.activityTimeUnknown,
    );
  }
  return l10n.activityCreatedAt(
    formatUpdatedAtLabel(item.createdAt) ?? l10n.activityTimeUnknown,
  );
}

AppStatusSemantic activityTaskStateSemantic(String state) {
  return switch (state) {
    'failed' => AppStatusSemantic.error,
    'completed' => AppStatusSemantic.success,
    'cancelled' => AppStatusSemantic.neutral,
    'running' => AppStatusSemantic.inProgress,
    'pending' => AppStatusSemantic.queued,
    _ => AppStatusSemantic.neutral,
  };
}

String activityTaskStateLabel(String value, AppLocalizations l10n) {
  return switch (value) {
    'running' => l10n.activityTaskStateRunning,
    'completed' => l10n.activityTaskStateCompleted,
    'failed' => l10n.activityTaskStateFailed,
    'cancelled' => l10n.activityTaskStateCancelled,
    'pending' => l10n.activityTaskStatePending,
    _ => value,
  };
}

String activityTriggerTypeLabel(String value, AppLocalizations l10n) {
  return switch (value) {
    'scheduled' => l10n.activityTriggerScheduled,
    'manual' => l10n.activityTriggerManual,
    'startup' => l10n.activityTriggerStartup,
    'internal' => l10n.activityTriggerInternal,
    'plugin' => l10n.activityTriggerPlugin,
    _ => value,
  };
}
