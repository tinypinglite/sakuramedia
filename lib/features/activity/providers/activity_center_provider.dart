import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

const Object _unset = Object();

enum ActivityTaskSortField {
  startedAt('started_at'),
  createdAt('created_at'),
  updatedAt('updated_at');

  const ActivityTaskSortField(this.apiKey);

  final String apiKey;

  String label(AppLocalizations l10n) => switch (this) {
    startedAt => l10n.activitySortStartedAt,
    createdAt => l10n.activitySortCreatedAt,
    updatedAt => l10n.activitySortUpdatedAt,
  };
}

@immutable
class ActivityTaskFilterState {
  const ActivityTaskFilterState({
    this.state,
    this.taskKey,
    this.triggerType,
    this.sortField = ActivityTaskSortField.startedAt,
    this.sortDirection = SortDirection.desc,
  });

  static const initial = ActivityTaskFilterState();

  final String? state;
  final String? taskKey;
  final String? triggerType;
  final ActivityTaskSortField sortField;
  final SortDirection sortDirection;

  String get sortApiValue => '${sortField.apiKey}:${sortDirection.apiValue}';

  bool get hasActiveFilters =>
      state != null || taskKey != null || triggerType != null;

  /// 默认只查操作类记录；按任务或触发来源筛选时切全量。
  String get taskRunScope => taskKey == null && triggerType == null
      ? ActivityTaskRunScope.operations
      : ActivityTaskRunScope.all;

  ActivityTaskFilterState resetFilters() => ActivityTaskFilterState(
    sortField: sortField,
    sortDirection: sortDirection,
  );

  ActivityTaskFilterState copyWith({
    Object? state = _unset,
    Object? taskKey = _unset,
    Object? triggerType = _unset,
    ActivityTaskSortField? sortField,
    SortDirection? sortDirection,
  }) {
    return ActivityTaskFilterState(
      state: identical(state, _unset) ? this.state : state as String?,
      taskKey: identical(taskKey, _unset) ? this.taskKey : taskKey as String?,
      triggerType: identical(triggerType, _unset)
          ? this.triggerType
          : triggerType as String?,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ActivityTaskFilterState &&
      other.state == state &&
      other.taskKey == taskKey &&
      other.triggerType == triggerType &&
      other.sortField == sortField &&
      other.sortDirection == sortDirection;

  @override
  int get hashCode =>
      Object.hash(state, taskKey, triggerType, sortField, sortDirection);
}

@immutable
class ActivityCenterState {
  const ActivityCenterState({
    this.isInitialLoading = false,
    this.initialErrorMessage,
    this.taskFilter = ActivityTaskFilterState.initial,
    this.taskPaged = const PagedListState<TaskRunDto>(),
    this.activeTaskRuns = const [],
    this.jobs = const [],
    this.isLoadingJobs = false,
    this.jobErrorMessage,
    this.triggeringTaskKeys = const {},
    this.highlightedTaskRunId,
  });

  static const initial = ActivityCenterState();

  final bool isInitialLoading;
  final String? initialErrorMessage;
  final ActivityTaskFilterState taskFilter;
  final PagedListState<TaskRunDto> taskPaged;
  final List<TaskRunDto> activeTaskRuns;
  final List<JobMetadataDto> jobs;
  final bool isLoadingJobs;
  final String? jobErrorMessage;
  final Set<String> triggeringTaskKeys;
  final int? highlightedTaskRunId;

  FilterUpdateState get taskFilterUpdate => taskPaged.filterUpdate;
  List<TaskRunDto> get taskRuns => taskPaged.items;
  bool get hasMoreTasks => taskPaged.hasMore;
  bool get isLoadingMoreTasks => taskPaged.isLoadingMore;
  String? get taskLoadMoreErrorMessage => taskPaged.loadMoreErrorMessage;
  int get taskNextPage => taskPaged.currentPage + 1;

  bool get canAutoLoadMoreTasks =>
      !isInitialLoading &&
      initialErrorMessage == null &&
      taskPaged.canAutoLoadMore;

  /// 任务 key → 展示名（优先运行记录名称，其次任务定义 cliHelp，最后回退 key）。
  Map<String, String> get knownTaskKeyLabels {
    final names = <String, String>{};
    void register(String key, String? name) {
      final k = key.trim();
      if (k.isEmpty) return;
      final label = name?.trim() ?? '';
      names.putIfAbsent(k, () => label);
      if (names[k]!.isEmpty && label.isNotEmpty) {
        names[k] = label;
      }
    }

    for (final run in activeTaskRuns.followedBy(taskRuns)) {
      register(run.taskKey, run.taskName);
    }
    for (final job in jobs) {
      register(job.taskKey, job.lastTaskRun?.taskName ?? job.cliHelp);
    }
    final keys = names.keys.toList()..sort();
    return {for (final k in keys) k: names[k]!.isEmpty ? k : names[k]!};
  }

  ActivityCenterState copyWith({
    bool? isInitialLoading,
    Object? initialErrorMessage = _unset,
    ActivityTaskFilterState? taskFilter,
    PagedListState<TaskRunDto>? taskPaged,
    List<TaskRunDto>? activeTaskRuns,
    List<JobMetadataDto>? jobs,
    bool? isLoadingJobs,
    Object? jobErrorMessage = _unset,
    Set<String>? triggeringTaskKeys,
    Object? highlightedTaskRunId = _unset,
  }) {
    return ActivityCenterState(
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      initialErrorMessage: identical(initialErrorMessage, _unset)
          ? this.initialErrorMessage
          : initialErrorMessage as String?,
      taskFilter: taskFilter ?? this.taskFilter,
      taskPaged: taskPaged ?? this.taskPaged,
      activeTaskRuns: activeTaskRuns ?? this.activeTaskRuns,
      jobs: jobs ?? this.jobs,
      isLoadingJobs: isLoadingJobs ?? this.isLoadingJobs,
      jobErrorMessage: identical(jobErrorMessage, _unset)
          ? this.jobErrorMessage
          : jobErrorMessage as String?,
      triggeringTaskKeys: triggeringTaskKeys ?? this.triggeringTaskKeys,
      highlightedTaskRunId: identical(highlightedTaskRunId, _unset)
          ? this.highlightedTaskRunId
          : highlightedTaskRunId as int?,
    );
  }

  /// 3 秒轮询快照内容相等时跳过通知，避免无变化重建页面。
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityCenterState &&
          other.isInitialLoading == isInitialLoading &&
          other.initialErrorMessage == initialErrorMessage &&
          other.taskFilter == taskFilter &&
          other.taskPaged == taskPaged &&
          listEquals(other.activeTaskRuns, activeTaskRuns) &&
          listEquals(other.jobs, jobs) &&
          other.isLoadingJobs == isLoadingJobs &&
          other.jobErrorMessage == jobErrorMessage &&
          setEquals(other.triggeringTaskKeys, triggeringTaskKeys) &&
          other.highlightedTaskRunId == highlightedTaskRunId;

  @override
  int get hashCode => Object.hashAll([
    isInitialLoading,
    initialErrorMessage,
    taskFilter,
    taskPaged,
    Object.hashAll(activeTaskRuns),
    Object.hashAll(jobs),
    isLoadingJobs,
    jobErrorMessage,
    Object.hashAllUnordered(triggeringTaskKeys),
    highlightedTaskRunId,
  ]);
}

final activityCenterProvider =
    AsyncNotifierProvider.autoDispose<ActivityCenter, ActivityCenterState>(
      ActivityCenter.new,
      retry: kNoAsyncNotifierRetry,
    );

class ActivityCenter extends AsyncNotifier<ActivityCenterState>
    with
        PagedAsyncNotifierMixin<ActivityCenterState, TaskRunDto>,
        FilterablePagedAsyncNotifierMixin<
          ActivityCenterState,
          TaskRunDto,
          ActivityTaskFilterState
        > {
  static const _pollingInterval = Duration(seconds: 3);
  static const _slowPollingInterval = Duration(seconds: 30);

  Timer? _pollTimer;
  Timer? _slowPollTimer;
  bool _isPolling = false;
  bool _isSlowPolling = false;
  bool _pollingEnabled = true;
  int _filterEpoch = 0;

  ActivityCenterState get _current =>
      state.value ?? ActivityCenterState.initial;
  ActivityApi get _api => ref.read(activityApiProvider);
  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  int get pageSize => 20;

  @override
  ActivityTaskFilterState get initialFilter => ActivityTaskFilterState.initial;

  @override
  String get initialLoadErrorText => _l10n.errorTaskFilterRefreshFailed;

  @override
  String get loadMoreErrorText => _l10n.errorLoadMoreTasksFailed;

  @override
  String get filterUpdateErrorText => _l10n.errorTaskFilterRefreshFailed;

  @override
  PagedListState<TaskRunDto> pagedOf(ActivityCenterState state) =>
      state.taskPaged;

  @override
  ActivityCenterState applyPaged(
    ActivityCenterState state,
    PagedListState<TaskRunDto> paged,
  ) => state.copyWith(taskPaged: paged);

  @override
  ActivityCenterState applyFilterToState(
    ActivityCenterState state,
    ActivityTaskFilterState filter,
  ) => state.copyWith(taskFilter: filter);

  @override
  Object? itemKeyOf(TaskRunDto item) => item.id;

  @override
  Future<ActivityCenterState> build() async {
    ref.listen(appLanguageControllerProvider, (previous, next) {
      if (previous != next && state.hasValue) {
        refreshJobs();
      }
    });
    ref.onDispose(() {
      _pollTimer?.cancel();
      _slowPollTimer?.cancel();
    });

    final initial = await _loadBootstrap(ActivityCenterState.initial);
    if (ref.mounted) _startPolling();
    return initial;
  }

  Future<ActivityCenterState> _loadBootstrap(ActivityCenterState base) async {
    invalidateInFlightLoadMore();
    try {
      final jobsFuture = _fetchJobs();
      final filter = base.taskFilter;
      final bootstrap = await _api.getBootstrap(
        taskState: filter.state,
        taskKey: filter.taskKey,
        taskTriggerType: filter.triggerType,
        taskSort: filter.sortApiValue,
        taskScope: filter.taskRunScope,
      );
      final jobsResult = await jobsFuture;
      if (!ref.mounted) return base;
      return base.copyWith(
        isInitialLoading: false,
        isLoadingJobs: false,
        initialErrorMessage: null,
        activeTaskRuns: bootstrap.activeTaskRuns,
        taskPaged: PagedListState<TaskRunDto>.fromFirstPage(bootstrap.taskRuns),
        jobs: jobsResult.jobs,
        jobErrorMessage: jobsResult.errorMessage,
      );
    } catch (error) {
      if (!ref.mounted) return base;
      return base.copyWith(
        isInitialLoading: false,
        isLoadingJobs: false,
        initialErrorMessage: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorActivityLoadFailed,
        ),
      );
    }
  }

  void _startPolling() {
    if (!ref.mounted || !_pollingEnabled) return;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollingInterval, (_) => _refreshFromPolling());
    _slowPollTimer?.cancel();
    _slowPollTimer = Timer.periodic(
      _slowPollingInterval,
      (_) => _refreshSlowData(),
    );
  }

  void pausePolling() {
    _pollingEnabled = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _slowPollTimer?.cancel();
    _slowPollTimer = null;
  }

  Future<void> resumePolling() async {
    if (_pollingEnabled) return;
    _pollingEnabled = true;
    if (!ref.mounted || !state.hasValue) return;
    _startPolling();
    await _refreshFromPolling();
  }

  Future<void> reloadAll() async {
    _pollTimer?.cancel();
    _slowPollTimer?.cancel();
    cancelPendingFilter();
    _filterEpoch++;
    invalidateInFlightLoadMore();
    state = AsyncData(
      _current.copyWith(
        isInitialLoading: true,
        isLoadingJobs: true,
        initialErrorMessage: null,
        jobErrorMessage: null,
        taskPaged: _current.taskPaged.copyWith(
          filterUpdate: const FilterUpdateState.idle(),
        ),
      ),
    );
    final next = await _loadBootstrap(_current);
    if (!ref.mounted) return;
    state = AsyncData(next);
    _startPolling();
  }

  Future<void> applyTaskFilter(ActivityTaskFilterState next) {
    if (_current.taskFilter != next) _filterEpoch++;
    return applyFilterState(next);
  }

  Future<void> refreshTaskHistory() {
    _filterEpoch++;
    return retryFilter();
  }

  Future<void> loadMoreTasks() => loadMore();

  @override
  Future<PaginatedResponseDto<TaskRunDto>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final filter = activeFilter;
    final response = await _fetchTaskRunsPage(filter, page, pageSize);
    return PaginatedResponseDto<TaskRunDto>(
      items: page == 1 ? _sortTaskRuns(response.items, filter) : response.items,
      page: response.page,
      pageSize: response.pageSize,
      total: response.total,
      syncedAt: response.syncedAt,
    );
  }

  Future<PaginatedResponseDto<TaskRunDto>> _fetchTaskRunsPage(
    ActivityTaskFilterState filter,
    int page,
    int size,
  ) => _api.getTaskRuns(
    page: page,
    pageSize: size,
    state: filter.state,
    taskKey: filter.taskKey,
    triggerType: filter.triggerType,
    sort: filter.sortApiValue,
    scope: filter.taskRunScope,
  );

  Future<void> refreshJobs() async {
    if (_current.isLoadingJobs) return;
    state = AsyncData(
      _current.copyWith(isLoadingJobs: true, jobErrorMessage: null),
    );
    final result = await _fetchJobs();
    if (!ref.mounted) return;
    state = AsyncData(
      _current.copyWith(
        jobs: result.jobs,
        jobErrorMessage: result.errorMessage,
        isLoadingJobs: false,
      ),
    );
  }

  Future<void> refreshAll() =>
      Future.wait([refreshTaskHistory(), refreshJobs()]);

  Future<ManualJobTriggerResponseDto> triggerJob(
    String taskKey, {
    Map<String, dynamic>? params,
  }) async {
    if (_current.triggeringTaskKeys.contains(taskKey)) {
      throw StateError('job trigger already running');
    }
    state = AsyncData(
      _current.copyWith(
        triggeringTaskKeys: {..._current.triggeringTaskKeys, taskKey},
      ),
    );
    try {
      final response = await _api.triggerJob(taskKey: taskKey, params: params);
      if (ref.mounted) {
        state = AsyncData(
          _current.copyWith(highlightedTaskRunId: response.taskRunId),
        );
        await _refreshFromPolling();
      }
      return response;
    } finally {
      if (ref.mounted) {
        state = AsyncData(
          _current.copyWith(
            triggeringTaskKeys: {..._current.triggeringTaskKeys}
              ..remove(taskKey),
          ),
        );
      }
    }
  }

  Future<({List<JobMetadataDto> jobs, String? errorMessage})>
  _fetchJobs() async {
    try {
      return (jobs: await _api.getJobs(), errorMessage: null);
    } catch (error) {
      if (!ref.mounted) {
        return (jobs: const <JobMetadataDto>[], errorMessage: null);
      }
      return (
        jobs: const <JobMetadataDto>[],
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorExecutableTaskLoadFailed,
        ),
      );
    }
  }

  Future<void> _refreshSlowData() async {
    if (!ref.mounted || !_pollingEnabled || !state.hasValue || _isSlowPolling) {
      return;
    }
    _isSlowPolling = true;
    try {
      final result = await _fetchJobs();
      if (!ref.mounted || !_pollingEnabled) return;
      final now = _current;
      state = AsyncData(
        now.copyWith(
          jobs: result.jobs.isEmpty && result.errorMessage != null
              ? now.jobs
              : result.jobs,
          jobErrorMessage: result.errorMessage,
        ),
      );
    } finally {
      _isSlowPolling = false;
    }
  }

  Future<void> _refreshFromPolling() async {
    if (!ref.mounted || !_pollingEnabled || !state.hasValue || _isPolling) {
      return;
    }
    _isPolling = true;
    final epoch = _filterEpoch;
    try {
      final filter = _current.taskFilter;
      final (taskResponse, activeTaskRuns) = await (
        _fetchTaskRunsPage(filter, 1, pageSize),
        _api.getActiveTaskRuns(),
      ).wait;
      if (!ref.mounted || !_pollingEnabled) return;
      final now = _current;
      if (epoch != _filterEpoch || !now.taskFilterUpdate.isIdle) {
        state = AsyncData(now.copyWith(activeTaskRuns: activeTaskRuns));
        return;
      }
      final PagedListState<TaskRunDto> nextPaged;
      if (now.taskPaged.currentPage > 1) {
        // 已翻页时只就地更新已加载条目，避免截断后续页导致滚动回弹。
        final freshById = {
          for (final item in taskResponse.items) item.id: item,
        };
        nextPaged = freshById.isEmpty
            ? now.taskPaged
            : now.taskPaged.copyWith(
                items: [
                  for (final item in now.taskRuns) freshById[item.id] ?? item,
                ],
              );
      } else {
        final sortedItems = _sortTaskRuns(taskResponse.items, filter);
        nextPaged = now.taskPaged.copyWith(
          items: sortedItems,
          currentPage: taskResponse.page,
          total: taskResponse.total,
          hasMore: sortedItems.length < taskResponse.total,
          loadMoreErrorMessage: null,
        );
      }
      state = AsyncData(
        now.copyWith(activeTaskRuns: activeTaskRuns, taskPaged: nextPaged),
      );
    } catch (_) {
      // 轮询失败保持上次快照，等待下一周期重试。
    } finally {
      _isPolling = false;
    }
  }

  List<TaskRunDto> _sortTaskRuns(
    List<TaskRunDto> items,
    ActivityTaskFilterState filter,
  ) {
    final sorted = items
        .where(
          (item) =>
              (filter.state == null || filter.state == item.state) &&
              (filter.taskKey == null || filter.taskKey == item.taskKey) &&
              (filter.triggerType == null ||
                  filter.triggerType == item.triggerType),
        )
        .toList();
    int timestamp(TaskRunDto item) => switch (filter.sortField) {
      ActivityTaskSortField.startedAt =>
        item.startedAt?.millisecondsSinceEpoch ?? 0,
      ActivityTaskSortField.createdAt =>
        item.createdAt?.millisecondsSinceEpoch ?? 0,
      ActivityTaskSortField.updatedAt =>
        item.updatedAt?.millisecondsSinceEpoch ?? 0,
    };
    final factor = filter.sortDirection == SortDirection.desc ? -1 : 1;
    sorted.sort((a, b) => timestamp(a).compareTo(timestamp(b)) * factor);
    return sorted;
  }
}
