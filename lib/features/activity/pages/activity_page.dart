import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_executable_jobs_section.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_filter_bar.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/features/activity/widgets/job_params_dialog.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 任务中心：概览（活动任务 + 可执行任务）与任务历史两个 Tab。
class DesktopActivityPage extends ConsumerStatefulWidget {
  const DesktopActivityPage({super.key});

  @override
  ConsumerState<DesktopActivityPage> createState() =>
      _DesktopActivityPageState();
}

class _DesktopActivityPageState extends ConsumerState<DesktopActivityPage>
    with SingleTickerProviderStateMixin {
  late final _tabController = TabController(length: 2, vsync: this);
  final _overviewScrollController = ScrollController();
  final _historyScrollController = ScrollController();
  bool? _isPageVisible;

  ActivityCenter get _notifier => ref.read(activityCenterProvider.notifier);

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
    _tabController.dispose();
    _overviewScrollController.dispose();
    _historyScrollController.dispose();
    super.dispose();
  }

  Future<void> _triggerJob(JobMetadataDto job) async {
    final l10n = AppLocalizations.of(context);
    try {
      Map<String, dynamic>? params;
      if (job.paramsSchema != null) {
        params = await showJobParamsDialog(context, job: job);
        if (!mounted || params == null) return;
      }
      await _notifier.triggerJob(job.taskKey, params: params);
      if (mounted) {
        showToast(l10n.activityJobSubmitted, tone: AppToastTone.success);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException &&
          error.statusCode == 409 &&
          error.error?.code == 'task_conflict') {
        showToast(l10n.activityJobAlreadyRunning, tone: AppToastTone.info);
        return;
      }
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.activityJobSubmitFailed,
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
          filterUpdate: s?.taskFilterUpdate ?? const FilterUpdateState.idle(),
          hasTaskItems: s?.taskRuns.isNotEmpty ?? false,
          isInitialLoading: async.isLoading || (s?.isInitialLoading ?? false),
          initialError: s?.initialErrorMessage,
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

    final l10n = AppLocalizations.of(context);
    return AppPageRefreshScope(
      onRefresh: _notifier.refreshAll,
      child: Column(
        key: const Key('desktop-activity-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTabBar(
            key: const Key('activity-tabs'),
            controller: _tabController,
            tabs: [
              Tab(
                key: const Key('activity-tab-overview'),
                text: l10n.activityTabOverview,
              ),
              Tab(
                key: const Key('activity-tab-history'),
                text: l10n.activityTabHistory,
              ),
            ],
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
    required String? initialError,
  }) {
    return AppKeepAlive(
      child: CustomScrollView(
        key: const Key('activity-overview-scroll'),
        controller: _overviewScrollController,
        slivers: [
          if (initialError != null)
            _buildInitialErrorSliver(context, initialError)
          else ...[
            _ActiveRunsSliver(isInitialLoading: isInitialLoading),
            ActivityExecutableJobsSliver(
              isInitialLoading: isInitialLoading,
              onTriggerJob: _triggerJob,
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
    required String? initialError,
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
                ref.read(activityCenterProvider).value?.canAutoLoadMoreTasks ??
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

  Widget _buildInitialErrorSliver(BuildContext context, String message) {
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
            message: message,
            onRetry: _notifier.reloadAll,
            retryKey: const Key('activity-initial-retry-button'),
          ),
        ],
      ),
    );
  }
}

class _ActiveRunsSliver extends ConsumerWidget {
  const _ActiveRunsSliver({required this.isInitialLoading});

  final bool isInitialLoading;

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
    final section = SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.activityActiveTasks, style: context.appText.bodyBold),
          SizedBox(height: spacing.lg),
          for (var i = 0; i < runs.length; i++) ...[
            RepaintBoundary(
              child: ActivityTaskRunCard(
                taskRun: runs[i],
                highlighted: highlightedId == runs[i].id,
              ),
            ),
            if (i < runs.length - 1) SizedBox(height: spacing.md),
          ],
          SizedBox(height: spacing.xl),
        ],
      ),
    );
    return isInitialLoading
        ? AppSkeletonizer.sliver(enabled: true, child: section)
        : section;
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
        child: _buildList(context, placeholders, highlightedId: null),
      );
    }

    final view = ref.watch(
      activityCenterProvider.select((v) {
        final s = v.value;
        return (
          runs: s?.taskRuns ?? const <TaskRunDto>[],
          highlightedId: s?.highlightedTaskRunId,
          filterFailed: s?.taskFilterUpdate.hasFailed ?? false,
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
    return _buildList(context, view.runs, highlightedId: view.highlightedId);
  }

  Widget _buildList(
    BuildContext context,
    List<TaskRunDto> runs, {
    required int? highlightedId,
  }) {
    final spacing = context.appSpacing.md;
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => Padding(
          padding: EdgeInsets.only(
            bottom: index == runs.length - 1 ? 0 : spacing,
          ),
          child: RepaintBoundary(
            child: ActivityTaskRunCard(
              taskRun: runs[index],
              highlighted: highlightedId == runs[index].id,
            ),
          ),
        ),
        childCount: runs.length,
        addAutomaticKeepAlives: false,
      ),
    );
  }
}

class _HistoryLoadMoreFooterSliver extends ConsumerWidget {
  const _HistoryLoadMoreFooterSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final footer = ref.watch(
      activityCenterProvider.select((v) {
        final s = v.value;
        if ((s?.taskRuns.isEmpty ?? true) &&
            (s?.taskFilterUpdate.hasFailed ?? false)) {
          return null;
        }
        return (
          isLoading: s?.isLoadingMoreTasks ?? false,
          errorMessage: s?.taskLoadMoreErrorMessage,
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
