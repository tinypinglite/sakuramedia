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
    this.taskFilterUpdate = const FilterUpdateState.idle(),
    this.activeTaskRuns = const [],
    this.taskRuns = const [],
    this.jobs = const [],
    this.hasMoreTasks = true,
    this.isLoadingMoreTasks = false,
    this.isLoadingJobs = false,
    this.taskLoadMoreErrorMessage,
    this.jobErrorMessage,
    this.triggeringTaskKeys = const {},
    this.highlightedTaskRunId,
    this.taskNextPage = 1,
  });

  static const initial = ActivityCenterState();

  final bool isInitialLoading;
  final String? initialErrorMessage;
  final ActivityTaskFilterState taskFilter;
  final FilterUpdateState taskFilterUpdate;
  final List<TaskRunDto> activeTaskRuns;
  final List<TaskRunDto> taskRuns;
  final List<JobMetadataDto> jobs;
  final bool hasMoreTasks;
  final bool isLoadingMoreTasks;
  final bool isLoadingJobs;
  final String? taskLoadMoreErrorMessage;
  final String? jobErrorMessage;
  final Set<String> triggeringTaskKeys;
  final int? highlightedTaskRunId;
  final int taskNextPage;

  bool get canAutoLoadMoreTasks =>
      !isInitialLoading &&
      initialErrorMessage == null &&
      taskFilterUpdate.isIdle &&
      hasMoreTasks &&
      !isLoadingMoreTasks &&
      taskLoadMoreErrorMessage == null;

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

    for (final run in [...activeTaskRuns, ...taskRuns]) {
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
    FilterUpdateState? taskFilterUpdate,
    List<TaskRunDto>? activeTaskRuns,
    List<TaskRunDto>? taskRuns,
    List<JobMetadataDto>? jobs,
    bool? hasMoreTasks,
    bool? isLoadingMoreTasks,
    bool? isLoadingJobs,
    Object? taskLoadMoreErrorMessage = _unset,
    Object? jobErrorMessage = _unset,
    Set<String>? triggeringTaskKeys,
    Object? highlightedTaskRunId = _unset,
    int? taskNextPage,
  }) {
    return ActivityCenterState(
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      initialErrorMessage: identical(initialErrorMessage, _unset)
          ? this.initialErrorMessage
          : initialErrorMessage as String?,
      taskFilter: taskFilter ?? this.taskFilter,
      taskFilterUpdate: taskFilterUpdate ?? this.taskFilterUpdate,
      activeTaskRuns: activeTaskRuns ?? this.activeTaskRuns,
      taskRuns: taskRuns ?? this.taskRuns,
      jobs: jobs ?? this.jobs,
      hasMoreTasks: hasMoreTasks ?? this.hasMoreTasks,
      isLoadingMoreTasks: isLoadingMoreTasks ?? this.isLoadingMoreTasks,
      isLoadingJobs: isLoadingJobs ?? this.isLoadingJobs,
      taskLoadMoreErrorMessage: identical(taskLoadMoreErrorMessage, _unset)
          ? this.taskLoadMoreErrorMessage
          : taskLoadMoreErrorMessage as String?,
      jobErrorMessage: identical(jobErrorMessage, _unset)
          ? this.jobErrorMessage
          : jobErrorMessage as String?,
      triggeringTaskKeys: triggeringTaskKeys ?? this.triggeringTaskKeys,
      highlightedTaskRunId: identical(highlightedTaskRunId, _unset)
          ? this.highlightedTaskRunId
          : highlightedTaskRunId as int?,
      taskNextPage: taskNextPage ?? this.taskNextPage,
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
          other.taskFilterUpdate == taskFilterUpdate &&
          listEquals(other.activeTaskRuns, activeTaskRuns) &&
          listEquals(other.taskRuns, taskRuns) &&
          listEquals(other.jobs, jobs) &&
          other.hasMoreTasks == hasMoreTasks &&
          other.isLoadingMoreTasks == isLoadingMoreTasks &&
          other.isLoadingJobs == isLoadingJobs &&
          other.taskLoadMoreErrorMessage == taskLoadMoreErrorMessage &&
          other.jobErrorMessage == jobErrorMessage &&
          setEquals(other.triggeringTaskKeys, triggeringTaskKeys) &&
          other.highlightedTaskRunId == highlightedTaskRunId &&
          other.taskNextPage == taskNextPage;

  @override
  int get hashCode => Object.hashAll([
    isInitialLoading,
    initialErrorMessage,
    taskFilter,
    taskFilterUpdate,
    Object.hashAll(activeTaskRuns),
    Object.hashAll(taskRuns),
    Object.hashAll(jobs),
    hasMoreTasks,
    isLoadingMoreTasks,
    isLoadingJobs,
    taskLoadMoreErrorMessage,
    jobErrorMessage,
    Object.hashAllUnordered(triggeringTaskKeys),
    highlightedTaskRunId,
    taskNextPage,
  ]);
}

final activityCenterProvider =
    AsyncNotifierProvider.autoDispose<ActivityCenter, ActivityCenterState>(
      ActivityCenter.new,
      retry: kNoAsyncNotifierRetry,
    );

class ActivityCenter extends AsyncNotifier<ActivityCenterState> {
  static const _pageSize = 20;
  static const _pollingInterval = Duration(seconds: 3);
  static const _slowPollingInterval = Duration(seconds: 30);

  Timer? _pollTimer;
  Timer? _slowPollTimer;
  bool _isPolling = false;
  bool _isSlowPolling = false;
  bool _pollingEnabled = true;
  final _filterRequests = DebouncedLatestRequest();
  int _filterGeneration = 0;

  ActivityCenterState get _current =>
      state.value ?? ActivityCenterState.initial;
  ActivityApi get _api => ref.read(activityApiProvider);
  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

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
      _filterRequests.dispose();
    });

    final initial = await _loadBootstrap(ActivityCenterState.initial);
    if (ref.mounted) _startPolling();
    return initial;
  }

  Future<ActivityCenterState> _loadBootstrap(ActivityCenterState base) async {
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
        taskRuns: bootstrap.taskRuns.items,
        taskNextPage: bootstrap.taskRuns.page + 1,
        hasMoreTasks:
            bootstrap.taskRuns.items.length < bootstrap.taskRuns.total,
        taskLoadMoreErrorMessage: null,
        jobs: jobsResult.jobs,
        jobErrorMessage: jobsResult.errorMessage,
      );
    } catch (error) {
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
    _filterRequests.cancel();
    _filterGeneration++;
    state = AsyncData(
      _current.copyWith(
        isInitialLoading: true,
        isLoadingJobs: true,
        initialErrorMessage: null,
        jobErrorMessage: null,
        taskFilterUpdate: const FilterUpdateState.idle(),
      ),
    );
    final next = await _loadBootstrap(_current);
    if (!ref.mounted) return;
    state = AsyncData(next);
    _startPolling();
  }

  Future<void> applyTaskFilter(ActivityTaskFilterState next) {
    if (_current.taskFilter == next) return Future.value();
    _filterGeneration++;
    state = AsyncData(
      _current.copyWith(
        taskFilter: next,
        taskFilterUpdate: const FilterUpdateState.waiting(),
        isLoadingMoreTasks: false,
        taskLoadMoreErrorMessage: null,
      ),
    );
    return _filterRequests.schedule(_refreshTaskHistory);
  }

  Future<void> refreshTaskHistory() {
    _filterGeneration++;
    state = AsyncData(
      _current.copyWith(
        isLoadingMoreTasks: false,
        taskFilterUpdate: const FilterUpdateState.loading(),
        taskLoadMoreErrorMessage: null,
      ),
    );
    return _filterRequests.runNow(_refreshTaskHistory);
  }

  Future<void> _refreshTaskHistory(int requestId) async {
    if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
    final filter = _current.taskFilter;
    state = AsyncData(
      _current.copyWith(taskFilterUpdate: const FilterUpdateState.loading()),
    );
    try {
      final response = await _fetchTaskRunsPage(filter, page: 1);
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final tasks = _sortTaskRuns(response.items, filter);
      state = AsyncData(
        _current.copyWith(
          taskRuns: tasks,
          taskNextPage: response.page + 1,
          hasMoreTasks: tasks.length < response.total,
          taskLoadMoreErrorMessage: null,
          taskFilterUpdate: const FilterUpdateState.idle(),
        ),
      );
    } catch (error) {
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final message = ref.apiErrorMessage(
        error,
        fallback: _l10n.errorTaskFilterRefreshFailed,
      );
      state = AsyncData(
        _current.copyWith(taskFilterUpdate: FilterUpdateState.failed(message)),
      );
    }
  }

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

  Future<void> loadMoreTasks() async {
    final now = _current;
    if (now.isLoadingMoreTasks ||
        !now.taskFilterUpdate.isIdle ||
        !now.hasMoreTasks) {
      return;
    }
    state = AsyncData(
      now.copyWith(isLoadingMoreTasks: true, taskLoadMoreErrorMessage: null),
    );
    final generation = _filterGeneration;
    final filter = now.taskFilter;
    try {
      final response = await _fetchTaskRunsPage(filter, page: now.taskNextPage);
      if (!ref.mounted || generation != _filterGeneration) return;
      final existingIds = {for (final item in _current.taskRuns) item.id};
      final merged = _sortTaskRuns([
        ..._current.taskRuns,
        ...response.items.where((item) => existingIds.add(item.id)),
      ], filter);
      state = AsyncData(
        _current.copyWith(
          taskRuns: merged,
          taskNextPage: response.page + 1,
          hasMoreTasks: merged.length < response.total,
          taskLoadMoreErrorMessage: null,
          isLoadingMoreTasks: false,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _filterGeneration) return;
      state = AsyncData(
        _current.copyWith(
          taskLoadMoreErrorMessage: ref.apiErrorMessage(
            error,
            fallback: _l10n.errorLoadMoreTasksFailed,
          ),
          isLoadingMoreTasks: false,
        ),
      );
    }
  }

  Future<PaginatedResponseDto<TaskRunDto>> _fetchTaskRunsPage(
    ActivityTaskFilterState filter, {
    required int page,
  }) => _api.getTaskRuns(
    page: page,
    pageSize: _pageSize,
    state: filter.state,
    taskKey: filter.taskKey,
    triggerType: filter.triggerType,
    sort: filter.sortApiValue,
    scope: filter.taskRunScope,
  );

  Future<({List<JobMetadataDto> jobs, String? errorMessage})>
  _fetchJobs() async {
    try {
      return (jobs: await _api.getJobs(), errorMessage: null);
    } catch (error) {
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
    final generation = _filterGeneration;
    try {
      final filter = _current.taskFilter;
      final (taskResponse, activeTaskRuns) = await (
        _fetchTaskRunsPage(filter, page: 1),
        _api.getActiveTaskRuns(),
      ).wait;
      if (!ref.mounted || !_pollingEnabled) return;
      final now = _current;
      if (generation != _filterGeneration || !now.taskFilterUpdate.isIdle) {
        state = AsyncData(now.copyWith(activeTaskRuns: activeTaskRuns));
        return;
      }
      if (now.taskNextPage > 2) {
        // 已翻页时只就地更新已加载条目，避免截断后续页导致滚动回弹。
        final freshById = {
          for (final item in taskResponse.items) item.id: item,
        };
        final patched = freshById.isEmpty
            ? now.taskRuns
            : [for (final item in now.taskRuns) freshById[item.id] ?? item];
        state = AsyncData(
          now.copyWith(activeTaskRuns: activeTaskRuns, taskRuns: patched),
        );
        return;
      }
      state = AsyncData(
        now.copyWith(
          activeTaskRuns: activeTaskRuns,
          taskRuns: _sortTaskRuns(taskResponse.items, filter),
          taskNextPage: taskResponse.page + 1,
          hasMoreTasks: taskResponse.items.length < taskResponse.total,
          taskLoadMoreErrorMessage: null,
        ),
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

/// 单个任务的全量运行记录（历史弹层）。
@immutable
class TaskRunHistoryState {
  const TaskRunHistoryState({
    required this.paged,
    this.isRefreshing = false,
    this.refreshErrorMessage,
  });

  final PagedListState<TaskRunDto> paged;
  final bool isRefreshing;
  final String? refreshErrorMessage;

  List<TaskRunDto> get runs => paged.items;
  int get nextPage => paged.currentPage + 1;
  bool get hasMore => paged.hasMore;
  bool get isLoadingMore => paged.isLoadingMore;
  String? get loadMoreErrorMessage => paged.loadMoreErrorMessage;
  bool get canAutoLoadMore => !isRefreshing && paged.canAutoLoadMore;

  TaskRunHistoryState copyWith({
    PagedListState<TaskRunDto>? paged,
    bool? isRefreshing,
    Object? refreshErrorMessage = _unset,
  }) => TaskRunHistoryState(
    paged: paged ?? this.paged,
    isRefreshing: isRefreshing ?? this.isRefreshing,
    refreshErrorMessage: identical(refreshErrorMessage, _unset)
        ? this.refreshErrorMessage
        : refreshErrorMessage as String?,
  );
}

final taskRunHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<TaskRunHistory, TaskRunHistoryState, String>(
      TaskRunHistory.new,
      retry: kNoAsyncNotifierRetry,
    );

class TaskRunHistory extends AsyncNotifier<TaskRunHistoryState>
    with PagedAsyncNotifierMixin<TaskRunHistoryState, TaskRunDto> {
  TaskRunHistory(this.taskKey);

  final String taskKey;

  @override
  int get pageSize => 20;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorTaskFilterRefreshFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreTasksFailed;

  @override
  Future<TaskRunHistoryState> build() async {
    attachDisposeGuard();
    return TaskRunHistoryState(paged: await loadInitialPage());
  }

  @override
  PagedListState<TaskRunDto> pagedOf(TaskRunHistoryState state) => state.paged;

  @override
  TaskRunHistoryState applyPaged(
    TaskRunHistoryState state,
    PagedListState<TaskRunDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  Object? itemKeyOf(TaskRunDto item) => item.id;

  @override
  Future<String?> refresh() async {
    final now = state.value;
    if (now == null || now.isRefreshing || now.isLoadingMore) return null;
    state = AsyncData(
      now.copyWith(isRefreshing: true, refreshErrorMessage: null),
    );
    final errorMessage = await super.refresh();
    if (ref.mounted && state.value != null) {
      state = AsyncData(
        state.value!.copyWith(
          isRefreshing: false,
          refreshErrorMessage: errorMessage,
        ),
      );
    }
    return errorMessage;
  }

  @override
  Future<PaginatedResponseDto<TaskRunDto>> fetchPage(int page, int pageSize) =>
      ref
          .read(activityApiProvider)
          .getTaskRuns(
            page: page,
            pageSize: pageSize,
            taskKey: taskKey,
            scope: ActivityTaskRunScope.all,
            sort: 'started_at:desc',
          );
}
