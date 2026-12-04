import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

const Object _unset = Object();

/// 资源导入页的任务列表状态（包含进行中任务与分页导入历史）。
@immutable
class MediaImportHistoryState {
  const MediaImportHistoryState({
    required this.paged,
    this.isRefreshing = false,
    this.refreshErrorMessage,
  });

  final PagedListState<ImportTaskRunDto> paged;
  final bool isRefreshing;
  final String? refreshErrorMessage;

  List<ImportTaskRunDto> get activeRuns => [
    for (final run in paged.items)
      if (run.isActive) run,
  ];

  List<ImportTaskRunDto> get historyRuns => [
    for (final run in paged.items)
      if (!run.isActive) run,
  ];

  bool get hasActiveRuns => paged.items.any((run) => run.isActive);

  bool get canAutoLoadMore => !isRefreshing && paged.canAutoLoadMore;

  MediaImportHistoryState copyWith({
    PagedListState<ImportTaskRunDto>? paged,
    bool? isRefreshing,
    Object? refreshErrorMessage = _unset,
  }) => MediaImportHistoryState(
    paged: paged ?? this.paged,
    isRefreshing: isRefreshing ?? this.isRefreshing,
    refreshErrorMessage: identical(refreshErrorMessage, _unset)
        ? this.refreshErrorMessage
        : refreshErrorMessage as String?,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaImportHistoryState &&
          other.paged == paged &&
          other.isRefreshing == isRefreshing &&
          other.refreshErrorMessage == refreshErrorMessage;

  @override
  int get hashCode => Object.hash(paged, isRefreshing, refreshErrorMessage);
}

final mediaImportHistoryProvider =
    AsyncNotifierProvider.autoDispose<
      MediaImportHistory,
      MediaImportHistoryState
    >(MediaImportHistory.new, retry: kNoAsyncNotifierRetry);

class MediaImportHistory extends AsyncNotifier<MediaImportHistoryState>
    with PagedAsyncNotifierMixin<MediaImportHistoryState, ImportTaskRunDto> {
  static const Duration _pollingInterval = Duration(seconds: 3);

  Timer? _pollTimer;
  bool _isPolling = false;
  bool _pollingEnabled = true;

  @override
  int get pageSize => 20;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).mediaImportHistoryLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).mediaImportHistoryLoadMoreFailed;

  @override
  Future<MediaImportHistoryState> build() async {
    invalidateOnSessionChange(ref);
    ref.onDispose(() {
      _pollTimer?.cancel();
      _pollTimer = null;
    });
    final paged = await loadInitialPage();
    final initial = MediaImportHistoryState(paged: paged);
    if (ref.mounted) {
      _syncPollingTimer(hasActiveRuns: initial.hasActiveRuns);
    }
    return initial;
  }

  @override
  PagedListState<ImportTaskRunDto> pagedOf(MediaImportHistoryState state) =>
      state.paged;

  @override
  MediaImportHistoryState applyPaged(
    MediaImportHistoryState state,
    PagedListState<ImportTaskRunDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  Object? itemKeyOf(ImportTaskRunDto item) => item.id;

  @override
  Future<PaginatedResponseDto<ImportTaskRunDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(mediaImportApiProvider)
      .getImports(page: page, pageSize: pageSize);

  @override
  Future<void> reload({
    MediaImportHistoryState Function(MediaImportHistoryState current)?
    updateBaseState,
  }) async {
    await super.reload(updateBaseState: updateBaseState);
    if (ref.mounted) {
      _syncPollingTimer();
    }
  }

  @override
  Future<String?> refresh() async {
    final now = state.value;
    if (now == null) {
      await reload();
      return null;
    }
    if (now.isRefreshing || now.paged.isLoadingMore) return null;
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
      _syncPollingTimer();
    }
    return errorMessage;
  }

  void pausePolling() {
    _pollingEnabled = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> resumePolling() async {
    if (_pollingEnabled) return;
    _pollingEnabled = true;
    if (!ref.mounted || !state.hasValue) return;
    _syncPollingTimer();
    if (state.value!.hasActiveRuns) {
      await _pollPageOne();
    }
  }

  void _syncPollingTimer({bool? hasActiveRuns}) {
    final shouldPoll =
        ref.mounted &&
        _pollingEnabled &&
        (hasActiveRuns ?? (state.value?.hasActiveRuns ?? false));
    if (!shouldPoll) {
      _pollTimer?.cancel();
      _pollTimer = null;
      return;
    }
    _pollTimer ??= Timer.periodic(_pollingInterval, (_) => _pollPageOne());
  }

  Future<void> _pollPageOne() async {
    final current = state.value;
    if (!ref.mounted ||
        !_pollingEnabled ||
        current == null ||
        current.isRefreshing ||
        current.paged.isLoadingMore ||
        _isPolling) {
      return;
    }
    _isPolling = true;
    try {
      final response = await fetchPage(initialPage, pageSize);
      final now = state.value;
      if (!ref.mounted ||
          !_pollingEnabled ||
          now == null ||
          now.isRefreshing ||
          now.paged.isLoadingMore) {
        return;
      }
      final currentPaged = now.paged;
      final PagedListState<ImportTaskRunDto> nextPaged;
      if (currentPaged.currentPage <= 1) {
        nextPaged = currentPaged.copyWith(
          items: response.items,
          currentPage: response.page,
          total: response.total,
          hasMore: response.items.length < response.total,
          loadMoreErrorMessage: null,
        );
      } else {
        final pageOneIds = {for (final item in response.items) item.id};
        final tail = [
          for (final item in currentPaged.items)
            if (!pageOneIds.contains(item.id)) item,
        ];
        final merged = [...response.items, ...tail];
        nextPaged = currentPaged.copyWith(
          items: merged,
          total: response.total,
          hasMore: merged.length < response.total,
          loadMoreErrorMessage: null,
        );
      }
      final nextState = now.copyWith(paged: nextPaged);
      if (nextState != now) {
        state = AsyncData(nextState);
      }
      _syncPollingTimer();
    } catch (_) {
      // 轮询失败保持上次快照，等待下一周期重试。
    } finally {
      _isPolling = false;
    }
  }
}

/// 某个导入任务运行记录的失败文件列表。
///
/// 弹层打开期间由承载组件按 3 秒节奏 invalidate，用于把「重试中」条目推进到
/// 已解决/待处理。
final failedImportItemsProvider = FutureProvider.autoDispose
    .family<List<ImportFailedItemDto>, int>((ref, taskRunId) {
      return ref
          .read(mediaImportApiProvider)
          .getFailedItems(taskRunId: taskRunId);
    });

@immutable
class ImportMetadataMatchState {
  const ImportMetadataMatchState({
    this.isLoading = false,
    this.hasSearched = false,
    this.response,
    this.errorMessage,
  });

  final bool isLoading;
  final bool hasSearched;
  final ImportMetadataSearchResponseDto? response;
  final String? errorMessage;
}

typedef ImportMetadataMatchKey = ({int taskRunId, String itemId});

/// 单个失败文件的人工元数据搜索状态；结果按 (任务运行, 失败项) 隔离。
final importMetadataMatchProvider = NotifierProvider.autoDispose
    .family<
      ImportMetadataMatch,
      ImportMetadataMatchState,
      ImportMetadataMatchKey
    >(ImportMetadataMatch.new);

class ImportMetadataMatch extends Notifier<ImportMetadataMatchState> {
  ImportMetadataMatch(this.key);

  final ImportMetadataMatchKey key;

  @override
  ImportMetadataMatchState build() => const ImportMetadataMatchState();

  Future<void> search(String movieNumber) async {
    final number = movieNumber.trim();
    if (!ref.mounted || state.isLoading || number.isEmpty) return;
    state = const ImportMetadataMatchState(isLoading: true, hasSearched: true);
    ImportMetadataSearchResponseDto? response;
    String? errorMessage;
    try {
      response = await ref
          .read(mediaImportApiProvider)
          .searchMetadataCandidates(
            taskRunId: key.taskRunId,
            itemId: key.itemId,
            movieNumber: number,
          );
    } catch (_) {
      errorMessage = ref
          .read(appLocalizationsProvider)
          .mediaImportMetadataSearchFailed;
    }
    if (!ref.mounted) return;
    state = ImportMetadataMatchState(
      hasSearched: true,
      response: response,
      errorMessage: errorMessage,
    );
  }
}
