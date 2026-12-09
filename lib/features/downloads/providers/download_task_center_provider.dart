import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 下载任务状态筛选枚举；`all` 表示不带 `state` 查询参数。
enum DownloadTaskStateFilter { all, downloading, queued, completed, failed }

extension DownloadTaskStateFilterValue on DownloadTaskStateFilter {
  String label(AppLocalizations l10n) => switch (this) {
    DownloadTaskStateFilter.all => l10n.downloadStateAll,
    DownloadTaskStateFilter.downloading => l10n.downloadStateDownloading,
    DownloadTaskStateFilter.queued => l10n.downloadStateQueued,
    DownloadTaskStateFilter.completed => l10n.downloadStateCompleted,
    DownloadTaskStateFilter.failed => l10n.downloadStateFailed,
  };

  List<String>? get apiValues => switch (this) {
    DownloadTaskStateFilter.all => null,
    DownloadTaskStateFilter.downloading => const <String>['downloading'],
    DownloadTaskStateFilter.queued => const <String>['queued'],
    DownloadTaskStateFilter.completed => const <String>['completed'],
    DownloadTaskStateFilter.failed => const <String>['failed'],
  };
}

@immutable
class DownloadTaskFilterState {
  const DownloadTaskFilterState({
    this.stateFilter = DownloadTaskStateFilter.downloading,
    this.search = '',
    this.clientId,
  });

  static const DownloadTaskFilterState initial = DownloadTaskFilterState();

  final DownloadTaskStateFilter stateFilter;
  final String search;
  final int? clientId;

  String get normalizedSearch => search.trim();

  bool get isDefault =>
      stateFilter == DownloadTaskStateFilter.downloading &&
      normalizedSearch.isEmpty &&
      clientId == null;

  DownloadTaskFilterState copyWith({
    DownloadTaskStateFilter? stateFilter,
    String? search,
    Object? clientId = _sentinel,
  }) {
    return DownloadTaskFilterState(
      stateFilter: stateFilter ?? this.stateFilter,
      search: search ?? this.search,
      clientId: identical(clientId, _sentinel)
          ? this.clientId
          : clientId as int?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DownloadTaskFilterState &&
        other.stateFilter == stateFilter &&
        other.search == search &&
        other.clientId == clientId;
  }

  @override
  int get hashCode => Object.hash(stateFilter, search, clientId);
}

const Object _sentinel = Object();

@immutable
class DownloadClientOption {
  const DownloadClientOption({required this.id, required this.name});

  final int id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is DownloadClientOption && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

enum DownloadTaskPollingState { idle, polling }

@immutable
class DownloadTaskRowState {
  const DownloadTaskRowState({required this.task});

  final DownloadTaskDto task;

  double get progress => task.progress;
  String get state => task.state;

  /// 行级相等：轮询快照无变化时跳过行重建。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DownloadTaskRowState &&
        other.task.id == task.id &&
        other.task.clientId == task.clientId &&
        other.task.movieNumber == task.movieNumber &&
        other.task.name == task.name &&
        other.task.remoteId == task.remoteId &&
        other.task.state == task.state &&
        other.task.progress == task.progress &&
        other.task.importStatus == task.importStatus &&
        other.task.importStatusLabel == task.importStatusLabel &&
        other.task.blacklistable == task.blacklistable &&
        other.task.createdAt == task.createdAt &&
        other.task.updatedAt == task.updatedAt &&
        other.task.movieTitle == task.movieTitle &&
        other.task.movieCover?.origin == task.movieCover?.origin &&
        other.task.movieThinCover?.origin == task.movieThinCover?.origin &&
        other.task.displayName == task.displayName;
  }

  @override
  int get hashCode => Object.hash(
    task.id,
    task.state,
    task.progress,
    task.importStatus,
    task.blacklistable,
    task.updatedAt,
  );
}

@immutable
class DownloadTaskCenterState {
  const DownloadTaskCenterState({
    required this.paged,
    required this.filter,
    this.pollingState = DownloadTaskPollingState.idle,
    this.clientOptions = const <DownloadClientOption>[],
    this.pendingActionTaskIds = const <int>{},
  });

  final PagedListState<DownloadTaskRowState> paged;
  final DownloadTaskFilterState filter;
  final DownloadTaskPollingState pollingState;
  final List<DownloadClientOption> clientOptions;
  final Set<int> pendingActionTaskIds;

  Map<int, String> get clientNames => <int, String>{
    for (final option in clientOptions) option.id: option.name,
  };

  bool isTaskPending(int taskId) => pendingActionTaskIds.contains(taskId);

  DownloadTaskCenterState copyWith({
    PagedListState<DownloadTaskRowState>? paged,
    DownloadTaskFilterState? filter,
    DownloadTaskPollingState? pollingState,
    List<DownloadClientOption>? clientOptions,
    Set<int>? pendingActionTaskIds,
  }) {
    return DownloadTaskCenterState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
      pollingState: pollingState ?? this.pollingState,
      clientOptions: clientOptions ?? this.clientOptions,
      pendingActionTaskIds: pendingActionTaskIds ?? this.pendingActionTaskIds,
    );
  }

  /// 内容相等（刻意忽略 syncedAt）：30s 轮询无实质变化时跳过整页通知。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DownloadTaskCenterState &&
        _samePaged(other.paged, paged) &&
        other.filter == filter &&
        other.pollingState == pollingState &&
        listEquals(other.clientOptions, clientOptions) &&
        setEquals(other.pendingActionTaskIds, pendingActionTaskIds);
  }

  @override
  int get hashCode => Object.hash(
    filter,
    pollingState,
    Object.hashAll(clientOptions),
    Object.hashAllUnordered(pendingActionTaskIds),
    paged.currentPage,
    paged.total,
    paged.hasMore,
    paged.filterUpdate,
    paged.isLoadingMore,
    paged.loadMoreErrorMessage,
    Object.hashAll(paged.items),
  );

  static bool _samePaged(
    PagedListState<DownloadTaskRowState> a,
    PagedListState<DownloadTaskRowState> b,
  ) {
    return a.currentPage == b.currentPage &&
        a.total == b.total &&
        a.hasMore == b.hasMore &&
        a.filterUpdate == b.filterUpdate &&
        a.isLoadingMore == b.isLoadingMore &&
        a.loadMoreErrorMessage == b.loadMoreErrorMessage &&
        listEquals(a.items, b.items);
  }
}

/// 下载任务中心：列表快照轮询 + 删除 + 重新导入。
final downloadTaskCenterProvider =
    AsyncNotifierProvider<DownloadTaskCenter, DownloadTaskCenterState>(
      DownloadTaskCenter.new,
      retry: kNoAsyncNotifierRetry,
    );

class DownloadTaskCenter extends AsyncNotifier<DownloadTaskCenterState>
    with
        PagedAsyncNotifierMixin<DownloadTaskCenterState, DownloadTaskRowState>,
        FilterablePagedAsyncNotifierMixin<
          DownloadTaskCenterState,
          DownloadTaskRowState,
          DownloadTaskFilterState
        > {
  static const int _pageSize = 20;
  static const Duration _pollingInterval = Duration(seconds: 30);

  Timer? _pollTimer;
  bool _pollRequested = false;
  bool _pollingEnabled = true;
  int _buildToken = 0;
  bool _isBuilding = false;
  List<DownloadClientOption>? _pendingClientOptions;

  @override
  int get pageSize => _pageSize;

  @override
  int get loadAllPageSize => 100;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorDownloadTaskLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  @override
  DownloadTaskFilterState get initialFilter => DownloadTaskFilterState.initial;

  @override
  DownloadTaskCenterState applyFilterToState(
    DownloadTaskCenterState state,
    DownloadTaskFilterState filter,
  ) => state.copyWith(filter: filter);

  @override
  PagedListState<DownloadTaskRowState> pagedOf(DownloadTaskCenterState s) =>
      s.paged;

  @override
  DownloadTaskCenterState applyPaged(
    DownloadTaskCenterState s,
    PagedListState<DownloadTaskRowState> paged,
  ) => s.copyWith(paged: paged);

  @override
  Object? itemKeyOf(DownloadTaskRowState item) => item.task.id;

  @override
  Future<PaginatedResponseDto<DownloadTaskRowState>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final filter = activeFilter;
    final response = await ref
        .read(downloadsApiProvider)
        .getDownloadTasks(
          page: page,
          pageSize: pageSize,
          clientId: filter.clientId,
          movieNumber: filter.normalizedSearch.isEmpty
              ? null
              : filter.normalizedSearch,
          states: filter.stateFilter.apiValues,
          sort: 'created_at:desc',
        );
    return PaginatedResponseDto<DownloadTaskRowState>(
      items: [
        for (final task in response.items) DownloadTaskRowState(task: task),
      ],
      page: response.page,
      pageSize: response.pageSize,
      total: response.total,
      syncedAt: response.syncedAt,
    );
  }

  @override
  Future<DownloadTaskCenterState> build() async {
    invalidateOnSessionChange(ref);
    ref.onDispose(() => _pollTimer?.cancel());
    final previousOptions =
        state.value?.clientOptions ?? const <DownloadClientOption>[];
    final buildToken = ++_buildToken;
    _isBuilding = true;
    _pendingClientOptions = null;
    _loadClientOptionsInBackground(buildToken: buildToken);
    try {
      final paged = await loadInitialPage();
      final pendingOptions = _pendingClientOptions;
      _pendingClientOptions = null;
      final result = DownloadTaskCenterState(
        paged: paged,
        filter: activeFilter,
        clientOptions: pendingOptions ?? previousOptions,
      );
      if (_pollRequested && _pollingEnabled && ref.mounted) _beginPolling();
      return result;
    } finally {
      if (_buildToken == buildToken) {
        _isBuilding = false;
      }
    }
  }

  Future<void> applyFilter(DownloadTaskFilterState next) =>
      applyFilterState(next);

  Future<void> startPolling() async {
    _pollRequested = true;
    await _startAndPoll();
  }

  void stopPolling() => _haltPolling(clearRequest: true);

  void pausePolling() => _haltPolling(clearRequest: false);

  Future<void> resumePolling() async {
    if (_pollingEnabled) return;
    _pollingEnabled = true;
    await _startAndPoll();
  }

  Future<void> _startAndPoll() async {
    if (!ref.mounted ||
        !_pollRequested ||
        !_pollingEnabled ||
        state.value == null) {
      return;
    }
    _beginPolling();
    await _pollSnapshot();
  }

  void _haltPolling({required bool clearRequest}) {
    if (!ref.mounted) return;
    if (clearRequest) {
      _pollRequested = false;
      _pollingEnabled = true;
    } else {
      _pollingEnabled = false;
    }
    _pollTimer?.cancel();
    _pollTimer = null;
    _setPollingState(DownloadTaskPollingState.idle);
  }

  void _beginPolling() {
    if (!ref.mounted || !_pollRequested || !_pollingEnabled) return;
    _pollTimer?.cancel();
    _setPollingState(DownloadTaskPollingState.polling);
    _pollTimer = Timer.periodic(_pollingInterval, (_) => _pollSnapshot());
  }

  Future<void> _pollSnapshot() async {
    if (!ref.mounted ||
        !_pollRequested ||
        !_pollingEnabled ||
        isLoadingAll ||
        state.value == null) {
      return;
    }
    final requestedFilter = activeFilter;
    try {
      final firstPage = await fetchPage(1, _pageSize);
      if (!ref.mounted ||
          !_pollRequested ||
          !_pollingEnabled ||
          isLoadingAll ||
          requestedFilter != activeFilter) {
        return;
      }
      final current = state.value;
      if (current == null || !current.paged.filterUpdate.isIdle) return;
      if (current.paged.currentPage > 1) {
        state = AsyncData(
          current.copyWith(
            pollingState: DownloadTaskPollingState.polling,
            paged: _patchLoadedRows(current.paged, firstPage),
          ),
        );
        return;
      }
      invalidateInFlightLoadMore();
      state = AsyncData(
        current.copyWith(
          pollingState: DownloadTaskPollingState.polling,
          paged: PagedListState<DownloadTaskRowState>.fromFirstPage(firstPage),
        ),
      );
    } catch (_) {
      // 保留最近一次列表快照，下一轮或手动刷新继续尝试。
    }
  }

  PagedListState<DownloadTaskRowState> _patchLoadedRows(
    PagedListState<DownloadTaskRowState> current,
    PaginatedResponseDto<DownloadTaskRowState> firstPage,
  ) {
    final freshById = <int, DownloadTaskRowState>{
      for (final row in firstPage.items) row.task.id: row,
    };
    if (freshById.isEmpty) return current;
    return current.copyWith(
      items: <DownloadTaskRowState>[
        for (final row in current.items) freshById[row.task.id] ?? row,
      ],
      syncedAt: firstPage.syncedAt,
    );
  }

  Future<void> deleteTask(int taskId, {required bool deleteFiles}) =>
      _runTaskAction(taskId, () async {
        await ref
            .read(downloadsApiProvider)
            .deleteDownloadTask(taskId, deleteFiles: deleteFiles);
        if (ref.mounted) _removeItemById(taskId);
      });

  Future<void> triggerImport(int taskId) => _runTaskAction(taskId, () async {
    await ref.read(downloadsApiProvider).triggerDownloadTaskImport(taskId);
    await _pollSnapshot();
  });

  Future<void> _runTaskAction(
    int taskId,
    Future<void> Function() action,
  ) async {
    final current = state.value;
    if (current == null || current.isTaskPending(taskId)) return;
    _setTaskPending(taskId, pending: true);
    try {
      await action();
    } finally {
      _setTaskPending(taskId, pending: false);
    }
  }

  List<DownloadTaskDto> loadedTasksByIds(Iterable<int> taskIds) {
    final current = state.value;
    if (current == null) return const <DownloadTaskDto>[];
    final ids = taskIds.toSet();
    return [
      for (final row in current.paged.items)
        if (ids.contains(row.task.id)) row.task,
    ];
  }

  Future<void> _loadClientOptionsInBackground({int? buildToken}) async {
    try {
      final clients = await ref.read(downloadClientsApiProvider).getClients();
      if (!ref.mounted) return;
      final options = [
        for (final client in clients)
          DownloadClientOption(id: client.id, name: client.name),
      ];
      if (_isBuilding && (buildToken == null || buildToken == _buildToken)) {
        _pendingClientOptions = options;
        return;
      }
      final current = state.value;
      if (current == null) {
        _pendingClientOptions = options;
      } else {
        state = AsyncData(current.copyWith(clientOptions: options));
      }
    } catch (_) {
      // 客户端下拉为辅助信息，失败时回退到 clientId 兜底展示。
    }
  }

  void _removeItemById(int taskId) {
    final current = state.value;
    if (current == null) return;
    final paged = current.paged.removeWhere((row) => row.task.id == taskId);
    if (identical(paged, current.paged)) return;
    state = AsyncData(current.copyWith(paged: paged));
  }

  void _setTaskPending(int taskId, {required bool pending}) {
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    final ids = Set<int>.of(current.pendingActionTaskIds);
    if (pending) {
      ids.add(taskId);
    } else {
      ids.remove(taskId);
    }
    state = AsyncData(current.copyWith(pendingActionTaskIds: ids));
  }

  void _setPollingState(DownloadTaskPollingState value) {
    final current = state.value;
    if (current == null || current.pollingState == value) return;
    state = AsyncData(current.copyWith(pollingState: value));
  }
}

final movieDownloadTasksProvider = FutureProvider.autoDispose
    .family<List<DownloadTaskDto>, String>((ref, movieNumber) async {
      final api = ref.watch(downloadsApiProvider);
      final tasks = <DownloadTaskDto>[];
      for (var page = 1; ; page++) {
        final response = await api.getDownloadTasks(
          movieNumber: movieNumber,
          page: page,
          pageSize: 100,
        );
        tasks.addAll(
          response.items.where((task) => task.movieNumber == movieNumber),
        );
        if (page * response.pageSize >= response.total ||
            response.items.isEmpty) {
          return tasks;
        }
      }
    }, retry: kNoAsyncNotifierRetry);
