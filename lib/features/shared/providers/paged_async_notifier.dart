import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/network/filter_update_state.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';

export 'package:sakuramedia/core/network/filter_update_state.dart';

/// 尾随防抖 + latest-wins 的异步请求协调器。
///
/// 新请求会使旧请求的 request id 失效；调用方在写 State 前用 [isCurrent] 判定。
class DebouncedLatestRequest {
  DebouncedLatestRequest({this.delay = const Duration(milliseconds: 250)});

  final Duration delay;

  Timer? _timer;
  Completer<void>? _pendingCompleter;
  int _generation = 0;
  bool _disposed = false;

  bool isCurrent(int requestId) => !_disposed && requestId == _generation;

  Future<void> schedule(Future<void> Function(int requestId) action) =>
      _enqueue(action, immediate: false);

  Future<void> runNow(Future<void> Function(int requestId) action) =>
      _enqueue(action, immediate: true);

  Future<void> _enqueue(
    Future<void> Function(int requestId) action, {
    required bool immediate,
  }) {
    _timer?.cancel();
    _timer = null;
    _completePending();
    final requestId = ++_generation;
    final completer = Completer<void>();
    _pendingCompleter = completer;
    if (immediate) {
      _runAction(requestId, action, completer);
    } else {
      _timer = Timer(delay, () {
        _timer = null;
        _runAction(requestId, action, completer);
      });
    }
    return completer.future;
  }

  Future<void> _runAction(
    int requestId,
    Future<void> Function(int requestId) action,
    Completer<void> completer,
  ) async {
    try {
      await action(requestId);
    } catch (_) {
      // Provider 把错误转换为可观察 State；筛选入口通常由 UI fire-and-forget
      // 调用，因此协调器不把异常重新抛回事件循环。
    } finally {
      if (identical(_pendingCompleter, completer)) {
        _pendingCompleter = null;
      }
      if (!completer.isCompleted) completer.complete();
    }
  }

  void cancel() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _completePending();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    cancel();
  }

  void _completePending() {
    final completer = _pendingCompleter;
    _pendingCompleter = null;
    if (completer != null && !completer.isCompleted) completer.complete();
  }
}

/// 分页列表状态的通用值对象：
/// - [items]：已加载的条目（累加）。
/// - [currentPage]：最近一次成功加载的页码；0 表示尚未加载。
/// - [total]：后端返回的总条数；用于计算 [hasMore]。
/// - [hasMore]：`items.length < total`；分页失败会保留原判定。
/// - [syncedAt]：整批数据的抓取时间（本地时区）；跟随最近一次成功响应更新。
/// - [isLoadingMore] / [loadMoreErrorMessage]：仅描述「下一页」加载态；
///   首次加载的 loading/error 由外层 [AsyncValue] 表达（[AsyncLoading]/[AsyncError]）。
/// - [filterUpdate]：当前筛选条件是否仍在等待服务端结果。
///
/// 可空字段 [syncedAt] / [loadMoreErrorMessage] 的 [copyWith] 使用哨兵：
/// 省略参数 = 保持原值；显式传 `null` = 置空。
@immutable
class PagedListState<T> {
  const PagedListState({
    this.items = const [],
    this.currentPage = 0,
    this.total = 0,
    this.hasMore = false,
    this.syncedAt,
    this.isLoadingMore = false,
    this.loadMoreErrorMessage,
    this.filterUpdate = const FilterUpdateState.idle(),
  });

  final List<T> items;
  final int currentPage;
  final int total;
  final bool hasMore;
  final DateTime? syncedAt;
  final bool isLoadingMore;
  final String? loadMoreErrorMessage;
  final FilterUpdateState filterUpdate;

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;

  /// 当前是否允许自动请求下一页。
  ///
  /// 失败后不自动重试；页脚的显式重试按钮仍可直接调用 `loadMore()`。
  bool get canAutoLoadMore =>
      hasMore &&
      !isLoadingMore &&
      loadMoreErrorMessage == null &&
      filterUpdate.isIdle;

  /// 首页响应直接组装为初始 State。
  factory PagedListState.fromFirstPage(PaginatedResponseDto<T> response) {
    return PagedListState<T>(
      items: List<T>.of(response.items),
      currentPage: response.page,
      total: response.total,
      hasMore: response.items.length < response.total,
      syncedAt: response.syncedAt,
    );
  }

  PagedListState<T> copyWith({
    List<T>? items,
    int? currentPage,
    int? total,
    bool? hasMore,
    Object? syncedAt = _kSentinel,
    bool? isLoadingMore,
    Object? loadMoreErrorMessage = _kSentinel,
    FilterUpdateState? filterUpdate,
  }) {
    return PagedListState<T>(
      items: items ?? this.items,
      currentPage: currentPage ?? this.currentPage,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      syncedAt: identical(syncedAt, _kSentinel)
          ? this.syncedAt
          : syncedAt as DateTime?,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreErrorMessage: identical(loadMoreErrorMessage, _kSentinel)
          ? this.loadMoreErrorMessage
          : loadMoreErrorMessage as String?,
      filterUpdate: filterUpdate ?? this.filterUpdate,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PagedListState<T> &&
        listEquals(other.items, items) &&
        other.currentPage == currentPage &&
        other.total == total &&
        other.hasMore == hasMore &&
        other.syncedAt == syncedAt &&
        other.isLoadingMore == isLoadingMore &&
        other.loadMoreErrorMessage == loadMoreErrorMessage &&
        other.filterUpdate == filterUpdate;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(items),
    currentPage,
    total,
    hasMore,
    syncedAt,
    isLoadingMore,
    loadMoreErrorMessage,
    filterUpdate,
  );
}

const Object _kSentinel = Object();

/// 单次批量翻页的进度快照，供进度日志弹窗展示每页加载状态。
@immutable
class LoadAllPagesProgress {
  const LoadAllPagesProgress({
    required this.page,
    required this.totalPages,
    required this.loadedCount,
    required this.total,
    required this.addedCount,
    this.skippedDuplicates = 0,
  });

  final int page;
  final int totalPages;
  final int loadedCount;
  final int total;
  final int addedCount;
  final int skippedDuplicates;
}

/// 批量翻页结束状态。
enum LoadAllPagesStatus { completed, cancelled, failed, superseded }

/// 批量翻页结束结果。
@immutable
class LoadAllPagesResult {
  const LoadAllPagesResult({
    required this.status,
    required this.loadedCount,
    required this.total,
    this.failedPage,
    this.error,
  });

  final LoadAllPagesStatus status;
  final int loadedCount;
  final int total;
  final int? failedPage;
  final Object? error;
}

/// [PagedListState] 的局部补丁原语：事件/乐观更新后就地修正 items / total /
/// hasMore，保持其余分页字段不变。
extension PagedListStatePatch<T> on PagedListState<T> {
  /// 移除所有匹配项并扣减 [PagedListState.total]（下限 0），无匹配时原样返回。
  PagedListState<T> removeWhere(bool Function(T) predicate) {
    final nextItems = items.where((item) => !predicate(item)).toList();
    if (nextItems.length == items.length) {
      return this;
    }
    final nextTotal = math.max(0, total - (items.length - nextItems.length));
    return copyWith(
      items: nextItems,
      total: nextTotal,
      hasMore: nextItems.length < nextTotal,
    );
  }

  /// 替换第一个匹配项，不改 [PagedListState.total] / [PagedListState.hasMore]。
  PagedListState<T> patchWhere(bool Function(T) matches, T Function(T) update) {
    final index = items.indexWhere(matches);
    if (index < 0) {
      return this;
    }
    final nextItems = List<T>.of(items);
    nextItems[index] = update(items[index]);
    return copyWith(items: nextItems);
  }
}

/// 分页 `AsyncNotifier` mixin：首屏加载/失败由外层 [AsyncValue] 表达，
/// 累加翻页与局部刷新由 [PagedListState] 承载；注册 provider 时应传
/// `retry: kNoAsyncNotifierRetry` 避免失败态自动重试。
mixin PagedAsyncNotifierMixin<S, T> on AsyncNotifier<S> {
  /// 「首页重置」代次：每次 [loadInitialPage] / [reload] / [refresh] 开始时 +1。
  /// 正在飞的 [loadMore] 在 await 返回后若发现代次已变，即视为结果作废。
  int _generation = 0;
  bool _isLoadingAll = false;

  @protected
  bool get isLoadingAll => _isLoadingAll;

  @protected
  int get initialPage => 1;

  @protected
  int get pageSize;

  /// 「加载全部」使用的每页条数；子类可覆写为 [pageSize] 的正整数倍（且不超过后端上限），
  /// 用于在待翻页较多时减少请求次数。
  @protected
  int get loadAllPageSize => pageSize;

  @protected
  String get initialLoadErrorText;

  @protected
  String get loadMoreErrorText;

  @protected
  Future<PaginatedResponseDto<T>> fetchPage(int page, int pageSize);

  /// 从 S 里取出 [PagedListState] 段。
  @protected
  PagedListState<T> pagedOf(S state);

  /// 把新的 [PagedListState] 应用回 S。
  @protected
  S applyPaged(S state, PagedListState<T> paged);

  /// [loadMore] 合并分页结果时的条目身份键，用于去重。
  @protected
  Object? itemKeyOf(T item) => item;

  /// 让当前正在飞的 [loadMore] 视为过期结果（回来后不再写回 State）。
  @protected
  void invalidateInFlightLoadMore() {
    _generation++;
  }

  /// 抓第一页并构造 [PagedListState]。抛出交给 [AsyncNotifier] 自动转 [AsyncError]。
  @protected
  Future<PagedListState<T>> loadInitialPage() async {
    _generation++;
    final response = await fetchPage(initialPage, pageSize);
    return PagedListState<T>.fromFirstPage(response);
  }

  /// 强制重新加载：切 [AsyncLoading] → 拉第一页 → 覆盖回 State。
  Future<void> reload({S Function(S current)? updateBaseState}) async {
    _generation++;
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      try {
        await future;
      } catch (_) {
        // 已切 AsyncError，UI 侧展示错误；这里吞异常避免污染调用点。
      }
      return;
    }
    final baseState = updateBaseState != null
        ? updateBaseState(current)
        : current;
    state = AsyncLoading<S>();
    final next = await AsyncValue.guard<S>(() async {
      final firstPage = await loadInitialPage();
      return applyPaged(baseState, firstPage);
    });
    if (ref.mounted) {
      state = next;
    }
  }

  /// 保留态刷新：不切 loading；失败返回错误消息由页面 toast。
  Future<String?> refresh() async {
    final current = state.value;
    if (current == null) {
      await reload();
      return null;
    }
    if (_isLoadingAll || pagedOf(current).isLoadingMore) {
      return null;
    }
    _generation++;
    try {
      final response = await fetchPage(initialPage, pageSize);
      if (!ref.mounted) return null;
      final currentAfter = state.value ?? current;
      state = AsyncData(
        applyPaged(currentAfter, PagedListState<T>.fromFirstPage(response)),
      );
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: initialLoadErrorText);
    }
  }

  /// 加载下一页。未 build / 已在加载 / 无更多时短路。
  /// 失败保留原列表并把 [loadMoreErrorText] 写进 State。
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null) return;
    final paged = pagedOf(current);
    if (_isLoadingAll || paged.isLoadingMore || !paged.hasMore) return;

    final generation = _generation;

    state = AsyncData(
      applyPaged(
        current,
        paged.copyWith(isLoadingMore: true, loadMoreErrorMessage: null),
      ),
    );

    try {
      final response = await fetchPage(paged.currentPage + 1, pageSize);
      if (!ref.mounted || generation != _generation) return;
      final currentAfter = state.value ?? current;
      final pagedAfter = pagedOf(currentAfter);
      final seenKeys = <Object?>{
        for (final item in pagedAfter.items) itemKeyOf(item),
      };
      final appended = <T>[
        for (final item in response.items)
          if (seenKeys.add(itemKeyOf(item))) item,
      ];
      final merged = <T>[...pagedAfter.items, ...appended];
      state = AsyncData(
        applyPaged(
          currentAfter,
          pagedAfter.copyWith(
            items: merged,
            currentPage: response.page,
            total: response.total,
            syncedAt: response.syncedAt,
            hasMore: appended.isNotEmpty && merged.length < response.total,
            isLoadingMore: false,
            loadMoreErrorMessage: null,
          ),
        ),
      );
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      final currentAfter = state.value ?? current;
      final currentPaged = pagedOf(currentAfter);
      state = AsyncData(
        applyPaged(
          currentAfter,
          currentPaged.copyWith(
            isLoadingMore: false,
            loadMoreErrorMessage: loadMoreErrorText,
            hasMore: currentPaged.items.length < currentPaged.total,
          ),
        ),
      );
    }
  }

  /// 串行翻页拉取剩余全部条目：过程只在内存累积并通过 [onProgress] 汇报，
  /// 结束、停止或某页失败时一次性把已拉到的数据写回 State，避免每页触发列表重建。
  Future<LoadAllPagesResult> loadAllPages({
    void Function(LoadAllPagesProgress progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final current = state.value;
    if (current == null) {
      return const LoadAllPagesResult(
        status: LoadAllPagesStatus.completed,
        loadedCount: 0,
        total: 0,
      );
    }
    final paged = pagedOf(current);
    if (_isLoadingAll || !paged.filterUpdate.isIdle) {
      return LoadAllPagesResult(
        status: LoadAllPagesStatus.superseded,
        loadedCount: paged.items.length,
        total: paged.total,
      );
    }
    if (!paged.hasMore) {
      return LoadAllPagesResult(
        status: LoadAllPagesStatus.completed,
        loadedCount: paged.items.length,
        total: paged.total,
      );
    }

    final normalPageSize = pageSize;
    final bulkPageSize = loadAllPageSize;
    assert(
      bulkPageSize >= normalPageSize && bulkPageSize % normalPageSize == 0,
      'loadAllPageSize must be a positive integer multiple of pageSize',
    );
    final multiplier = bulkPageSize ~/ normalPageSize;
    final remainingCount = math.max(0, paged.total - paged.items.length);
    final remainingNormalPages = remainingCount == 0
        ? 0
        : (remainingCount / normalPageSize).ceil();
    final fastTotalPages = paged.total == 0
        ? 0
        : (paged.total / bulkPageSize).ceil();

    final int stepPageSize;
    final int stepMultiplier;
    final int startStepPage;
    final bool restartFromFirstPage;
    if (multiplier > 1 &&
        paged.currentPage > 0 &&
        paged.currentPage % multiplier == 0) {
      stepPageSize = bulkPageSize;
      stepMultiplier = multiplier;
      startStepPage = (paged.currentPage ~/ multiplier) + 1;
      restartFromFirstPage = false;
    } else if (multiplier > 1 && fastTotalPages < remainingNormalPages) {
      stepPageSize = bulkPageSize;
      stepMultiplier = multiplier;
      startStepPage = initialPage;
      restartFromFirstPage = true;
    } else {
      stepPageSize = normalPageSize;
      stepMultiplier = 1;
      startStepPage = paged.currentPage + 1;
      restartFromFirstPage = false;
    }

    _isLoadingAll = true;
    _generation++;
    final generation = _generation;

    // 先置位 isLoadingMore，阻止滚动视图在此期间自动触发 loadMore。
    state = AsyncData(
      applyPaged(
        current,
        paged.copyWith(isLoadingMore: true, loadMoreErrorMessage: null),
      ),
    );

    final workingItems = restartFromFirstPage ? <T>[] : List<T>.of(paged.items);
    final seenKeys = <Object?>{
      for (final item in workingItems) itemKeyOf(item),
    };
    var committedPages = 0;
    var lastNormalPage = paged.currentPage;
    var latestTotal = paged.total;
    var latestSyncedAt = paged.syncedAt;
    var nextHasMore = paged.hasMore;

    void commit() {
      if (!ref.mounted || generation != _generation) return;
      final currentAfter = state.value ?? current;
      final pagedAfter = pagedOf(currentAfter);
      if (committedPages == 0) {
        state = AsyncData(
          applyPaged(
            currentAfter,
            pagedAfter.copyWith(
              isLoadingMore: false,
              loadMoreErrorMessage: null,
            ),
          ),
        );
        return;
      }
      state = AsyncData(
        applyPaged(
          currentAfter,
          pagedAfter.copyWith(
            items: workingItems,
            currentPage: lastNormalPage,
            total: latestTotal,
            syncedAt: latestSyncedAt,
            hasMore: nextHasMore,
            isLoadingMore: false,
            loadMoreErrorMessage: null,
          ),
        ),
      );
    }

    int effectiveLoadedCount() =>
        committedPages == 0 ? paged.items.length : workingItems.length;

    try {
      for (var stepPage = startStepPage; ; stepPage++) {
        if (isCancelled?.call() ?? false) {
          commit();
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.cancelled,
            loadedCount: effectiveLoadedCount(),
            total: latestTotal,
          );
        }

        final PaginatedResponseDto<T> response;
        try {
          response = await fetchPage(stepPage, stepPageSize);
        } catch (error) {
          if (!ref.mounted || generation != _generation) {
            return LoadAllPagesResult(
              status: LoadAllPagesStatus.superseded,
              loadedCount: effectiveLoadedCount(),
              total: latestTotal,
            );
          }
          commit();
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.failed,
            loadedCount: effectiveLoadedCount(),
            total: latestTotal,
            failedPage: stepPage,
            error: error,
          );
        }

        if (!ref.mounted || generation != _generation) {
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.superseded,
            loadedCount: effectiveLoadedCount(),
            total: latestTotal,
          );
        }

        var added = 0;
        for (final item in response.items) {
          if (seenKeys.add(itemKeyOf(item))) {
            workingItems.add(item);
            added++;
          }
        }
        final skipped = response.items.length - added;
        committedPages++;
        latestTotal = response.total;
        latestSyncedAt = response.syncedAt;
        lastNormalPage = stepPage * stepMultiplier;
        nextHasMore = added > 0 && workingItems.length < latestTotal;

        final estimatedTotalPages = nextHasMore
            ? math.max(stepPage + 1, (latestTotal / stepPageSize).ceil())
            : stepPage;
        onProgress?.call(
          LoadAllPagesProgress(
            page: stepPage,
            totalPages: estimatedTotalPages,
            loadedCount: workingItems.length,
            total: latestTotal,
            addedCount: added,
            skippedDuplicates: skipped,
          ),
        );

        if (!nextHasMore) {
          commit();
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.completed,
            loadedCount: workingItems.length,
            total: latestTotal,
          );
        }

        if (isCancelled?.call() ?? false) {
          commit();
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.cancelled,
            loadedCount: workingItems.length,
            total: latestTotal,
          );
        }
      }
    } finally {
      _isLoadingAll = false;
    }
  }
}

/// 筛选驱动分页 mixin：UI 先同步写筛选并保留旧列表 → 尾随防抖请求第一页 →
/// latest-wins 写回。`F` 须具值相等语义；`fetchPage` 从 [activeFilter] 读参数。
mixin FilterablePagedAsyncNotifierMixin<S, T, F>
    on PagedAsyncNotifierMixin<S, T> {
  /// 首次 build 的默认筛选。
  @protected
  F get initialFilter;

  late F _activeFilter = initialFilter;

  late final DebouncedLatestRequest _filterRequests = DebouncedLatestRequest(
    delay: filterDebounceDuration,
  );
  bool _filterDisposeAttached = false;

  /// 当前生效的筛选；`fetchPage` 从它读参数拼请求。
  @protected
  F get activeFilter => _activeFilter;

  /// 筛选控件的尾随防抖时长。业务域原则上保持默认值；测试可覆写为零。
  @protected
  Duration get filterDebounceDuration => const Duration(milliseconds: 250);

  @protected
  String get filterUpdateErrorText =>
      ref.read(appLocalizationsProvider).errorFilterUpdateFailed;

  /// 把新筛选值写进 State（连带清多选等副作用）。注意把 filter 字段本身也写入。
  @protected
  S applyFilterToState(S state, F filter);

  void _ensureFilterDisposeGuard() {
    if (_filterDisposeAttached) return;
    _filterDisposeAttached = true;
    // 用 cancel 而不是 dispose：provider 重建（invalidate）也会执行这里注册的
    // onDispose，dispose 会把协调器永久标记为已销毁，重建后的筛选请求再也写不回。
    ref.onDispose(_filterRequests.cancel);
  }

  /// 应用新筛选状态。值对象相等则短路；变化时先同步更新 State，再尾随
  /// 防抖请求第一页。返回 Future 在请求完成或被更新请求取代后正常结束。
  Future<void> applyFilterState(F next) {
    if (_activeFilter == next) return Future<void>.value();
    _activeFilter = next;
    _ensureFilterDisposeGuard();
    _writePendingFilter(next, filterUpdate: const FilterUpdateState.waiting());
    return _filterRequests.schedule(_loadSelectedFilter);
  }

  /// 立即重试当前筛选，跳过防抖窗口。
  Future<void> retryFilter() {
    _ensureFilterDisposeGuard();
    _writePendingFilter(
      _activeFilter,
      applyFilter: false,
      filterUpdate: const FilterUpdateState.loading(),
    );
    return _filterRequests.runNow(_loadSelectedFilter);
  }

  /// 取消尚在防抖窗口或飞行中的筛选请求（如外层执行整页重载前）。
  @protected
  void cancelPendingFilter() => _filterRequests.cancel();

  void _writePendingFilter(
    F next, {
    required FilterUpdateState filterUpdate,
    bool applyFilter = true,
  }) {
    final current = state.value;
    if (current == null) return;

    invalidateInFlightLoadMore();
    final currentPaged = pagedOf(current);
    final pendingPaged = currentPaged.copyWith(
      isLoadingMore: false,
      loadMoreErrorMessage: null,
      filterUpdate: filterUpdate,
    );
    final base = applyPaged(current, pendingPaged);
    state = AsyncData(applyFilter ? applyFilterToState(base, next) : base);
  }

  Future<void> _loadSelectedFilter(int requestId) async {
    final current = state.value;
    if (current == null) {
      // 初次 build 尚未形成可保留的数据，沿用首屏 AsyncValue 语义。
      await super.reload();
      return;
    }

    if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
    state = AsyncData(
      applyPaged(
        current,
        pagedOf(current).copyWith(
          isLoadingMore: false,
          loadMoreErrorMessage: null,
          filterUpdate: const FilterUpdateState.loading(),
        ),
      ),
    );

    try {
      final firstPage = await loadInitialPage();
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final now = state.value ?? current;
      state = AsyncData(applyPaged(now, firstPage));
    } catch (error) {
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final now = state.value ?? current;
      state = AsyncData(
        applyPaged(
          now,
          pagedOf(now).copyWith(
            isLoadingMore: false,
            loadMoreErrorMessage: null,
            filterUpdate: FilterUpdateState.failed(
              ref.apiErrorMessage(error, fallback: filterUpdateErrorText),
            ),
          ),
        ),
      );
    }
  }

  @override
  Future<void> loadMore() {
    final current = state.value;
    if (current != null && !pagedOf(current).filterUpdate.isIdle) {
      return Future<void>.value();
    }
    return super.loadMore();
  }

  @override
  Future<String?> refresh() async {
    if (isLoadingAll) return null;
    await retryFilter();
    if (!ref.mounted) return null;
    final current = state.value;
    return current == null ? null : pagedOf(current).filterUpdate.errorMessage;
  }

  @override
  Future<void> reload({S Function(S current)? updateBaseState}) {
    if (_filterDisposeAttached) _filterRequests.cancel();
    return super.reload(updateBaseState: updateBaseState);
  }
}

/// 分页页面本体只关心的字段。
///
/// [PagedListState.isLoadingMore] / [PagedListState.loadMoreErrorMessage] 由
/// 独立页脚订阅，因此不进入本快照。翻页开始/结束时 items 仍是同一个列表，
/// Riverpod 的 record 相等判断会跳过页面重建；只有新一页合并后才通知。
typedef PagedViewSnapshot<T> = ({
  List<T> items,
  int total,
  FilterUpdateState filterUpdate,
  bool isInitialLoading,
  Object? initialError,
});

PagedViewSnapshot<T> pagedViewSnapshot<S, T>(
  AsyncValue<S> asyncState,
  PagedListState<T> Function(S state) pagedOf,
) {
  final state = asyncState.value;
  final paged = state == null ? null : pagedOf(state);
  return (
    items: paged?.items ?? const <Never>[],
    total: paged?.total ?? 0,
    filterUpdate: paged?.filterUpdate ?? const FilterUpdateState.idle(),
    isInitialLoading: asyncState.isLoading && !asyncState.hasValue,
    initialError: asyncState.hasError && !asyncState.hasValue
        ? asyncState.error
        : null,
  );
}
