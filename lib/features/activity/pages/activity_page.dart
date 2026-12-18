import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_executable_jobs_section.dart';
import 'package:sakuramedia/features/activity/widgets/activity_job_trigger.dart';
import 'package:sakuramedia/features/activity/widgets/activity_live_queue_panel.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_filter_bar.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/features/activity/widgets/job_params_dialog.dart';
import 'package:sakuramedia/features/activity/widgets/job_schedule_dialog.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';

/// 任务中心：概览（实时队列 + 可执行任务）与按日分组的任务历史两个视图。
class DesktopActivityPage extends ConsumerStatefulWidget {
  const DesktopActivityPage({super.key});

  @override
  ConsumerState<DesktopActivityPage> createState() =>
      _DesktopActivityPageState();
}

class _DesktopActivityPageState extends ConsumerState<DesktopActivityPage>
    with SingleTickerProviderStateMixin {
  late final _tabController = TabController(length: 2, vsync: this)
    ..addListener(_handleTabChange);
  final _overviewScrollController = ScrollController();
  final _historyScrollController = ScrollController();
  int _selectedTabIndex = 0;
  bool? _isPageVisible;

  ActivityCenter get _notifier => ref.read(activityCenterProvider.notifier);

  void _handleTabChange() {
    if (_tabController.index != _selectedTabIndex && mounted) {
      setState(() => _selectedTabIndex = _tabController.index);
    }
  }

  void _selectTab(int index) {
    if (_tabController.index != index) {
      _tabController.animateTo(index);
    }
    if (_selectedTabIndex != index) {
      setState(() => _selectedTabIndex = index);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.of(context);
    if (_isPageVisible == isVisible) return;
    _isPageVisible = isVisible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isPageVisible != isVisible) return;
      if (isVisible) {
        _notifier.resumePolling();
      } else {
        _notifier.pausePolling();
      }
    });
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    _overviewScrollController.dispose();
    _historyScrollController.dispose();
    super.dispose();
  }

  Future<void> _triggerJob(JobMetadataDto job) async {
    final l10n = AppLocalizations.of(context);
    Map<String, dynamic>? params;
    if (job.paramsSchema != null) {
      params = await showJobParamsDialog(context, job: job);
      if (!mounted || params == null) return;
    }
    await triggerActivityJobWithToast(
      context,
      trigger: () => _notifier.triggerJob(job.taskKey, params: params),
      successMessage: l10n.activityJobSubmitted,
      conflictMessage: l10n.activityJobAlreadyRunning,
      failureFallback: l10n.activityJobSubmitFailed,
    );
  }

  Future<void> _editJobSchedule(JobMetadataDto job) async {
    final l10n = AppLocalizations.of(context);
    final draft = await showJobScheduleDialog(context, job: job);
    if (!mounted || draft == null) return;
    try {
      await _notifier.updateJobSchedule(
        job.taskKey,
        scheduleEnabled: draft.scheduleEnabled,
        cronExpr: draft.cronExpr,
      );
      if (!mounted) return;
      showToast(l10n.activityJobScheduleSaved, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.activityJobScheduleSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageView = ref.watch(
      activityCenterProvider.select((async) {
        final s = async.value;
        return (
          filterUpdate:
              s?.taskPaged.filterUpdate ?? const FilterUpdateState.idle(),
          hasTaskItems: s?.taskPaged.items.isNotEmpty ?? false,
          isInitialLoading: async.isLoading && !async.hasValue,
          initialError: async.hasError && !async.hasValue ? async.error : null,
        );
      }),
    );

    ref.listen(activityCenterProvider.select((v) => v.value?.taskFilter), (
      previous,
      next,
    ) {
      if (previous != null &&
          next != null &&
          previous != next &&
          _historyScrollController.hasClients) {
        _historyScrollController.jumpTo(
          _historyScrollController.position.minScrollExtent,
        );
      }
    });

    return AppPageRefreshScope(
      onRefresh: _notifier.refreshAll,
      child: Column(
        key: const Key('desktop-activity-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ActivityCommandBar(
            selectedTabIndex: _selectedTabIndex,
            isInitialLoading: pageView.isInitialLoading,
            onTabChanged: _selectTab,
          ),
          SizedBox(height: context.appSpacing.lg),
          Expanded(
            child: TabBarView(
              key: const Key('activity-tab-view'),
              controller: _tabController,
              children: [
                _buildOverviewTab(
                  context,
                  isInitialLoading: pageView.isInitialLoading,
                  initialError: pageView.initialError,
                ),
                _buildHistoryTab(
                  context,
                  isInitialLoading: pageView.isInitialLoading,
                  initialError: pageView.initialError,
                  filterUpdate: pageView.filterUpdate,
                  hasTaskItems: pageView.hasTaskItems,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(
    BuildContext context, {
    required bool isInitialLoading,
    required Object? initialError,
  }) {
    return AppKeepAlive(
      child: CustomScrollView(
        key: const Key('activity-overview-scroll'),
        controller: _overviewScrollController,
        slivers: [
          if (initialError != null)
            _buildInitialErrorSliver(context, initialError)
          else ...[
            ActivityLiveQueueSliver(
              isInitialLoading: isInitialLoading,
              onViewHistory: () => _selectTab(1),
            ),
            ActivityExecutableJobsSliver(
              isInitialLoading: isInitialLoading,
              onTriggerJob: _triggerJob,
              onEditSchedule: _editJobSchedule,
            ),
          ],
          ...bottomSafeAreaSliver(context),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(
    BuildContext context, {
    required bool isInitialLoading,
    required Object? initialError,
    required FilterUpdateState filterUpdate,
    required bool hasTaskItems,
  }) {
    return AppKeepAlive(
      child: AppFixedHeaderLayout(
        header: Padding(
          key: const Key('activity-history-filter-header'),
          padding: EdgeInsets.only(bottom: context.appSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ActivityTaskFilterBar(),
              AppFilterUpdateBar(
                state: filterUpdate,
                hasPreviousItems: hasTaskItems,
                onRetry: _notifier.refreshTaskHistory,
              ),
            ],
          ),
        ),
        child: AppFilterResultLoadingOverlay(
          isLoading: filterUpdate.isLoading,
          hasPreviousItems: hasTaskItems,
          child: AppPagedLoadMoreScope(
            canLoadMore: () =>
                ref
                    .read(activityCenterProvider)
                    .value
                    ?.taskPaged
                    .canAutoLoadMore ??
                false,
            onLoadMore: _notifier.loadMoreTasks,
            child: CustomScrollView(
              key: const Key('activity-history-scroll'),
              controller: _historyScrollController,
              slivers: [
                if (initialError != null)
                  _buildInitialErrorSliver(context, initialError)
                else ...[
                  _HistoryRunsSliver(isInitialLoading: isInitialLoading),
                  if (!isInitialLoading) const _HistoryLoadMoreFooterSliver(),
                ],
                ...bottomSafeAreaSliver(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInitialErrorSliver(BuildContext context, Object error) {
    final l10n = AppLocalizations.of(context);
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.activityCenterTitle, style: context.appText.bodyBold),
          SizedBox(height: context.appSpacing.lg),
          AppErrorState(
            key: const Key('activity-initial-error'),
            title: l10n.baseActionFailed,
            message: apiErrorMessage(
              error,
              fallback: l10n.errorActivityLoadFailed,
              l10n: l10n,
            ),
            onRetry: _notifier.reloadAll,
            retryKey: const Key('activity-initial-retry-button'),
          ),
        ],
      ),
    );
  }
}

class _ActivityCommandBar extends ConsumerWidget {
  const _ActivityCommandBar({
    required this.selectedTabIndex,
    required this.isInitialLoading,
    required this.onTabChanged,
  });

  final int selectedTabIndex;
  final bool isInitialLoading;
  final ValueChanged<int> onTabChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final telemetry = ref.watch(
      activityCenterProvider.select((async) {
        final s = async.value;
        if (s == null) {
          return (activeCount: 0, attentionCount: 0, totalJobs: 0);
        }
        final jobs = visibleActivityJobs(s.jobs, statsEnabled: statsEnabled);
        return (
          activeCount: s.activeTaskRuns.length,
          attentionCount: jobs.where((job) => job.needsAttention).length,
          totalJobs: jobs.length,
        );
      }),
    );

    final switcher = AppSegmentedControl<int>(
      key: const Key('activity-tabs'),
      selected: selectedTabIndex,
      onChanged: onTabChanged,
      size: AppSegmentedSize.regular,
      layout: AppSegmentedLayout.scrollable,
      items: [
        AppSegmentedItem<int>(
          value: 0,
          key: const Key('activity-tab-overview'),
          icon: const Icon(Icons.bolt_rounded),
          label: l10n.activityTabOverview,
        ),
        AppSegmentedItem<int>(
          value: 1,
          key: const Key('activity-tab-history'),
          icon: const Icon(Icons.history_rounded),
          label: l10n.activityTabHistory,
        ),
      ],
    );

    final hasTelemetry =
        !isInitialLoading &&
        (telemetry.activeCount > 0 ||
            telemetry.attentionCount > 0 ||
            telemetry.totalJobs > 0);
    final dotSize = spacing.xs + spacing.xs / 2;

    final telemetryStrip = hasTelemetry
        ? Wrap(
            key: const Key('activity-command-telemetry'),
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (telemetry.activeCount > 0)
                AppPill(
                  label: l10n.activityStatusRunningCount(telemetry.activeCount),
                  tone: AppPillTone.info,
                  size: AppPillSize.prominent,
                  emphasis: AppPillEmphasis.medium,
                  leading: Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: context.appTextPalette.info,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (telemetry.attentionCount > 0)
                AppPill(
                  label: l10n.activityStatusAttentionCount(
                    telemetry.attentionCount,
                  ),
                  tone: AppPillTone.error,
                  size: AppPillSize.prominent,
                  emphasis: AppPillEmphasis.medium,
                  leading: const Icon(Icons.error_outline_rounded),
                ),
              if (telemetry.totalJobs > 0)
                Padding(
                  padding: EdgeInsets.only(left: spacing.xs),
                  child: Text(
                    l10n.activityTotalJobsCount(telemetry.totalJobs),
                    style: context.appText.captionMuted,
                  ),
                ),
            ],
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              switcher,
              if (telemetryStrip != null) ...[
                SizedBox(height: spacing.sm),
                telemetryStrip,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [switcher, const Spacer(), ?telemetryStrip],
        );
      },
    );
  }
}

class _HistoryRunsSliver extends ConsumerWidget {
  const _HistoryRunsSliver({required this.isInitialLoading});

  final bool isInitialLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (isInitialLoading) {
      final placeholders = taskRunPlaceholders(
        count: 3,
        finished: false,
        l10n: l10n,
      );
      return AppSkeletonizer.sliver(
        enabled: true,
        child: _buildGroupedList(context, placeholders, highlightedId: null),
      );
    }

    final view = ref.watch(
      activityCenterProvider.select((v) {
        final s = v.value;
        return (
          runs: s?.taskPaged.items ?? const <TaskRunDto>[],
          highlightedId: s?.highlightedTaskRunId,
          filterFailed: s?.taskPaged.filterUpdate.hasFailed ?? false,
        );
      }),
    );
    if (view.runs.isEmpty) {
      return SliverToBoxAdapter(
        child: view.filterFailed
            ? const SizedBox.shrink()
            : AppEmptyState(message: l10n.activityEmptyTasksFiltered),
      );
    }
    return _buildGroupedList(
      context,
      view.runs,
      highlightedId: view.highlightedId,
    );
  }

  Widget _buildGroupedList(
    BuildContext context,
    List<TaskRunDto> runs, {
    required int? highlightedId,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final groups = _groupConsecutiveRunsByDay(runs);
    final dividerIndent = spacing.lg + spacing.xxl + spacing.md;

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final group = groups[index];
          final dateTitle = group.day == null
              ? l10n.activityTimeUnknown
              : activityDateGroupLabel(group.day!, l10n);
          final failedCount = group.runs
              .where((r) => r.state == 'failed')
              .length;
          final warningCount = group.runs
              .where((r) => r.state != 'failed' && r.hasWarning)
              .length;
          final metaParts = <String>[
            l10n.activityHistoryGroupCount(group.runs.length),
            if (failedCount > 0) l10n.activityHistoryFailedCount(failedCount),
            if (warningCount > 0)
              l10n.activityHistoryWarningCount(warningCount),
          ];

          return Padding(
            padding: EdgeInsets.only(
              bottom: index == groups.length - 1 ? 0 : spacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: spacing.xs,
                    right: spacing.xs,
                    bottom: spacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          dateTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.captionMid.copyWith(
                            color: context.appTextPalette.secondary,
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Text(
                        metaParts.join(' · '),
                        style: context.appText.captionMuted,
                      ),
                    ],
                  ),
                ),
                AppSettingsGroup(
                  dividerIndent: dividerIndent,
                  children: [
                    for (final run in group.runs)
                      RepaintBoundary(
                        child: ActivityTaskRunCard(
                          taskRun: run,
                          highlighted: highlightedId == run.id,
                          embedded: true,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
        childCount: groups.length,
        addAutomaticKeepAlives: false,
      ),
    );
  }
}

class _HistoryDayGroup {
  const _HistoryDayGroup({required this.day, required this.runs});

  final DateTime? day;
  final List<TaskRunDto> runs;
}

/// 保持后端排序顺序不变，仅把相邻的同一自然日记录合并成日分组卡片。
List<_HistoryDayGroup> _groupConsecutiveRunsByDay(List<TaskRunDto> runs) {
  final groups = <_HistoryDayGroup>[];
  for (final run in runs) {
    final day = activityDayKey(activityTaskRunTimestamp(run));
    if (groups.isNotEmpty && groups.last.day == day) {
      groups.last.runs.add(run);
    } else {
      groups.add(_HistoryDayGroup(day: day, runs: <TaskRunDto>[run]));
    }
  }
  return groups;
}

class _HistoryLoadMoreFooterSliver extends ConsumerWidget {
  const _HistoryLoadMoreFooterSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final footer = ref.watch(
      activityCenterProvider.select((v) {
        final paged = v.value?.taskPaged;
        if ((paged?.items.isEmpty ?? true) &&
            (paged?.filterUpdate.hasFailed ?? false)) {
          return null;
        }
        return (
          isLoading: paged?.isLoadingMore ?? false,
          errorMessage: paged?.loadMoreErrorMessage,
        );
      }),
    );
    if (footer == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final spacing = context.appSpacing;
    final active = footer.isLoading || footer.errorMessage != null;
    return SliverToBoxAdapter(
      child: Column(
        children: [
          SizedBox(height: spacing.lg),
          if (active)
            AppPagedLoadMoreFooter(
              isLoading: footer.isLoading,
              errorMessage: footer.errorMessage,
              onRetry: () =>
                  ref.read(activityCenterProvider.notifier).loadMoreTasks(),
            ),
          SizedBox(height: spacing.xl),
        ],
      ),
    );
  }
}
