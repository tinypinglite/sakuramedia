import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';

typedef _Fetcher =
    Future<PaginatedResponseDto<int>> Function(int page, int pageSize);
typedef _CompositeState = ({PagedListState<int> paged, Set<int> selected});

final _fetcherProvider = Provider<_Fetcher>(
  (_) => throw UnimplementedError('override _fetcherProvider in test'),
);

class _TestPagedNotifier extends AsyncNotifier<_CompositeState>
    with PagedAsyncNotifierMixin<_CompositeState, int> {
  @override
  int get pageSize => 3;

  @override
  String get initialLoadErrorText => 'initial-err';

  @override
  String get loadMoreErrorText => 'load-more-err';

  @override
  PagedListState<int> pagedOf(_CompositeState state) => state.paged;

  @override
  _CompositeState applyPaged(
    _CompositeState state,
    PagedListState<int> paged,
  ) => (paged: paged, selected: state.selected);

  @override
  Future<PaginatedResponseDto<int>> fetchPage(int page, int pageSize) =>
      ref.read(_fetcherProvider)(page, pageSize);

  @override
  Future<_CompositeState> build() async =>
      (paged: await loadInitialPage(), selected: const <int>{});

  void patchRemove(int value) {
    final current = state.requireValue;
    state = AsyncData((
      paged: current.paged.removeWhere((item) => item == value),
      selected: current.selected,
    ));
  }

  void toggleSelection(int id) {
    final current = state.value;
    if (current == null) return;
    final next = Set<int>.of(current.selected);
    if (!next.remove(id)) next.add(id);
    state = AsyncData((paged: current.paged, selected: next));
  }
}

final _pagedProvider =
    AsyncNotifierProvider<_TestPagedNotifier, _CompositeState>(
      _TestPagedNotifier.new,
      retry: (_, __) => null,
    );

class _BulkTestPagedNotifier extends AsyncNotifier<_CompositeState>
    with PagedAsyncNotifierMixin<_CompositeState, int> {
  @override
  int get pageSize => 2;

  @override
  int get loadAllPageSize => 6;

  @override
  String get initialLoadErrorText => 'initial-err';

  @override
  String get loadMoreErrorText => 'load-more-err';

  @override
  PagedListState<int> pagedOf(_CompositeState state) => state.paged;

  @override
  _CompositeState applyPaged(
    _CompositeState state,
    PagedListState<int> paged,
  ) => (paged: paged, selected: state.selected);

  @override
  Future<PaginatedResponseDto<int>> fetchPage(int page, int pageSize) =>
      ref.read(_fetcherProvider)(page, pageSize);

  @override
  Future<_CompositeState> build() async =>
      (paged: await loadInitialPage(), selected: const <int>{});
}

final _bulkPagedProvider =
    AsyncNotifierProvider<_BulkTestPagedNotifier, _CompositeState>(
      _BulkTestPagedNotifier.new,
      retry: (_, _) => null,
    );

ProviderContainer _makeContainer(_Fetcher fetcher) =>
    ProviderContainer(overrides: [_fetcherProvider.overrideWithValue(fetcher)]);

PaginatedResponseDto<int> _page({
  required int page,
  required List<int> items,
  required int total,
}) => PaginatedResponseDto<int>(
  items: items,
  page: page,
  pageSize: 3,
  total: total,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PagedListState.canAutoLoadMore 只在有下一页且空闲无错时为 true', () {
    const paged = PagedListState<int>(
      items: [1],
      currentPage: 1,
      total: 2,
      hasMore: true,
    );

    expect(paged.canAutoLoadMore, isTrue);
    expect(paged.copyWith(hasMore: false).canAutoLoadMore, isFalse);
    expect(paged.copyWith(isLoadingMore: true).canAutoLoadMore, isFalse);
    expect(
      paged.copyWith(loadMoreErrorMessage: 'boom').canAutoLoadMore,
      isFalse,
    );
    expect(
      paged
          .copyWith(filterUpdate: const FilterUpdateState.waiting())
          .canAutoLoadMore,
      isFalse,
    );
  });

  test('build 加载首页，loadMore 追加页并维护 hasMore 与终态短路', () async {
    var calls = 0;
    final container = _makeContainer((page, _) async {
      calls += 1;
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 5);
      if (page == 2) return _page(page: 2, items: [4, 5], total: 5);
      throw StateError('unexpected page $page');
    });
    addTearDown(container.dispose);

    final first = (await container.read(_pagedProvider.future)).paged;
    expect(first.items, [1, 2, 3]);
    expect(first.currentPage, 1);
    expect(first.total, 5);
    expect(first.hasMore, isTrue);

    await container.read(_pagedProvider.notifier).loadMore();
    final second = container.read(_pagedProvider).requireValue.paged;
    expect(second.items, [1, 2, 3, 4, 5]);
    expect(second.currentPage, 2);
    expect(second.hasMore, isFalse);

    await container.read(_pagedProvider.notifier).loadMore();
    expect(calls, 2);
  });

  test('loadMore 遇到空页停止翻页，并跳过已存在条目', () async {
    var emptyCalls = 0;
    final emptyContainer = _makeContainer((page, _) async {
      emptyCalls += 1;
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 6);
      return _page(page: page, items: const [], total: 6);
    });
    addTearDown(emptyContainer.dispose);

    await emptyContainer.read(_pagedProvider.future);
    await emptyContainer.read(_pagedProvider.notifier).loadMore();
    await emptyContainer.read(_pagedProvider.notifier).loadMore();
    final emptyState = emptyContainer.read(_pagedProvider).requireValue.paged;
    expect(emptyState.items, [1, 2, 3]);
    expect(emptyState.hasMore, isFalse);
    expect(emptyCalls, 2);

    final dedupContainer = _makeContainer((page, _) async {
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 6);
      if (page == 2) return _page(page: 2, items: [3, 4, 5], total: 6);
      return _page(page: 3, items: [6], total: 6);
    });
    addTearDown(dedupContainer.dispose);

    await dedupContainer.read(_pagedProvider.future);
    final notifier = dedupContainer.read(_pagedProvider.notifier);
    await notifier.loadMore();
    await notifier.loadMore();
    final dedupState = dedupContainer.read(_pagedProvider).requireValue.paged;
    expect(dedupState.items, [1, 2, 3, 4, 5, 6]);
    expect(dedupState.hasMore, isFalse);
  });

  test('loadMore 失败保留已有数据并写入错误文案', () async {
    final container = _makeContainer((page, _) async {
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 6);
      throw StateError('boom');
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    await container.read(_pagedProvider.notifier).loadMore();

    final s = container.read(_pagedProvider).requireValue.paged;
    expect(s.items, [1, 2, 3]);
    expect(s.loadMoreErrorMessage, 'load-more-err');
    expect(s.isLoadingMore, isFalse);
    expect(s.hasMore, isTrue);
  });

  test('reload 支持错误恢复、重置首页及 updateBaseState 补丁', () async {
    var call = 0;
    final container = _makeContainer((page, _) async {
      call += 1;
      if (call == 1) throw StateError('first fails');
      return _page(page: 1, items: [call * 10], total: 1);
    });
    addTearDown(container.dispose);

    await expectLater(container.read(_pagedProvider.future), throwsStateError);
    expect(container.read(_pagedProvider).hasError, isTrue);

    await container.read(_pagedProvider.notifier).reload();
    await container.read(_pagedProvider.future);
    expect(container.read(_pagedProvider).requireValue.paged.items, [20]);

    container.read(_pagedProvider.notifier).toggleSelection(99);
    await container
        .read(_pagedProvider.notifier)
        .reload(
          updateBaseState: (s) => (paged: s.paged, selected: const <int>{}),
        );
    final after = container.read(_pagedProvider).requireValue;
    expect(after.paged.items, [30]);
    expect(after.selected, isEmpty);
  });

  test('refresh 成功原子替换首页，失败保留旧条目并返回错误文案', () async {
    var shouldFail = false;
    var version = 0;
    final container = _makeContainer((page, _) async {
      if (shouldFail) throw StateError('boom');
      version += 1;
      return _page(page: 1, items: [version], total: 1);
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    expect(await container.read(_pagedProvider.notifier).refresh(), isNull);
    expect(container.read(_pagedProvider).requireValue.paged.items, [2]);

    shouldFail = true;
    expect(
      await container.read(_pagedProvider.notifier).refresh(),
      'initial-err',
    );
    expect(container.read(_pagedProvider).requireValue.paged.items, [2]);
  });

  test('reload 期间在途 loadMore 响应因代次过时被丢弃', () async {
    final page2Completer = Completer<PaginatedResponseDto<int>>();
    var page1Calls = 0;
    final container = _makeContainer((page, _) async {
      if (page == 1) {
        page1Calls += 1;
        return page1Calls == 1
            ? _page(page: 1, items: [1, 2, 3], total: 6)
            : _page(page: 1, items: [100, 200, 300], total: 3);
      }
      return page2Completer.future;
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    final loadMoreFuture = container.read(_pagedProvider.notifier).loadMore();
    await container.read(_pagedProvider.notifier).reload();

    page2Completer.complete(_page(page: 2, items: [4, 5, 6], total: 6));
    await loadMoreFuture;

    final finalState = container.read(_pagedProvider).requireValue.paged;
    expect(finalState.items, [100, 200, 300]);
    expect(finalState.currentPage, 1);
    expect(finalState.total, 3);
    expect(finalState.isLoadingMore, isFalse);
  });

  test('loadMore 以 await 后状态为基线合并，保留期间就地删除与多选状态', () async {
    final page2Completer = Completer<PaginatedResponseDto<int>>();
    final container = _makeContainer((page, _) async {
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 6);
      return page2Completer.future;
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    final notifier = container.read(_pagedProvider.notifier);
    final loadMoreFuture = notifier.loadMore();
    notifier.patchRemove(2);
    notifier.toggleSelection(1);

    page2Completer.complete(_page(page: 2, items: [4, 5, 6], total: 6));
    await loadMoreFuture;

    final state = container.read(_pagedProvider).requireValue;
    expect(state.paged.items, [1, 3, 4, 5, 6]);
    expect(state.paged.currentPage, 2);
    expect(state.paged.isLoadingMore, isFalse);
    expect(state.selected, {1});
  });

  test('loadAllPages 顺序翻完剩余页、去重并汇报每页进度且只在开始和结束写回两次', () async {
    final container = _makeContainer((page, _) async {
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 7);
      if (page == 2) return _page(page: 2, items: [3, 4, 5], total: 7);
      if (page == 3) return _page(page: 3, items: [6, 7], total: 7);
      throw StateError('unexpected page $page');
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    var notifications = 0;
    container.listen(_pagedProvider, (_, _) => notifications++);

    final progressEvents = <LoadAllPagesProgress>[];
    final result = await container
        .read(_pagedProvider.notifier)
        .loadAllPages(onProgress: progressEvents.add);

    expect(result.status, LoadAllPagesStatus.completed);
    expect(result.loadedCount, 7);
    expect(result.total, 7);
    expect(notifications, 2);
    expect(progressEvents, hasLength(2));
    expect(progressEvents[0].page, 2);
    expect(progressEvents[0].addedCount, 2);
    expect(progressEvents[0].skippedDuplicates, 1);
    expect(progressEvents[0].loadedCount, 5);
    expect(progressEvents[1].page, 3);
    expect(progressEvents[1].addedCount, 2);
    expect(progressEvents[1].skippedDuplicates, 0);
    expect(progressEvents[1].loadedCount, 7);

    final paged = container.read(_pagedProvider).requireValue.paged;
    expect(paged.items, [1, 2, 3, 4, 5, 6, 7]);
    expect(paged.currentPage, 3);
    expect(paged.hasMore, isFalse);
    expect(paged.isLoadingMore, isFalse);
  });

  test('loadAllPages 使用大页加速并在中途失败后保留进度且从失败页继续', () async {
    final requested = <(int, int)>[];
    var failBulkPage2 = true;
    final container = _makeContainer((page, pageSize) async {
      requested.add((page, pageSize));
      if (pageSize == 2 && page == 1) {
        return PaginatedResponseDto<int>(
          items: const [1, 2],
          page: 1,
          pageSize: 2,
          total: 14,
        );
      }
      if (pageSize == 6 && page == 1) {
        return PaginatedResponseDto<int>(
          items: const [1, 2, 3, 4, 5, 6],
          page: 1,
          pageSize: 6,
          total: 14,
        );
      }
      if (pageSize == 6 && page == 2) {
        if (failBulkPage2) {
          throw StateError('bulk page 2 failed');
        }
        return PaginatedResponseDto<int>(
          items: const [7, 8, 9, 10, 11, 12],
          page: 2,
          pageSize: 6,
          total: 14,
        );
      }
      if (pageSize == 6 && page == 3) {
        return PaginatedResponseDto<int>(
          items: const [13, 14],
          page: 3,
          pageSize: 6,
          total: 14,
        );
      }
      throw StateError('unexpected fetch ($page, $pageSize)');
    });
    addTearDown(container.dispose);

    await container.read(_bulkPagedProvider.future);
    final notifier = container.read(_bulkPagedProvider.notifier);

    final firstRun = await notifier.loadAllPages();
    expect(firstRun.status, LoadAllPagesStatus.failed);
    expect(firstRun.failedPage, 2);
    expect(firstRun.loadedCount, 6);

    final midState = container.read(_bulkPagedProvider).requireValue.paged;
    expect(midState.items, [1, 2, 3, 4, 5, 6]);
    expect(midState.currentPage, 3);
    expect(midState.hasMore, isTrue);

    failBulkPage2 = false;
    final resumedRun = await notifier.loadAllPages();
    expect(resumedRun.status, LoadAllPagesStatus.completed);
    expect(resumedRun.loadedCount, 14);
    expect(requested, [(1, 2), (1, 6), (2, 6), (2, 6), (3, 6)]);

    final finalState = container.read(_bulkPagedProvider).requireValue.paged;
    expect(finalState.items, [for (var i = 1; i <= 14; i++) i]);
    expect(finalState.currentPage, 9);
    expect(finalState.hasMore, isFalse);
  });

  test('loadAllPages 收到取消信号时立即停止并保留已加载数据', () async {
    var cancelled = false;
    final container = _makeContainer((page, _) async {
      if (page == 1) return _page(page: 1, items: [1, 2, 3], total: 9);
      if (page == 2) return _page(page: 2, items: [4, 5, 6], total: 9);
      throw StateError('should not fetch page $page');
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    final result = await container
        .read(_pagedProvider.notifier)
        .loadAllPages(
          onProgress: (_) => cancelled = true,
          isCancelled: () => cancelled,
        );

    expect(result.status, LoadAllPagesStatus.cancelled);
    expect(result.loadedCount, 6);
    final paged = container.read(_pagedProvider).requireValue.paged;
    expect(paged.items, [1, 2, 3, 4, 5, 6]);
    expect(paged.currentPage, 2);
    expect(paged.hasMore, isTrue);
  });

  test('loadAllPages 在并发 reload 发生时返回 superseded 并丢弃过期结果', () async {
    final page2Started = Completer<void>();
    final page2Gate = Completer<PaginatedResponseDto<int>>();
    var page1Calls = 0;
    final container = _makeContainer((page, _) async {
      if (page == 1) {
        page1Calls += 1;
        return page1Calls == 1
            ? _page(page: 1, items: [1, 2, 3], total: 6)
            : _page(page: 1, items: [100], total: 1);
      }
      page2Started.complete();
      return page2Gate.future;
    });
    addTearDown(container.dispose);

    await container.read(_pagedProvider.future);
    final notifier = container.read(_pagedProvider.notifier);
    final future = notifier.loadAllPages();
    await page2Started.future;

    await notifier.reload();
    page2Gate.complete(_page(page: 2, items: [4, 5, 6], total: 6));
    final result = await future;

    expect(result.status, LoadAllPagesStatus.superseded);
    final paged = container.read(_pagedProvider).requireValue.paged;
    expect(paged.items, [100]);
    expect(paged.total, 1);
    expect(paged.hasMore, isFalse);
  });
}
