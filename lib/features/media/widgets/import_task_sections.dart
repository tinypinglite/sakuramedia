import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/media/providers/media_import_providers.dart';
import 'package:sakuramedia/features/media/widgets/import_failed_items_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_tinted_surface.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 导入页「正在进行的导入」区块；没有活跃任务时自动收缩。
class ImportActiveTasksSection extends ConsumerWidget {
  const ImportActiveTasksSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeRuns = ref.watch(
      mediaImportHistoryProvider.select(
        (async) => async.value?.activeRuns ?? const <ImportTaskRunDto>[],
      ),
    );
    if (activeRuns.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    return Padding(
      padding: EdgeInsets.only(top: spacing.lg),
      child: AppTintedSurface(
        key: const Key('media-import-active-section'),
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: spacing.sm,
                  height: spacing.sm,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: spacing.sm),
                Text(
                  l10n.mediaImportActiveTasksTitle,
                  style: context.appText.captionStrong.copyWith(
                    color: context.appTextPalette.primary,
                  ),
                ),
                SizedBox(width: spacing.sm),
                AppBadge(
                  label: '${activeRuns.length}',
                  size: AppBadgeSize.compact,
                  tone: AppBadgeTone.primary,
                ),
              ],
            ),
            SizedBox(height: spacing.md),
            for (var i = 0; i < activeRuns.length; i++) ...[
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
                child: _ImportTaskRunRow(
                  run: activeRuns[i],
                  embedded: false,
                  onFailedItemsClosed: () =>
                      ref.read(mediaImportHistoryProvider.notifier).refresh(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 导入页「导入历史」区块：展示历史手动导入任务、失败处理入口与任务中心直达入口。
class ImportHistorySection extends ConsumerWidget {
  const ImportHistorySection({super.key, required this.isMobile});

  final bool isMobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final async = ref.watch(mediaImportHistoryProvider);
    final notifier = ref.read(mediaImportHistoryProvider.notifier);
    final loaded = async.value;
    if (loaded != null &&
        loaded.activeRuns.isNotEmpty &&
        loaded.historyRuns.isEmpty &&
        loaded.refreshErrorMessage == null &&
        !loaded.paged.hasMore) {
      return const SizedBox.shrink();
    }

    final historyTotal = loaded == null
        ? 0
        : math.max(0, loaded.paged.total - loaded.activeRuns.length);

    return Padding(
      padding: EdgeInsets.only(top: spacing.lg),
      child: Column(
        key: const Key('media-import-history-section'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(
            context,
            l10n,
            historyTotal: historyTotal,
            isRefreshing: async.isLoading || (loaded?.isRefreshing ?? false),
            onRefresh: async.isLoading ? null : notifier.refresh,
          ),
          SizedBox(height: spacing.sm),
          if (async.isLoading && !async.hasValue)
            _buildSkeleton(context, l10n)
          else if (async.hasError && !async.hasValue)
            AppSectionError(
              key: const Key('media-import-history-error'),
              title: l10n.baseActionFailed,
              message: apiErrorMessage(
                async.error!,
                fallback: l10n.mediaImportHistoryLoadFailed,
                l10n: l10n,
              ),
              onRetry: notifier.reload,
            )
          else if (loaded != null)
            _buildLoadedBody(context, l10n, loaded, notifier),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n, {
    required int historyTotal,
    required bool isRefreshing,
    required VoidCallback? onRefresh,
  }) {
    final spacing = context.appSpacing;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.mediaImportHistoryTitle,
                style: isMobile
                    ? context.appText.subtitle
                    : context.appText.bodyBold,
              ),
              if (historyTotal > 0)
                Text(
                  l10n.mediaImportHistoryCount(historyTotal),
                  style: context.appText.captionMuted,
                ),
            ],
          ),
        ),
        AppTextButton(
          key: const Key('media-import-history-refresh-button'),
          label: l10n.commonRefresh,
          icon: const Icon(Icons.refresh_rounded),
          size: AppTextButtonSize.xSmall,
          isLoading: isRefreshing,
          onPressed: onRefresh,
        ),
        SizedBox(width: spacing.xs),
        AppTextButton(
          key: const Key('media-import-task-center-button'),
          label: l10n.routeTaskCenterTitle,
          size: AppTextButtonSize.xSmall,
          trailingIcon: const Icon(Icons.chevron_right_rounded),
          onPressed: () {
            if (isMobile) {
              context.push(mobileActivityPath);
            } else {
              context.go(desktopActivityPath);
            }
          },
        ),
      ],
    );
  }

  Widget _buildSkeleton(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final dividerIndent = spacing.lg + spacing.xxl + spacing.md;
    return AppSkeletonizer(
      enabled: true,
      child: AppSettingsGroup(
        key: const Key('media-import-history-loading'),
        dividerIndent: dividerIndent,
        children: [
          for (final run in _importTaskPlaceholders(l10n))
            _ImportTaskRunRow(
              run: run,
              embedded: true,
              onFailedItemsClosed: _noopRefresh,
            ),
        ],
      ),
    );
  }

  Widget _buildLoadedBody(
    BuildContext context,
    AppLocalizations l10n,
    MediaImportHistoryState state,
    MediaImportHistory notifier,
  ) {
    final spacing = context.appSpacing;
    final dividerIndent = spacing.lg + spacing.xxl + spacing.md;
    final historyRuns = state.historyRuns;
    final paged = state.paged;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.refreshErrorMessage case final errorMessage?) ...[
          AppInlineErrorBanner(
            key: const Key('media-import-history-refresh-error'),
            message: errorMessage,
            tone: AppInlineErrorTone.error,
            onRetry: notifier.refresh,
          ),
          SizedBox(height: spacing.md),
        ],
        if (historyRuns.isEmpty && state.activeRuns.isEmpty)
          AppEmptyState.section(
            key: const Key('media-import-history-empty'),
            message: l10n.mediaImportHistoryEmpty,
          )
        else if (historyRuns.isNotEmpty)
          AppSettingsGroup(
            key: const Key('media-import-history-list'),
            dividerIndent: dividerIndent,
            children: [
              for (final run in historyRuns)
                RepaintBoundary(
                  child: _ImportTaskRunRow(
                    run: run,
                    embedded: true,
                    onFailedItemsClosed: notifier.refresh,
                  ),
                ),
            ],
          ),
        if (paged.isLoadingMore || paged.loadMoreErrorMessage != null) ...[
          SizedBox(height: spacing.lg),
          AppPagedLoadMoreFooter(
            isLoading: paged.isLoadingMore,
            errorMessage: paged.loadMoreErrorMessage,
            onRetry: notifier.loadMore,
          ),
        ],
      ],
    );
  }
}

Future<void> _noopRefresh() async {}

class _ImportTaskRunRow extends StatelessWidget {
  const _ImportTaskRunRow({
    required this.run,
    required this.embedded,
    required this.onFailedItemsClosed,
  });

  final ImportTaskRunDto run;
  final bool embedded;
  final Future<void> Function() onFailedItemsClosed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final palette = context.appTextPalette;

    final taskTitle = run.isJav
        ? l10n.mediaImportTitleJav
        : l10n.mediaImportTitleVideo;
    final metaParts = <String>[
      if (run.libraryName case final lib? when lib.isNotEmpty) lib,
      if (run.sourceLabel case final src? when src.isNotEmpty) src,
      run.sourceDisposition.labelWith(l10n: l10n),
    ];
    final timeLabel = _formatCompactTime(run.primaryTimestamp);
    final duration = _formatDuration(run.startedAt, run.finishedAt, l10n);
    final progressText = _cleanProgressText(run);

    final String? subMetric;
    final TextStyle subMetricStyle;
    if (run.isActive && run.hasDeterminateProgress) {
      final percent = formatAppPercent(run.progressValue!, decimals: 0);
      subMetric = '${run.progressCurrent}/${run.progressTotal} · $percent';
      subMetricStyle = context.appText.captionStrong.copyWith(
        color: palette.info,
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

    final statusBadge = _buildStatusBadge(l10n);
    final isFailed = run.state == 'failed';
    final terminalText = isFailed && (run.errorMessage ?? '').trim().isNotEmpty
        ? run.errorMessage!
        : run.resultSummaryLabel(l10n);

    final row = LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 420;
        final trailingTime = (timeLabel != null || subMetric != null)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (timeLabel != null)
                    Text(
                      timeLabel,
                      style: context.appText.captionMid.copyWith(
                        color: palette.secondary,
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
            _ImportStatusIcon(run: run),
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
                      Text(taskTitle, style: context.appText.bodyMid),
                      ?statusBadge,
                    ],
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.captionMuted,
                  ),
                  if (run.isActive) ...[
                    if (progressText.isNotEmpty) ...[
                      SizedBox(height: spacing.xs),
                      Text(
                        progressText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.caption,
                      ),
                    ],
                    SizedBox(height: spacing.sm),
                    ClipRRect(
                      borderRadius: context.appRadius.pillBorder,
                      child: run.hasDeterminateProgress
                          ? LinearProgressIndicator(
                              minHeight: context
                                  .appComponentTokens
                                  .downloadTaskProgressHeight,
                              value: run.progressValue,
                              backgroundColor: colors.surfaceMuted,
                            )
                          : Container(
                              height: context
                                  .appComponentTokens
                                  .downloadTaskProgressHeight,
                              color: colors.surfaceMuted,
                            ),
                    ),
                  ] else ...[
                    SizedBox(height: spacing.xs),
                    Text(
                      terminalText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: isFailed
                          ? context.appText.captionError
                          : context.appText.caption,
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
                  if (run.canViewFailedOrSkippedFiles) ...[
                    SizedBox(height: spacing.sm),
                    AppPillButton(
                      key: Key('media-import-task-failed-items-${run.id}'),
                      label: run.unresolvedFailedFileCount > 0
                          ? l10n.activityHandleFailedFiles(
                              run.unresolvedFailedFileCount,
                            )
                          : l10n.activityViewSkippedFiles(run.skippedFileCount),
                      tone: run.unresolvedFailedFileCount > 0
                          ? AppPillTone.warning
                          : AppPillTone.neutral,
                      size: AppPillSize.prominent,
                      emphasis: AppPillEmphasis.medium,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openFailedItems(context, taskTitle),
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

    if (!embedded) {
      return KeyedSubtree(key: Key('media-import-task-${run.id}'), child: row);
    }

    return Padding(
      key: Key('media-import-task-${run.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: row,
    );
  }

  Widget? _buildStatusBadge(AppLocalizations l10n) {
    if (run.state == 'failed') {
      return AppBadge(
        label: l10n.activityTaskStateFailed,
        size: AppBadgeSize.compact,
        tone: AppBadgeTone.error,
      );
    }
    if (run.hasWarning) {
      return AppBadge(
        label: l10n.activityRunCompletedWithWarning,
        size: AppBadgeSize.compact,
        tone: AppBadgeTone.warning,
      );
    }
    if (run.isActive) {
      return AppBadge(
        label: run.state == 'running'
            ? l10n.activityTaskStateRunning
            : l10n.activityTaskStatePending,
        size: AppBadgeSize.compact,
        tone: run.state == 'running' ? AppBadgeTone.info : AppBadgeTone.neutral,
      );
    }
    return null;
  }

  Future<void> _openFailedItems(BuildContext context, String taskTitle) async {
    await showImportFailedItemsDialog(
      context: context,
      taskRunId: run.id,
      taskName: taskTitle,
    );
    if (context.mounted) {
      await onFailedItemsClosed();
    }
  }
}

class _ImportStatusIcon extends StatelessWidget {
  const _ImportStatusIcon({required this.run});

  final ImportTaskRunDto run;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final size = context.appSpacing.xxl;
    final (Color bg, Color fg, IconData icon) = switch (run.state) {
      'failed' => (colors.errorSurface, palette.error, Icons.close_rounded),
      'completed' when run.hasWarning => (
        colors.warningSurface,
        palette.warning,
        Icons.warning_amber_rounded,
      ),
      'completed' => (
        colors.successSurface,
        palette.success,
        Icons.check_rounded,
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

List<ImportTaskRunDto> _importTaskPlaceholders(AppLocalizations l10n) {
  return List<ImportTaskRunDto>.generate(
    3,
    (index) => ImportTaskRunDto(
      id: -1 - index,
      taskName: l10n.mediaImportTitleJav,
      mediaKind: 'jav',
      libraryId: 1,
      libraryName: BoneMock.words(2),
      sourceLabel: BoneMock.words(3),
      sourceDisposition: SourceDisposition.keep,
      state: 'completed',
      progressCurrent: null,
      progressTotal: null,
      progressText: null,
      resultText: null,
      importedCount: 3,
      skippedCount: 0,
      failedCount: 0,
      unresolvedFailedFileCount: 0,
      skippedFileCount: 0,
      hasWarning: false,
      errorMessage: null,
      startedAt: DateTime(2026, 1, 1),
      finishedAt: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
  );
}

String _cleanProgressText(ImportTaskRunDto run) {
  final raw = run.progressText?.trim() ?? '';
  if (raw.isEmpty || !run.hasDeterminateProgress) return raw;
  final counter = '${run.progressCurrent}/${run.progressTotal}';
  final cleaned = raw
      .replaceFirst(RegExp('\\s*[（(]\\s*$counter\\s*[）)]\\s*\$'), '')
      .replaceFirst(RegExp('\\s+$counter\\s*\$'), '')
      .trim();
  return cleaned.isEmpty ? raw : cleaned;
}

String? _formatCompactTime(DateTime? value) {
  if (value == null) return null;
  final local = value.toLocal();
  final now = DateTime.now().toLocal();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
  return formatAppDateTimeCompact(local);
}

String? _formatDuration(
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
      seconds.toString().padLeft(2, '0'),
    );
  }
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  return l10n.activityDurationHoursMinutes(hours, minutes);
}
