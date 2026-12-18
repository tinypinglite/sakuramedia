import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/features/activity/widgets/task_run_history_sheet.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

/// 概览「常用任务」Bento 卡片：语义图标、人性化周期、问题摘要与底部操作条。
class ActivityJobOverviewCard extends StatelessWidget {
  const ActivityJobOverviewCard({
    super.key,
    required this.job,
    required this.icon,
    required this.emphasizeIcon,
    required this.isTriggering,
    required this.onTrigger,
    this.onEditSchedule,
  });

  final JobMetadataDto job;
  final IconData icon;
  final bool emphasizeIcon;
  final bool isTriggering;
  final VoidCallback onTrigger;
  final VoidCallback? onEditSchedule;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final lastTaskRun = job.lastTaskRun;
    final isRunning = lastTaskRun?.isActive ?? false;
    final taskName = activityResolvedJobName(job);
    final statusChip = _buildJobStatusChip(l10n, job);
    final scheduleMeta = _buildScheduleMeta(job, l10n);
    final issueNote = _resolveIssueNote(job, l10n);

    return AppContentCard(
      key: Key('activity-job-overview-${job.taskKey}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _JobIconTile(
                    key: Key('activity-job-overview-icon-${job.taskKey}'),
                    job: job,
                    icon: icon,
                    emphasizeIcon: emphasizeIcon,
                    size: spacing.xxl,
                  ),
                  const Spacer(),
                  ?statusChip,
                ],
              ),
              SizedBox(height: spacing.md),
              Tooltip(
                message: taskName,
                child: Text(
                  taskName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.bodyMid,
                ),
              ),
              SizedBox(height: spacing.xs),
              _ScheduleMetaRow(label: scheduleMeta),
              if (issueNote != null) ...[
                SizedBox(height: spacing.xs),
                Text(
                  issueNote.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: issueNote.isError
                      ? context.appText.captionError
                      : context.appText.captionWarning,
                ),
              ],
            ],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: spacing.md),
              Divider(height: 1, thickness: 1, color: colors.divider),
              SizedBox(height: spacing.sm),
              Row(
                children: [
                  if (lastTaskRun != null)
                    AppTextButton(
                      key: Key('activity-job-overview-history-${job.taskKey}'),
                      label: l10n.activityJobHistoryShort,
                      icon: const Icon(Icons.history_rounded),
                      size: AppTextButtonSize.xSmall,
                      onPressed: () => showTaskRunHistorySheet(
                        context,
                        taskKey: job.taskKey,
                        taskName: taskName,
                      ),
                    ),
                  if (onEditSchedule != null) ...[
                    if (lastTaskRun != null) SizedBox(width: spacing.xs),
                    AppIconButton(
                      tooltip: l10n.activityJobScheduleEditTooltip,
                      semanticLabel: l10n.activityJobScheduleEditTooltip,
                      icon: const Icon(Icons.settings_outlined),
                      size: AppIconButtonSize.inline,
                      iconColor: context.appTextPalette.muted,
                      onPressed: onEditSchedule,
                    ),
                  ],
                  const Spacer(),
                  if (isRunning)
                    _LiveProgressReadout(taskRun: lastTaskRun!)
                  else
                    _buildCardAction(context, l10n),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardAction(BuildContext context, AppLocalizations l10n) {
    if (job.disabledReason != null) {
      return Text(
        l10n.activityJobConfigureFirst,
        style: context.appText.captionMuted,
      );
    }
    if (!job.manualTriggerAllowed) {
      return Text(
        l10n.activityJobNotManual,
        style: context.appText.captionMuted,
      );
    }
    final isRetry = job.lastTaskRun?.state == 'failed';
    final label = isTriggering
        ? l10n.activityJobSubmitting
        : job.paramsSchema != null
        ? l10n.activityJobActionConfigureAndRun
        : isRetry
        ? l10n.activityJobActionRetry
        : l10n.activityJobActionRun;
    final leading = isTriggering
        ? AppInlineSpinner(
            color: isRetry
                ? context.appTextPalette.error
                : context.appTextPalette.accent,
          )
        : Icon(
            job.paramsSchema != null
                ? Icons.tune_rounded
                : isRetry
                ? Icons.refresh_rounded
                : Icons.play_arrow_rounded,
          );

    return AppPillButton(
      key: Key('activity-job-overview-trigger-${job.taskKey}'),
      label: label,
      tone: isRetry ? AppPillTone.error : AppPillTone.primary,
      size: AppPillSize.prominent,
      emphasis: AppPillEmphasis.semibold,
      leading: leading,
      onTap: isTriggering ? null : onTrigger,
    );
  }
}

/// 概览「系统任务 / 插件任务」分组列表行：放入 `AppSettingsGroup` 内形成对齐清单。
class ActivityJobListRow extends StatelessWidget {
  const ActivityJobListRow({
    super.key,
    required this.job,
    required this.icon,
    required this.isTriggering,
    required this.onTrigger,
    this.onEditSchedule,
  });

  final JobMetadataDto job;
  final IconData icon;
  final bool isTriggering;
  final VoidCallback onTrigger;
  final VoidCallback? onEditSchedule;

  /// 图标盒尺寸；供外部 `AppSettingsGroup.dividerIndent` 对齐文字起点。
  static double iconBoxSize(BuildContext context) => context.appSpacing.xxl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final lastTaskRun = job.lastTaskRun;
    final isRunning = lastTaskRun?.isActive ?? false;
    final taskName = activityResolvedJobName(job);
    final statusChip = _buildJobStatusChip(l10n, job);
    final scheduleMeta = _buildScheduleMeta(job, l10n);
    final issueNote = _resolveIssueNote(job, l10n);
    final iconSize = iconBoxSize(context);
    final narrowIndent = iconSize + spacing.md;

    Widget buildTrailingActions() {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (lastTaskRun != null) ...[
            AppIconButton(
              key: Key('activity-job-overview-history-${job.taskKey}'),
              tooltip: l10n.activityTaskRunHistoryTitle,
              semanticLabel: l10n.activityTaskRunHistoryTitle,
              icon: const Icon(Icons.history_rounded),
              size: AppIconButtonSize.inline,
              iconColor: context.appTextPalette.muted,
              onPressed: () => showTaskRunHistorySheet(
                context,
                taskKey: job.taskKey,
                taskName: taskName,
              ),
            ),
            SizedBox(width: spacing.xs),
          ],
          if (onEditSchedule != null) ...[
            AppIconButton(
              tooltip: l10n.activityJobScheduleEditTooltip,
              semanticLabel: l10n.activityJobScheduleEditTooltip,
              icon: const Icon(Icons.settings_outlined),
              size: AppIconButtonSize.inline,
              iconColor: context.appTextPalette.muted,
              onPressed: onEditSchedule,
            ),
            SizedBox(width: spacing.xs),
          ],
          if (isRunning)
            _LiveProgressReadout(taskRun: lastTaskRun!)
          else if (job.disabledReason != null)
            Text(
              l10n.activityJobConfigureFirst,
              style: context.appText.captionMuted,
            )
          else if (!job.manualTriggerAllowed)
            Text(l10n.activityJobNotManual, style: context.appText.captionMuted)
          else
            AppButton(
              key: Key('activity-job-overview-trigger-${job.taskKey}'),
              label: isTriggering
                  ? l10n.activityJobSubmitting
                  : job.paramsSchema != null
                  ? l10n.activityJobActionConfigureAndRun
                  : lastTaskRun?.state == 'failed'
                  ? l10n.activityJobActionRetry
                  : l10n.activityJobActionRun,
              icon: Icon(
                job.paramsSchema != null
                    ? Icons.tune_rounded
                    : lastTaskRun?.state == 'failed'
                    ? Icons.refresh_rounded
                    : Icons.play_arrow_rounded,
              ),
              variant: lastTaskRun?.state == 'failed'
                  ? AppButtonVariant.danger
                  : AppButtonVariant.secondary,
              size: AppButtonSize.xSmall,
              borderRadius: context.appRadius.pillBorder,
              isLoading: isTriggering,
              onPressed: isTriggering ? null : onTrigger,
            ),
        ],
      );
    }

    return Padding(
      key: Key('activity-job-overview-${job.taskKey}'),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 660;
          final titleColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Tooltip(
                    message: taskName,
                    child: Text(
                      taskName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.bodyMid,
                    ),
                  ),
                  ?statusChip,
                ],
              ),
              if (issueNote != null) ...[
                SizedBox(height: spacing.xs / 2),
                Text(
                  issueNote.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: issueNote.isError
                      ? context.appText.captionError
                      : context.appText.captionWarning,
                ),
              ],
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _JobIconTile(
                      key: Key('activity-job-overview-icon-${job.taskKey}'),
                      job: job,
                      icon: icon,
                      emphasizeIcon: false,
                      size: iconSize,
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(child: titleColumn),
                  ],
                ),
                SizedBox(height: spacing.sm),
                Padding(
                  padding: EdgeInsets.only(left: narrowIndent),
                  child: Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      _ScheduleMetaRow(label: scheduleMeta),
                      buildTrailingActions(),
                    ],
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _JobIconTile(
                key: Key('activity-job-overview-icon-${job.taskKey}'),
                job: job,
                icon: icon,
                emphasizeIcon: false,
                size: iconSize,
              ),
              SizedBox(width: spacing.md),
              Expanded(flex: 5, child: titleColumn),
              SizedBox(width: spacing.lg),
              Expanded(flex: 3, child: _ScheduleMetaRow(label: scheduleMeta)),
              SizedBox(width: spacing.md),
              buildTrailingActions(),
            ],
          );
        },
      ),
    );
  }
}

class _JobIconTile extends StatelessWidget {
  const _JobIconTile({
    super.key,
    required this.job,
    required this.icon,
    required this.emphasizeIcon,
    required this.size,
  });

  final JobMetadataDto job;
  final IconData icon;
  final bool emphasizeIcon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final lastRun = job.lastTaskRun;
    final (Color bg, Color fg) = switch (lastRun?.state) {
      _ when job.disabledReason != null => (colors.surfaceMuted, palette.muted),
      'running' => (colors.infoSurface, palette.info),
      'failed' => (colors.errorSurface, palette.error),
      _ when lastRun?.hasWarning ?? false => (
        colors.warningSurface,
        palette.warning,
      ),
      _ when emphasizeIcon => (colors.selectionSurface, palette.accent),
      _ => (colors.surfaceMuted, palette.secondary),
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

class _ScheduleMetaRow extends StatelessWidget {
  const _ScheduleMetaRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.schedule_rounded,
          size: context.appComponentTokens.iconSize3xs,
          color: context.appTextPalette.muted,
        ),
        SizedBox(width: spacing.xs),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveProgressReadout extends StatelessWidget {
  const _LiveProgressReadout({required this.taskRun});

  final TaskRunDto taskRun;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = taskRun.hasDeterminateProgress
        ? '${taskRun.progressCurrent}/${taskRun.progressTotal} · ${formatAppPercent(taskRun.progressValue!, decimals: 0)}'
        : activityTaskStateLabel(taskRun.state, l10n);
    return Text(
      label,
      style: context.appText.captionStrong.copyWith(
        color: taskRun.state == 'running'
            ? context.appTextPalette.info
            : context.appTextPalette.secondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

String _buildScheduleMeta(JobMetadataDto job, AppLocalizations l10n) {
  final schedule = job.isScheduled && !job.scheduleEnabled
      ? l10n.activityJobSchedulePaused
      : activityHumanizeCron(job.cronExpr, l10n);
  final nextRunLabel = job.scheduleEnabled && job.nextRunAt != null
      ? activityFormatCompactTime(job.nextRunAt)
      : null;
  final parts = <String>[
    schedule,
    if (nextRunLabel != null) l10n.activityJobNextRunClock(nextRunLabel),
  ];
  final lastRun = job.lastTaskRun;
  if (lastRun == null) {
    parts.add(l10n.activityJobNoRuns);
    return parts.join(' · ');
  }
  if (lastRun.isActive) {
    final started = activityFormatCompactTime(
      lastRun.startedAt ?? lastRun.createdAt,
    );
    parts.add(
      started != null
          ? l10n.activityStartedClock(started)
          : activityTaskStateLabel(lastRun.state, l10n),
    );
    return parts.join(' · ');
  }
  final lastTime = activityFormatCompactTime(activityTaskRunTimestamp(lastRun));
  parts.add(l10n.activityJobLastClock(lastTime ?? l10n.activityTimeUnknown));
  return parts.join(' · ');
}

({String text, bool isError})? _resolveIssueNote(
  JobMetadataDto job,
  AppLocalizations l10n,
) {
  final disabled = job.disabledReason?.trim();
  if (disabled != null && disabled.isNotEmpty) {
    return (text: disabled, isError: false);
  }
  final lastRun = job.lastTaskRun;
  if (lastRun == null || lastRun.isActive || !lastRun.needsAttention) {
    return null;
  }
  final summary = (lastRun.displaySummary(l10n) ?? '').trim();
  if (summary.isEmpty) return null;
  return (text: summary, isError: lastRun.state == 'failed');
}

Widget? _buildJobStatusChip(AppLocalizations l10n, JobMetadataDto job) {
  if (job.disabledReason != null) {
    return AppStatusChip(
      label: l10n.activityJobDisabled,
      palette: AppStatusChipPalette.muted(),
      dense: true,
    );
  }
  final lastRun = job.lastTaskRun;
  if (lastRun != null && lastRun.isActive) {
    return AppStatusChip(
      label: activityTaskStateLabel(lastRun.state, l10n),
      palette: AppStatusChipPalette.forSemantic(
        activityTaskStateSemantic(lastRun.state),
      ),
      dense: true,
    );
  }
  if (lastRun != null && lastRun.state == 'failed') {
    return AppStatusChip(
      label: l10n.activityJobLastFailed,
      palette: AppStatusChipPalette.error(),
      dense: true,
    );
  }
  if (lastRun != null && lastRun.hasWarning) {
    return AppStatusChip(
      label: l10n.activityRunCompletedWithWarning,
      palette: AppStatusChipPalette.warning(),
      dense: true,
    );
  }
  if (job.isScheduled && !job.scheduleEnabled) {
    return AppStatusChip(
      label: l10n.activityJobSchedulePaused,
      palette: AppStatusChipPalette.muted(),
      dense: true,
    );
  }
  return null;
}
