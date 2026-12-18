import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_tinted_surface.dart';

/// 概览顶部的实时队列主面板：收拢运行中与排队中任务，并提供直达历史的入口。
class ActivityLiveQueueSliver extends ConsumerWidget {
  const ActivityLiveQueueSliver({
    super.key,
    required this.isInitialLoading,
    required this.onViewHistory,
  });

  final bool isInitialLoading;
  final VoidCallback onViewHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final List<TaskRunDto> runs;
    final int? highlightedId;
    if (isInitialLoading) {
      runs = taskRunPlaceholders(count: 2, l10n: l10n);
      highlightedId = null;
    } else {
      final view = ref.watch(
        activityCenterProvider.select(
          (v) => (
            runs: v.value?.activeTaskRuns ?? const <TaskRunDto>[],
            highlightedId: v.value?.highlightedTaskRunId,
          ),
        ),
      );
      runs = view.runs;
      highlightedId = view.highlightedId;
    }

    if (runs.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final spacing = context.appSpacing;
    final runningCount = runs.where((r) => r.state == 'running').length;
    final queuedCount = runs.where((r) => r.state == 'pending').length;
    final countSummary = <String>[
      if (runningCount > 0) l10n.activityLiveQueueRunningCount(runningCount),
      if (queuedCount > 0) l10n.activityLiveQueueQueuedCount(queuedCount),
    ].join(' · ');

    final panel = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: spacing.xl),
        child: AppTintedSurface(
          key: const Key('activity-live-queue-panel'),
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LiveQueueHeader(
                countSummary: countSummary,
                onViewHistory: isInitialLoading ? null : onViewHistory,
              ),
              SizedBox(height: spacing.md),
              for (var i = 0; i < runs.length; i++) ...[
                if (i > 0) ...[
                  SizedBox(height: spacing.md),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: context.appColors.divider,
                  ),
                  SizedBox(height: spacing.md),
                ],
                RepaintBoundary(
                  child: runs[i].state == 'pending'
                      ? _QueuedTaskItem(
                          taskRun: runs[i],
                          highlighted: highlightedId == runs[i].id,
                        )
                      : _RunningTaskItem(
                          taskRun: runs[i],
                          highlighted: highlightedId == runs[i].id,
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return isInitialLoading
        ? AppSkeletonizer.sliver(enabled: true, child: panel)
        : panel;
  }
}

class _LiveQueueHeader extends StatelessWidget {
  const _LiveQueueHeader({
    required this.countSummary,
    required this.onViewHistory,
  });

  final String countSummary;
  final VoidCallback? onViewHistory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final scheme = Theme.of(context).colorScheme;
    final dotSize = spacing.sm;

    return Row(
      children: [
        Container(
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(
            color: scheme.primary,
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: spacing.sm),
        Text(
          l10n.activityLiveQueueTitle,
          style: context.appText.captionStrong.copyWith(
            color: context.appTextPalette.primary,
          ),
        ),
        if (countSummary.isNotEmpty) ...[
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              countSummary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.captionMuted,
            ),
          ),
        ] else
          const Spacer(),
        if (onViewHistory != null)
          AppTextButton(
            key: const Key('activity-live-queue-view-history'),
            label: l10n.activityViewHistoryAction,
            trailingIcon: const Icon(Icons.chevron_right_rounded),
            size: AppTextButtonSize.xSmall,
            emphasis: AppTextButtonEmphasis.secondary,
            onPressed: onViewHistory,
          ),
      ],
    );
  }
}

class _RunningTaskItem extends StatelessWidget {
  const _RunningTaskItem({required this.taskRun, required this.highlighted});

  final TaskRunDto taskRun;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final iconTileSize = spacing.xxl;
    final startClock = activityFormatCompactTime(
      taskRun.startedAt ?? taskRun.createdAt,
    );
    final progressText = activityCleanProgressText(taskRun);
    final progressValue = taskRun.progressValue;
    final counterLabel = taskRun.hasDeterminateProgress
        ? '${taskRun.progressCurrent} / ${taskRun.progressTotal}'
        : null;
    final percentLabel = progressValue != null
        ? formatAppPercent(progressValue, decimals: 0)
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 460;
        final titleMeta = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(taskRun.taskName, style: context.appText.bodyBold),
                AppBadge(
                  label: activityTriggerTypeLabel(taskRun.triggerType, l10n),
                  size: AppBadgeSize.compact,
                  tone: AppBadgeTone.neutral,
                ),
                if (startClock != null)
                  Text(
                    l10n.activityStartedClock(startClock),
                    style: context.appText.captionMuted,
                  ),
              ],
            ),
            if (progressText.isNotEmpty) ...[
              SizedBox(height: spacing.xs),
              Text(
                progressText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.caption,
              ),
            ],
          ],
        );

        final metrics = (percentLabel != null || counterLabel != null)
            ? Column(
                crossAxisAlignment: isCompact
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (percentLabel != null)
                    Text(
                      percentLabel,
                      style: context.appText.bodyBold.copyWith(
                        color: context.appTextPalette.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (counterLabel != null)
                    Text(
                      counterLabel,
                      style: context.appText.captionMuted.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              )
            : null;

        final barIndent = isCompact ? 0.0 : iconTileSize + spacing.md;
        final content = Column(
          key: Key('activity-task-${taskRun.id}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: iconTileSize,
                  height: iconTileSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceCard,
                    borderRadius: context.appRadius.mdBorder,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Icon(
                    activityJobIcon(taskRun.taskKey),
                    size: context.appComponentTokens.iconSizeSm,
                    color: context.appTextPalette.accent,
                  ),
                ),
                SizedBox(width: spacing.md),
                Expanded(child: titleMeta),
                if (!isCompact && metrics != null) ...[
                  SizedBox(width: spacing.md),
                  metrics,
                ],
                if (taskRun.cancellable) ...[
                  SizedBox(width: spacing.sm),
                  _CancelTaskButton(taskRun: taskRun),
                ],
              ],
            ),
            if (isCompact && metrics != null) ...[
              SizedBox(height: spacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (percentLabel != null)
                    Text(
                      percentLabel,
                      style: context.appText.bodyBold.copyWith(
                        color: context.appTextPalette.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (counterLabel != null)
                    Text(
                      counterLabel,
                      style: context.appText.captionMuted.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ],
            SizedBox(height: spacing.md),
            Padding(
              padding: EdgeInsets.only(left: barIndent),
              child: _LiveProgressTrack(progressValue: progressValue),
            ),
          ],
        );

        if (!highlighted) return content;
        return Container(
          padding: EdgeInsets.all(spacing.sm),
          decoration: BoxDecoration(
            color: colors.selectionSurface.withValues(alpha: 0.45),
            borderRadius: context.appRadius.mdBorder,
          ),
          child: content,
        );
      },
    );
  }
}

class _QueuedTaskItem extends StatelessWidget {
  const _QueuedTaskItem({required this.taskRun, required this.highlighted});

  final TaskRunDto taskRun;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final iconTileSize = spacing.xxl;
    final queuedClock = activityFormatCompactTime(taskRun.createdAt);
    final reason = (taskRun.progressText ?? '').trim();

    final content = LayoutBuilder(
      key: Key('activity-task-${taskRun.id}'),
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 460;
        final trailing = (queuedClock != null || taskRun.cancellable)
            ? Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (queuedClock != null)
                    Text(
                      l10n.activityQueuedClock(queuedClock),
                      style: context.appText.captionMuted.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (taskRun.cancellable) _CancelTaskButton(taskRun: taskRun),
                ],
              )
            : null;
        final mainRow = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: iconTileSize,
              height: iconTileSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surfaceCard.withValues(alpha: 0.7),
                borderRadius: context.appRadius.mdBorder,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Icon(
                activityJobIcon(taskRun.taskKey),
                size: context.appComponentTokens.iconSizeSm,
                color: context.appTextPalette.muted,
              ),
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(taskRun.taskName, style: context.appText.bodyMid),
                      AppStatusChip(
                        label: activityTaskStateLabel(taskRun.state, l10n),
                        palette: AppStatusChipPalette.forSemantic(
                          AppStatusSemantic.queued,
                        ),
                        dense: true,
                      ),
                      Text(
                        activityTriggerTypeLabel(taskRun.triggerType, l10n),
                        style: context.appText.captionMuted,
                      ),
                    ],
                  ),
                  if (reason.isNotEmpty) ...[
                    SizedBox(height: spacing.xs),
                    Text(
                      reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ],
              ),
            ),
            if (!isCompact && trailing != null) ...[
              SizedBox(width: spacing.md),
              trailing,
            ],
          ],
        );
        if (!isCompact || trailing == null) return mainRow;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            mainRow,
            SizedBox(height: spacing.sm),
            Padding(
              padding: EdgeInsets.only(left: iconTileSize + spacing.md),
              child: trailing,
            ),
          ],
        );
      },
    );

    if (!highlighted) return content;
    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.selectionSurface.withValues(alpha: 0.45),
        borderRadius: context.appRadius.mdBorder,
      ),
      child: content,
    );
  }
}

class _CancelTaskButton extends ConsumerStatefulWidget {
  const _CancelTaskButton({required this.taskRun});

  final TaskRunDto taskRun;

  @override
  ConsumerState<_CancelTaskButton> createState() => _CancelTaskButtonState();
}

class _CancelTaskButtonState extends ConsumerState<_CancelTaskButton> {
  bool _submitting = false;

  Future<void> _handleCancel() async {
    if (_submitting || widget.taskRun.cancelRequested) return;
    final l10n = AppLocalizations.of(context);
    final taskRun = widget.taskRun;
    if (taskRun.state == 'running') {
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.activityTaskCancelConfirmTitle,
        message: l10n.activityTaskCancelConfirmMessage(taskRun.taskName),
        confirmLabel: l10n.activityTaskCancelConfirmAction,
        danger: true,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _submitting = true);
    try {
      final updated = await ref
          .read(activityCenterProvider.notifier)
          .cancelTaskRun(taskRun.id);
      if (!mounted) return;
      showToast(
        updated.state == 'cancelled'
            ? l10n.activityTaskCancelled
            : l10n.activityTaskCancelSubmitted,
        tone: AppToastTone.info,
      );
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.activityTaskCancelFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isCancelling = _submitting || widget.taskRun.cancelRequested;
    return AppTextButton(
      label: isCancelling
          ? l10n.activityTaskCancelling
          : l10n.activityTaskCancelAction,
      icon: const Icon(Icons.stop_circle_outlined),
      size: AppTextButtonSize.xSmall,
      emphasis: AppTextButtonEmphasis.secondary,
      onPressed: isCancelling ? null : _handleCancel,
    );
  }
}

class _LiveProgressTrack extends StatelessWidget {
  const _LiveProgressTrack({required this.progressValue});

  final double? progressValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final trackHeight = context.appComponentTokens.downloadTaskProgressHeight;
    final radius = context.appRadius.pillBorder;

    // 仅在有确定进度时绘制进度填充；无确定进度时保持静态轨道，避免无限循环动画持续吃 GPU。
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        height: trackHeight,
        color: colors.surfaceMuted,
        alignment: AlignmentDirectional.centerStart,
        child: progressValue == null
            ? null
            : FractionallySizedBox(
                widthFactor: progressValue!.clamp(0.0, 1.0),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      colors: <Color>[
                        scheme.primary,
                        Color.lerp(scheme.primary, scheme.secondary, 0.45)!,
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
