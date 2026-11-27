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
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

const Object _unset = Object();

class ActivityNotificationFilterState {
  const ActivityNotificationFilterState({this.category});

  // 默认不限分类（「全部」）。
  static const ActivityNotificationFilterState initial =
      ActivityNotificationFilterState();

  final String? category;

  ActivityNotificationFilterState copyWith({Object? category = _unset}) {
    return ActivityNotificationFilterState(
      category: identical(category, _unset)
          ? this.category
          : category as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActivityNotificationFilterState &&
        other.category == category;
  }

  @override
  int get hashCode => category.hashCode;
}

enum ActivityTaskSort {
  startedAtDesc,
  startedAtAsc,
  createdAtDesc,
  createdAtAsc,
  updatedAtDesc,
  updatedAtAsc,
}

enum ActivityTaskSortField { startedAt, createdAt, updatedAt }

extension ActivityTaskSortFieldValue on ActivityTaskSortField {
  String label(AppLocalizations l10n) => switch (this) {
    ActivityTaskSortField.startedAt => l10n.activitySortStartedAt,
    ActivityTaskSortField.createdAt => l10n.activitySortCreatedAt,
    ActivityTaskSortField.updatedAt => l10n.activitySortUpdatedAt,
  };

  ActivityTaskSort withDirection(SortDirection direction) =>
      switch ((this, direction)) {
        (ActivityTaskSortField.startedAt, SortDirection.desc) =>
          ActivityTaskSort.startedAtDesc,
        (ActivityTaskSortField.startedAt, SortDirection.asc) =>
          ActivityTaskSort.startedAtAsc,
        (ActivityTaskSortField.createdAt, SortDirection.desc) =>
          ActivityTaskSort.createdAtDesc,
        (ActivityTaskSortField.createdAt, SortDirection.asc) =>
          ActivityTaskSort.createdAtAsc,
        (ActivityTaskSortField.updatedAt, SortDirection.desc) =>
          ActivityTaskSort.updatedAtDesc,
        (ActivityTaskSortField.updatedAt, SortDirection.asc) =>
          ActivityTaskSort.updatedAtAsc,
      };
}

extension ActivityTaskSortValue on ActivityTaskSort {
  String get apiValue => switch (this) {
    ActivityTaskSort.startedAtDesc => 'started_at:desc',
    ActivityTaskSort.startedAtAsc => 'started_at:asc',
    ActivityTaskSort.createdAtDesc => 'created_at:desc',
    ActivityTaskSort.createdAtAsc => 'created_at:asc',
    ActivityTaskSort.updatedAtDesc => 'updated_at:desc',
    ActivityTaskSort.updatedAtAsc => 'updated_at:asc',
  };

  ActivityTaskSortField get field => switch (this) {
    ActivityTaskSort.startedAtDesc ||
    ActivityTaskSort.startedAtAsc => ActivityTaskSortField.startedAt,
    ActivityTaskSort.createdAtDesc ||
    ActivityTaskSort.createdAtAsc => ActivityTaskSortField.createdAt,
    ActivityTaskSort.updatedAtDesc ||
    ActivityTaskSort.updatedAtAsc => ActivityTaskSortField.updatedAt,
  };

  SortDirection get direction => switch (this) {
    ActivityTaskSort.startedAtAsc ||
    ActivityTaskSort.createdAtAsc ||
    ActivityTaskSort.updatedAtAsc => SortDirection.asc,
    _ => SortDirection.desc,
  };
}

class ActivityTaskFilterState {
  const ActivityTaskFilterState({
    this.state,
    this.taskKey,
    this.triggerType,
    this.sort = ActivityTaskSort.startedAtDesc,
  });

  static const ActivityTaskFilterState initial = ActivityTaskFilterState();

  final String? state;
  final String? taskKey;
  final String? triggerType;
  final ActivityTaskSort sort;

  ActivityTaskSortField get sortField => sort.field;
  SortDirection get sortDirection => sort.direction;

  /// 是否存在生效的筛选条件。**不含排序**。
  bool get hasActiveFilters =>
      state != null || taskKey != null || triggerType != null;

  /// 运行记录的查询范围：默认只看「操作」记录（排除定时触发的例行成功），
  /// 一旦按任务 key 或触发来源筛选就切到全量，保证筛选结果完整。
  String get taskRunScope => taskKey == null && triggerType == null
      ? ActivityTaskRunScope.operations
      : ActivityTaskRunScope.all;

  ActivityTaskFilterState withSortField(ActivityTaskSortField field) =>
      copyWith(sort: field.withDirection(sortDirection));

  ActivityTaskFilterState withSortDirection(SortDirection direction) =>
      copyWith(sort: sortField.withDirection(direction));

  /// 重置筛选条件但保留当前排序。
  ActivityTaskFilterState resetFilters() => ActivityTaskFilterState(sort: sort);

  ActivityTaskFilterState copyWith({
    Object? state = _unset,
    Object? taskKey = _unset,
    Object? triggerType = _unset,
    ActivityTaskSort? sort,
  }) {
    return ActivityTaskFilterState(
      state: identical(state, _unset) ? this.state : state as String?,
      taskKey: identical(taskKey, _unset) ? this.taskKey : taskKey as String?,
      triggerType: identical(triggerType, _unset)
          ? this.triggerType
          : triggerType as String?,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActivityTaskFilterState &&
        other.state == state &&
        other.taskKey == taskKey &&
        other.triggerType == triggerType &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(state, taskKey, triggerType, sort);
}

@immutable
class ActivityCenterState {
  ActivityCenterState({
    this.initialized = false,
    this.isInitialLoading = false,
    this.initialErrorMessage,
    this.taskFilter = ActivityTaskFilterState.initial,
    this.taskFilterUpdate = const FilterUpdateState.idle(),
    List<TaskRunDto> activeTaskRuns = const <TaskRunDto>[],
    List<TaskRunDto> taskRuns = const <TaskRunDto>[],
    List<JobMetadataDto> jobs = const <JobMetadataDto>[],
    this.hasMoreTasks = true,
    this.isLoadingMoreTasks = false,
    this.isLoadingJobs = false,
    this.isRefreshingTaskHistory = false,
    this.taskLoadMoreErrorMessage,
    this.jobErrorMessage,
    this.taskRefreshErrorMessage,
    Set<String> triggeringTaskKeys = const <String>{},
    this.highlightedTaskRunId,
    this.taskNextPage = 1,
  }) : activeTaskRuns = List<TaskRunDto>.unmodifiable(activeTaskRuns),
       taskRuns = List<TaskRunDto>.unmodifiable(taskRuns),
       jobs = List<JobMetadataDto>.unmodifiable(jobs),
       triggeringTaskKeys = Set<String>.unmodifiable(triggeringTaskKeys);

  static final ActivityCenterState initial = ActivityCenterState();

  final bool initialized;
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
  final bool isRefreshingTaskHistory;
  final String? taskLoadMoreErrorMessage;
  final String? jobErrorMessage;
  final String? taskRefreshErrorMessage;
  final Set<String> triggeringTaskKeys;
  final int? highlightedTaskRunId;
  final int taskNextPage;

  /// 任务历史是否允许自动补页；失败后只保留页脚/筛选栏的显式重试。
  bool get canAutoLoadMoreTasks =>
      initialized &&
      !isInitialLoading &&
      initialErrorMessage == null &&
      taskFilterUpdate.isIdle &&
      !isRefreshingTaskHistory &&
      hasMoreTasks &&
      !isLoadingMoreTasks &&
      taskLoadMoreErrorMessage == null;

  bool isTriggeringJob(String taskKey) => triggeringTaskKeys.contains(taskKey);

  /// 任务 key 到展示名的映射（按 key 排序），原始 key 仍用于接口过滤。
  ///
  /// 展示名优先取任务运行里后端返回的名称（写时快照），其次用任务定义的
  /// cli_help（按请求语言读时解析），都没有时回退 key 本身。
  Map<String, String> get knownTaskKeyLabels {
    final keys = <String>{};
    final names = <String, String>{};
    void register(String key, String? name) {
      final normalizedKey = key.trim();
      if (normalizedKey.isEmpty) return;
      keys.add(normalizedKey);
      final normalizedName = (name ?? '').trim();
      if (normalizedName.isNotEmpty) {
        names.putIfAbsent(normalizedKey, () => normalizedName);
      }
    }

    for (final item in <TaskRunDto>[...activeTaskRuns, ...taskRuns]) {
      register(item.taskKey, item.taskName);
    }
    for (final item in jobs) {
      register(item.taskKey, item.lastTaskRun?.taskName ?? item.cliHelp);
    }
    final sortedKeys = keys.toList()..sort();
    return <String, String>{
      for (final key in sortedKeys) key: names[key] ?? key,
    };
  }

  /// 出现过的任务 key，按字典序排序。
  List<String> get knownTaskKeys => knownTaskKeyLabels.keys.toList();

  ActivityCenterState copyWith({
    bool? initialized,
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
    bool? isRefreshingTaskHistory,
    Object? taskLoadMoreErrorMessage = _unset,
    Object? jobErrorMessage = _unset,
    Object? taskRefreshErrorMessage = _unset,
    Set<String>? triggeringTaskKeys,
    Object? highlightedTaskRunId = _unset,
    int? taskNextPage,
  }) {
    return ActivityCenterState(
      initialized: initialized ?? this.initialized,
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
      isRefreshingTaskHistory:
          isRefreshingTaskHistory ?? this.isRefreshingTaskHistory,
      taskLoadMoreErrorMessage: identical(taskLoadMoreErrorMessage, _unset)
          ? this.taskLoadMoreErrorMessage
          : taskLoadMoreErrorMessage as String?,
      jobErrorMessage: identical(jobErrorMessage, _unset)
          ? this.jobErrorMessage
          : jobErrorMessage as String?,
      taskRefreshErrorMessage: identical(taskRefreshErrorMessage, _unset)
          ? this.taskRefreshErrorMessage
          : taskRefreshErrorMessage as String?,
      triggeringTaskKeys: triggeringTaskKeys ?? this.triggeringTaskKeys,
      highlightedTaskRunId: identical(highlightedTaskRunId, _unset)
          ? this.highlightedTaskRunId
          : highlightedTaskRunId as int?,
      taskNextPage: taskNextPage ?? this.taskNextPage,
    );
  }

  /// 内容相等：Riverpod 默认按 `==` 决定要不要通知订阅者（`updateShouldNotify`），
  /// 全等时跳过通知，3 秒轮询 tick 无实质变化就不会凭空重建整页。
  /// 必须覆盖全部字段：漏比的字段会静默丢掉该字段的更新。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ActivityCenterState &&
        other.initialized == initialized &&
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
        other.isRefreshingTaskHistory == isRefreshingTaskHistory &&
        other.taskLoadMoreErrorMessage == taskLoadMoreErrorMessage &&
        other.jobErrorMessage == jobErrorMessage &&
        other.taskRefreshErrorMessage == taskRefreshErrorMessage &&
        setEquals(other.triggeringTaskKeys, triggeringTaskKeys) &&
        other.highlightedTaskRunId == highlightedTaskRunId &&
        other.taskNextPage == taskNextPage;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    initialized,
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
    isRefreshingTaskHistory,
    taskLoadMoreErrorMessage,
    jobErrorMessage,
    taskRefreshErrorMessage,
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

class ActivityCenter extends AsyncNotifier<ActivityCenterState>
    with AsyncNotifierDisposeGuardMixin<ActivityCenterState> {
  static const int _pageSize = 20;
  static const Duration _pollingInterval = Duration(seconds: 3);

  /// 任务定义变化慢：独立走 30 秒慢轮询，不跟随 3 秒任务进度 tick。
  static const Duration _slowPollingInterval = Duration(seconds: 30);

  Timer? _pollTimer;
  Timer? _slowPollTimer;
  bool _isPolling = false;
  bool _isSlowPolling = false;
  bool _pollingEnabled = true;
  late final DebouncedLatestRequest _taskFilterRequests =
      DebouncedLatestRequest();
  int _taskFilterGeneration = 0;

  ActivityCenterState get current => state.value ?? ActivityCenterState.initial;

  @override
  Future<ActivityCenterState> build() async {
    attachDisposeGuard();
    // 任务定义展示名按请求语言读时解析；切语言后立即重拉，不等 30 秒慢轮询。
    ref.listen(appLanguageControllerProvider, (previous, next) {
      if (previous == next || state.value == null) return;
      unawaited(refreshJobs());
    });
    ref.onDispose(() {
      _pollTimer?.cancel();
      _slowPollTimer?.cancel();
      _taskFilterRequests.dispose();
    });
    final initial = await _loadInitialState();
    if (!isDisposed) {
      _startPolling();
    }
    return initial;
  }

  Future<ActivityCenterState> _loadInitialState() async {
    try {
      final jobsFuture = _fetchJobs();
      final bootstrap = await _fetchBootstrap(ActivityTaskFilterState.initial);
      final jobsResult = await jobsFuture;
      if (isDisposed) return ActivityCenterState.initial;
      return _applyBootstrap(ActivityCenterState.initial, bootstrap).copyWith(
        initialized: true,
        jobs: jobsResult.jobs,
        jobErrorMessage: jobsResult.errorMessage,
      );
    } catch (error) {
      return ActivityCenterState.initial.copyWith(
        initialErrorMessage: ref.apiErrorMessage(
          error,
          fallback: ref.read(appLocalizationsProvider).errorActivityLoadFailed,
        ),
      );
    }
  }

  void _startPolling() {
    if (isDisposed || !_pollingEnabled) return;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollingInterval, (_) {
      unawaited(_refreshFromPolling());
    });
    _slowPollTimer?.cancel();
    _slowPollTimer = Timer.periodic(_slowPollingInterval, (_) {
      unawaited(_refreshSlowData());
    });
  }

  /// 暂停页面不可见期间的任务快照轮询，但保留已加载数据和筛选条件。
  void pausePolling() {
    _pollingEnabled = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _slowPollTimer?.cancel();
    _slowPollTimer = null;
  }

  /// 恢复页面可见后的任务快照轮询，并立即同步一次当前筛选结果。
  Future<void> resumePolling() async {
    if (_pollingEnabled) return;
    _pollingEnabled = true;
    if (isDisposed || state.value == null) return;
    _startPolling();
    await _refreshFromPolling();
  }

  Future<void> reloadAll() async {
    _pollTimer?.cancel();
    _slowPollTimer?.cancel();
    _taskFilterRequests.cancel();
    _taskFilterGeneration++;
    state = AsyncData(
      current.copyWith(
        isInitialLoading: true,
        isLoadingJobs: true,
        isRefreshingTaskHistory: false,
        initialErrorMessage: null,
        jobErrorMessage: null,
        taskRefreshErrorMessage: null,
        taskFilterUpdate: const FilterUpdateState.idle(),
      ),
    );
    try {
      final filter = current.taskFilter;
      final jobsFuture = _fetchJobs();
      final bootstrap = await _fetchBootstrap(filter);
      final jobsResult = await jobsFuture;
      if (isDisposed) return;
      state = AsyncData(
        _applyBootstrap(current, bootstrap).copyWith(
          initialized: true,
          isInitialLoading: false,
          isLoadingJobs: false,
          initialErrorMessage: null,
          jobs: jobsResult.jobs,
          jobErrorMessage: jobsResult.errorMessage,
        ),
      );
      _startPolling();
    } catch (error) {
      if (isDisposed) return;
      state = AsyncData(
        current.copyWith(
          isInitialLoading: false,
          isLoadingJobs: false,
          initialErrorMessage: ref.apiErrorMessage(
            error,
            fallback: ref
                .read(appLocalizationsProvider)
                .errorActivityLoadFailed,
          ),
        ),
      );
      _startPolling();
    }
  }

  Future<void> applyTaskFilter(ActivityTaskFilterState next) {
    if (current.taskFilter == next) return Future<void>.value();
    _taskFilterGeneration++;
    state = AsyncData(
      current.copyWith(
        taskFilter: next,
        taskFilterUpdate: const FilterUpdateState.waiting(),
        isRefreshingTaskHistory: true,
        isLoadingMoreTasks: false,
        taskRefreshErrorMessage: null,
        taskLoadMoreErrorMessage: null,
      ),
    );
    return _taskFilterRequests.schedule(_refreshTaskHistory);
  }

  Future<void> refreshTaskHistory() {
    _taskFilterGeneration++;
    state = AsyncData(
      current.copyWith(
        isRefreshingTaskHistory: true,
        isLoadingMoreTasks: false,
        taskFilterUpdate: const FilterUpdateState.loading(),
        taskRefreshErrorMessage: null,
        taskLoadMoreErrorMessage: null,
      ),
    );
    return _taskFilterRequests.runNow(_refreshTaskHistory);
  }

  Future<void> _refreshTaskHistory(int requestId) async {
    final filter = current.taskFilter;
    if (isDisposed || !_taskFilterRequests.isCurrent(requestId)) return;
    state = AsyncData(
      current.copyWith(taskFilterUpdate: const FilterUpdateState.loading()),
    );
    try {
      final response = await _fetchTaskRunsPage(filter, page: 1);
      if (isDisposed || !_taskFilterRequests.isCurrent(requestId)) return;
      final tasks = _sortHistoryTasks(response.items, filter);
      state = AsyncData(
        current.copyWith(
          taskRuns: tasks,
          taskNextPage: response.page + 1,
          hasMoreTasks: tasks.length < response.total,
          taskLoadMoreErrorMessage: null,
          taskRefreshErrorMessage: null,
          isRefreshingTaskHistory: false,
          taskFilterUpdate: const FilterUpdateState.idle(),
        ),
      );
    } catch (error) {
      if (isDisposed || !_taskFilterRequests.isCurrent(requestId)) return;
      final message = ref.apiErrorMessage(
        error,
        fallback: ref
            .read(appLocalizationsProvider)
            .errorTaskFilterRefreshFailed,
      );
      state = AsyncData(
        current.copyWith(
          taskRefreshErrorMessage: message,
          isRefreshingTaskHistory: false,
          taskFilterUpdate: FilterUpdateState.failed(message),
        ),
      );
    }
  }

  Future<void> refreshJobs() async {
    if (current.isLoadingJobs) return;
    state = AsyncData(
      current.copyWith(isLoadingJobs: true, jobErrorMessage: null),
    );
    final result = await _fetchJobs();
    if (!isDisposed) {
      state = AsyncData(
        current.copyWith(
          jobs: result.jobs,
          jobErrorMessage: result.errorMessage,
          isLoadingJobs: false,
        ),
      );
    }
  }

  /// 下拉刷新 / 显式刷新入口：运行记录与任务定义一起刷新。
  Future<void> refreshAll() async {
    await Future.wait<void>(<Future<void>>[
      refreshTaskHistory(),
      refreshJobs(),
    ]);
  }

  Future<ManualJobTriggerResponseDto> triggerJob(
    String taskKey, {
    Map<String, dynamic>? params,
  }) async {
    if (current.triggeringTaskKeys.contains(taskKey)) {
      throw StateError('job trigger already running');
    }
    state = AsyncData(
      current.copyWith(
        triggeringTaskKeys: <String>{...current.triggeringTaskKeys, taskKey},
      ),
    );
    try {
      final response = await ref
          .read(activityApiProvider)
          .triggerJob(taskKey: taskKey, params: params);
      if (!isDisposed) {
        state = AsyncData(
          current.copyWith(highlightedTaskRunId: response.taskRunId),
        );
        await _refreshFromPolling();
      }
      return response;
    } finally {
      if (!isDisposed) {
        final keys = <String>{...current.triggeringTaskKeys}..remove(taskKey);
        state = AsyncData(current.copyWith(triggeringTaskKeys: keys));
      }
    }
  }

  Future<void> loadMoreTasks() async {
    final now = current;
    if (now.isLoadingMoreTasks ||
        now.isRefreshingTaskHistory ||
        !now.taskFilterUpdate.isIdle ||
        !now.hasMoreTasks) {
      return;
    }
    state = AsyncData(
      now.copyWith(isLoadingMoreTasks: true, taskLoadMoreErrorMessage: null),
    );
    final generation = _taskFilterGeneration;
    final filter = now.taskFilter;
    try {
      final response = await _fetchTaskRunsPage(filter, page: now.taskNextPage);
      if (isDisposed || generation != _taskFilterGeneration) return;
      final tasks = _appendUniqueTasks(
        current.taskRuns,
        response.items,
        filter,
      );
      state = AsyncData(
        current.copyWith(
          taskRuns: tasks,
          taskNextPage: response.page + 1,
          hasMoreTasks: tasks.length < response.total,
          taskLoadMoreErrorMessage: null,
          isLoadingMoreTasks: false,
        ),
      );
    } catch (error) {
      if (isDisposed || generation != _taskFilterGeneration) return;
      state = AsyncData(
        current.copyWith(
          taskLoadMoreErrorMessage: ref.apiErrorMessage(
            error,
            fallback: ref
                .read(appLocalizationsProvider)
                .errorLoadMoreTasksFailed,
          ),
          isLoadingMoreTasks: false,
        ),
      );
    }
  }

  Future<PaginatedResponseDto<TaskRunDto>> _fetchTaskRunsPage(
    ActivityTaskFilterState filter, {
    required int page,
  }) {
    return ref
        .read(activityApiProvider)
        .getTaskRuns(
          page: page,
          pageSize: _pageSize,
          state: filter.state,
          taskKey: filter.taskKey,
          triggerType: filter.triggerType,
          sort: filter.sort.apiValue,
          scope: filter.taskRunScope,
        );
  }

  Future<ActivityBootstrapDto> _fetchBootstrap(ActivityTaskFilterState filter) {
    return ref
        .read(activityApiProvider)
        .getBootstrap(
          taskState: filter.state,
          taskKey: filter.taskKey,
          taskTriggerType: filter.triggerType,
          taskSort: filter.sort.apiValue,
          taskScope: filter.taskRunScope,
        );
  }

  Future<({List<JobMetadataDto> jobs, String? errorMessage})>
  _fetchJobs() async {
    try {
      return (
        jobs: await ref.read(activityApiProvider).getJobs(),
        errorMessage: null,
      );
    } catch (error) {
      return (
        jobs: const <JobMetadataDto>[],
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: ref
              .read(appLocalizationsProvider)
              .errorExecutableTaskLoadFailed,
        ),
      );
    }
  }

  ActivityCenterState _applyBootstrap(
    ActivityCenterState base,
    ActivityBootstrapDto response,
  ) {
    return base.copyWith(
      activeTaskRuns: response.activeTaskRuns,
      taskRuns: response.taskRuns.items,
      taskNextPage: response.taskRuns.page + 1,
      hasMoreTasks: response.taskRuns.items.length < response.taskRuns.total,
      taskLoadMoreErrorMessage: null,
      taskRefreshErrorMessage: null,
    );
  }

  /// 30 秒慢轮询：任务定义。与 3 秒快轮询互不阻塞，
  /// 刷新失败时保留上一次成功的数据，只在有内容时静默更新。
  Future<void> _refreshSlowData() async {
    if (isDisposed || !_pollingEnabled || state.value == null) return;
    if (_isSlowPolling) return;
    _isSlowPolling = true;
    try {
      final jobsResult = await _fetchJobs();
      if (isDisposed || !_pollingEnabled) return;
      final now = current;
      state = AsyncData(
        now.copyWith(
          jobs: jobsResult.jobs.isEmpty && jobsResult.errorMessage != null
              ? now.jobs
              : jobsResult.jobs,
          jobErrorMessage: jobsResult.errorMessage,
        ),
      );
    } finally {
      _isSlowPolling = false;
    }
  }

  Future<void> _refreshFromPolling() async {
    if (isDisposed || !_pollingEnabled || state.value == null || _isPolling) {
      return;
    }
    _isPolling = true;
    final generation = _taskFilterGeneration;
    try {
      final filter = current.taskFilter;
      final (taskResponse, activeTaskRuns) = await (
        _fetchTaskRunsPage(filter, page: 1),
        ref.read(activityApiProvider).getActiveTaskRuns(),
      ).wait;
      if (isDisposed || !_pollingEnabled) return;
      final now = current;
      if (generation != _taskFilterGeneration || !now.taskFilterUpdate.isIdle) {
        // 筛选过渡期只刷新活动区；无变化时 state 相等，Riverpod 不通知。
        state = AsyncData(now.copyWith(activeTaskRuns: activeTaskRuns));
        return;
      }
      if (now.taskNextPage > 2) {
        // 已翻页：只按 id 就地刷新首页命中的条目，保留已加载的后续页。
        // 整体替换会把列表截回第一页，移动端在底部滚动时表现为列表塌缩、
        // 视口回弹闪屏，并让自动加载更多反复重拉第二页。
        state = AsyncData(
          now.copyWith(
            activeTaskRuns: activeTaskRuns,
            taskRuns: _patchLoadedTasks(now.taskRuns, taskResponse.items),
          ),
        );
        return;
      }
      state = AsyncData(
        now.copyWith(
          activeTaskRuns: activeTaskRuns,
          taskRuns: _sortHistoryTasks(taskResponse.items, filter),
          taskNextPage: taskResponse.page + 1,
          hasMoreTasks: taskResponse.items.length < taskResponse.total,
          taskLoadMoreErrorMessage: null,
          taskRefreshErrorMessage: null,
        ),
      );
    } catch (_) {
      // 保留上一次成功数据；失败不写入状态，等待下一轮轮询重试。
    } finally {
      _isPolling = false;
    }
  }

  List<TaskRunDto> _sortHistoryTasks(
    List<TaskRunDto> items,
    ActivityTaskFilterState filter,
  ) {
    final sorted = items
        .where((item) => _matchesTaskFilter(item, filter))
        .toList();
    int timestampFor(TaskRunDto item) => switch (filter.sort) {
      ActivityTaskSort.startedAtDesc || ActivityTaskSort.startedAtAsc =>
        item.startedAt?.millisecondsSinceEpoch ?? 0,
      ActivityTaskSort.createdAtDesc || ActivityTaskSort.createdAtAsc =>
        item.createdAt?.millisecondsSinceEpoch ?? 0,
      ActivityTaskSort.updatedAtDesc || ActivityTaskSort.updatedAtAsc =>
        item.updatedAt?.millisecondsSinceEpoch ?? 0,
    };
    sorted.sort((left, right) {
      final comparison = timestampFor(left).compareTo(timestampFor(right));
      return switch (filter.sort) {
        ActivityTaskSort.startedAtDesc ||
        ActivityTaskSort.createdAtDesc ||
        ActivityTaskSort.updatedAtDesc => -comparison,
        _ => comparison,
      };
    });
    return sorted;
  }

  bool _matchesTaskFilter(TaskRunDto item, ActivityTaskFilterState filter) =>
      (filter.state == null || filter.state == item.state) &&
      (filter.taskKey == null || filter.taskKey == item.taskKey) &&
      (filter.triggerType == null || filter.triggerType == item.triggerType);

  /// 已翻页时的轮询合并：按 id 就地更新已加载条目，不增删条目、不重置
  /// [ActivityCenterState.taskNextPage] / [ActivityCenterState.hasMoreTasks]。
  List<TaskRunDto> _patchLoadedTasks(
    List<TaskRunDto> currentItems,
    List<TaskRunDto> freshItems,
  ) {
    final freshById = <int, TaskRunDto>{
      for (final item in freshItems) item.id: item,
    };
    if (freshById.isEmpty) return currentItems;
    return <TaskRunDto>[
      for (final item in currentItems) freshById[item.id] ?? item,
    ];
  }

  List<TaskRunDto> _appendUniqueTasks(
    List<TaskRunDto> currentItems,
    List<TaskRunDto> incoming,
    ActivityTaskFilterState filter,
  ) {
    final next = List<TaskRunDto>.from(currentItems);
    for (final item in incoming) {
      if (next.every((existing) => existing.id != item.id)) next.add(item);
    }
    return _sortHistoryTasks(next, filter);
  }

  bool get initialized => current.initialized;
  bool get isInitialLoading => state.isLoading || current.isInitialLoading;
  String? get initialErrorMessage => current.initialErrorMessage;
  ActivityTaskFilterState get taskFilter => current.taskFilter;
  List<TaskRunDto> get activeTaskRuns => current.activeTaskRuns;
  List<TaskRunDto> get taskRuns => current.taskRuns;
  List<JobMetadataDto> get jobs => current.jobs;
  bool get hasMoreTasks => current.hasMoreTasks;
  bool get isLoadingMoreTasks => current.isLoadingMoreTasks;
  bool get isLoadingJobs => current.isLoadingJobs;
  bool get isRefreshingTaskHistory => current.isRefreshingTaskHistory;
  FilterUpdateState get taskFilterUpdate => current.taskFilterUpdate;
  String? get taskLoadMoreErrorMessage => current.taskLoadMoreErrorMessage;
  String? get jobErrorMessage => current.jobErrorMessage;
  String? get taskRefreshErrorMessage => current.taskRefreshErrorMessage;
  int? get highlightedTaskRunId => current.highlightedTaskRunId;
  bool isTriggeringJob(String taskKey) => current.isTriggeringJob(taskKey);
  List<String> get knownTaskKeys => current.knownTaskKeys;
  Map<String, String> get knownTaskKeyLabels => current.knownTaskKeyLabels;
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
  }) {
    return TaskRunHistoryState(
      paged: paged ?? this.paged,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      refreshErrorMessage: identical(refreshErrorMessage, _unset)
          ? this.refreshErrorMessage
          : refreshErrorMessage as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TaskRunHistoryState &&
        other.paged == paged &&
        other.isRefreshing == isRefreshing &&
        other.refreshErrorMessage == refreshErrorMessage;
  }

  @override
  int get hashCode => Object.hash(paged, isRefreshing, refreshErrorMessage);
}

/// 单个任务的全量运行记录：显式 `task_key` + `scope=all`，分页加载、不轮询。
///
/// family(taskKey) + autoDispose：离开历史弹层即释放，不参与任务中心的
/// 3 秒快轮询，也不占用默认操作列表的分页游标。
final taskRunHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<TaskRunHistory, TaskRunHistoryState, String>(
      TaskRunHistory.new,
      retry: kNoAsyncNotifierRetry,
    );

class TaskRunHistory extends AsyncNotifier<TaskRunHistoryState>
    with PagedAsyncNotifierMixin<TaskRunHistoryState, TaskRunDto> {
  TaskRunHistory(this.taskKey);

  final String taskKey;

  static const int _pageSize = 20;

  @override
  int get pageSize => _pageSize;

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
  ) {
    return state.copyWith(paged: paged);
  }

  @override
  Object? itemKeyOf(TaskRunDto item) => item.id;

  /// 重新拉取第一页；失败时保留已展示的记录，只在页头暴露错误。
  @override
  Future<String?> refresh() async {
    final now = state.value;
    if (now == null || now.isRefreshing || now.isLoadingMore) return null;
    state = AsyncData(
      now.copyWith(isRefreshing: true, refreshErrorMessage: null),
    );
    final errorMessage = await super.refresh();
    if (!isDisposed) {
      final current = state.value;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            isRefreshing: false,
            refreshErrorMessage: errorMessage,
          ),
        );
      }
    }
    return errorMessage;
  }

  @override
  Future<PaginatedResponseDto<TaskRunDto>> fetchPage(int page, int pageSize) {
    return ref
        .read(activityApiProvider)
        .getTaskRuns(
          page: page,
          pageSize: pageSize,
          taskKey: taskKey,
          scope: ActivityTaskRunScope.all,
          sort: ActivityTaskSort.startedAtDesc.apiValue,
        );
  }
}
