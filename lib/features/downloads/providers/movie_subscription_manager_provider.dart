import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_subscription_batch_dto.dart';
import 'package:sakuramedia/features/movies/presentation/movie_subscription_toggle_result.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/providers/session_scoped_invalidation.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 订阅管理列表的筛选状态（状态分段签 + 顶栏搜索/排序）。
@immutable
class MovieSubscriptionFilterState {
  const MovieSubscriptionFilterState({
    this.status,
    this.sort = MovieSubscriptionSort.subscribedAtDesc,
    this.search = '',
  });

  /// 默认落在「缺资源」而不是「全部」，优先暴露需要关注的待办项。
  static const MovieSubscriptionFilterState initial =
      MovieSubscriptionFilterState(status: MovieSubscriptionStatus.missing);

  final MovieSubscriptionStatus? status;
  final MovieSubscriptionSort sort;
  final String search;

  MovieSubscriptionFilterState copyWith({
    Object? status = _sentinel,
    MovieSubscriptionSort? sort,
    String? search,
  }) {
    return MovieSubscriptionFilterState(
      status: identical(status, _sentinel)
          ? this.status
          : status as MovieSubscriptionStatus?,
      sort: sort ?? this.sort,
      search: search ?? this.search,
    );
  }

  String get trimmedSearch => search.trim();
  bool get hasSearch => trimmedSearch.isNotEmpty;
  MovieSubscriptionSortField get sortField => sort.field;
  SortDirection get sortDirection => sort.direction;

  MovieSubscriptionFilterState withSortField(
    MovieSubscriptionSortField field,
  ) => copyWith(sort: field.withDirection(sortDirection));

  MovieSubscriptionFilterState withSortDirection(SortDirection direction) =>
      copyWith(sort: sortField.withDirection(direction));

  bool get hasActiveFilters => hasSearch;
  bool get isPanelDefault => !hasActiveFilters;

  /// 只清面板搜索，保留当前分段签与排序。
  MovieSubscriptionFilterState resetPanel() =>
      MovieSubscriptionFilterState(status: status, sort: sort);

  String triggerLabel(AppLocalizations l10n) => hasSearch
      ? l10n.subscriptionFilterTriggerSearch(trimmedSearch)
      : l10n.subscriptionFilterTriggerAll;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MovieSubscriptionFilterState &&
        other.status == status &&
        other.sort == sort &&
        other.search == search;
  }

  @override
  int get hashCode => Object.hash(status, sort, search);
}

enum MovieSubscriptionBatchAction { unsubscribe, resetAllExhausted }

@immutable
class MovieSubscriptionActionResult {
  const MovieSubscriptionActionResult.success(this.affectedCount)
    : errorMessage = null;

  const MovieSubscriptionActionResult.failure(String message)
    : affectedCount = 0,
      errorMessage = message;

  final int affectedCount;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

@immutable
class MovieSubscriptionManagerState {
  const MovieSubscriptionManagerState({
    required this.paged,
    required this.filter,
    this.pendingMovieNumbers = const <String>{},
    this.runningBatchAction,
  });

  static const MovieSubscriptionManagerState initial =
      MovieSubscriptionManagerState(
        paged: PagedListState<MovieSubscriptionListItemDto>(),
        filter: MovieSubscriptionFilterState.initial,
      );

  final PagedListState<MovieSubscriptionListItemDto> paged;
  final MovieSubscriptionFilterState filter;
  final Set<String> pendingMovieNumbers;
  final MovieSubscriptionBatchAction? runningBatchAction;

  bool get isBatchRunning => runningBatchAction != null;

  bool isPending(String movieNumber) =>
      pendingMovieNumbers.contains(movieNumber);

  bool isBatchActionRunning(MovieSubscriptionBatchAction action) =>
      runningBatchAction == action;

  MovieSubscriptionManagerState copyWith({
    PagedListState<MovieSubscriptionListItemDto>? paged,
    MovieSubscriptionFilterState? filter,
    Set<String>? pendingMovieNumbers,
    Object? runningBatchAction = _sentinel,
  }) {
    return MovieSubscriptionManagerState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
      pendingMovieNumbers: pendingMovieNumbers ?? this.pendingMovieNumbers,
      runningBatchAction: identical(runningBatchAction, _sentinel)
          ? this.runningBatchAction
          : runningBatchAction as MovieSubscriptionBatchAction?,
    );
  }
}

const Object _sentinel = Object();

/// 状态分段签角标计数，与列表独立避免计数失败影响列表可用性。
final movieSubscriptionStatusCountsProvider =
    AsyncNotifierProvider<
      MovieSubscriptionStatusCounts,
      MovieSubscriptionStatusCountsDto
    >(MovieSubscriptionStatusCounts.new, retry: kNoAsyncNotifierRetry);

class MovieSubscriptionStatusCounts
    extends AsyncNotifier<MovieSubscriptionStatusCountsDto>
    with AsyncNotifierDisposeGuardMixin<MovieSubscriptionStatusCountsDto> {
  @override
  Future<MovieSubscriptionStatusCountsDto> build() async {
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    return ref.read(movieSubscriptionsApiProvider).getStatusCounts();
  }

  /// 保留态刷新：失败静默保留旧计数。
  Future<void> refresh() async {
    try {
      final counts = await ref
          .read(movieSubscriptionsApiProvider)
          .getStatusCounts();
      if (!isDisposed) state = AsyncData(counts);
    } catch (_) {
      // 保留上一份计数，避免角标突然消失。
    }
  }
}

/// 「订阅管理」页的列表控制器。
final movieSubscriptionManagerProvider =
    AsyncNotifierProvider.family<
      MovieSubscriptionManager,
      MovieSubscriptionManagerState,
      MovieSubscriptionStatus?
    >(MovieSubscriptionManager.new, retry: kNoAsyncNotifierRetry);

class MovieSubscriptionManager
    extends AsyncNotifier<MovieSubscriptionManagerState>
    with
        PagedAsyncNotifierMixin<
          MovieSubscriptionManagerState,
          MovieSubscriptionListItemDto
        >,
        FilterablePagedAsyncNotifierMixin<
          MovieSubscriptionManagerState,
          MovieSubscriptionListItemDto,
          MovieSubscriptionFilterState
        > {
  MovieSubscriptionManager(this.status);

  final MovieSubscriptionStatus? status;

  @override
  MovieSubscriptionFilterState get initialFilter =>
      MovieSubscriptionFilterState.initial.copyWith(status: status);

  @override
  int get pageSize => 20;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorSubscriptionListLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreSubscriptionsFailed;

  @override
  PagedListState<MovieSubscriptionListItemDto> pagedOf(
    MovieSubscriptionManagerState s,
  ) => s.paged;

  @override
  MovieSubscriptionManagerState applyPaged(
    MovieSubscriptionManagerState s,
    PagedListState<MovieSubscriptionListItemDto> paged,
  ) => s.copyWith(paged: paged);

  @override
  Future<PaginatedResponseDto<MovieSubscriptionListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    final filter = activeFilter;
    return ref
        .read(movieSubscriptionsApiProvider)
        .getSubscriptions(
          page: page,
          pageSize: pageSize,
          status: filter.status,
          sort: filter.sort,
          search: filter.trimmedSearch,
        );
  }

  @override
  Future<MovieSubscriptionManagerState> build() async {
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null) _applyExternalSubscriptionChanges(changes);
    });
    final paged = await loadInitialPage();
    return MovieSubscriptionManagerState.initial.copyWith(
      paged: paged,
      filter: activeFilter,
    );
  }

  @override
  MovieSubscriptionManagerState applyFilterToState(
    MovieSubscriptionManagerState state,
    MovieSubscriptionFilterState filter,
  ) => state.copyWith(filter: filter);

  @override
  Future<String?> refresh() async {
    ref.invalidate(movieDownloadTasksProvider);
    unawaited(
      ref.read(movieSubscriptionStatusCountsProvider.notifier).refresh(),
    );
    return super.refresh();
  }

  Future<MovieSubscriptionActionResult> resetSearch(String movieNumber) async {
    _setPending(movieNumber, pending: true);
    try {
      final items =
          state.value?.paged.items ?? const <MovieSubscriptionListItemDto>[];
      final movieIds = <int>[
        for (final item in items)
          if (item.movieNumber == movieNumber && item.movieId > 0) item.movieId,
      ];
      if (movieIds.isEmpty) {
        return const MovieSubscriptionActionResult.success(0);
      }
      final response = await ref
          .read(movieSubscriptionsApiProvider)
          .resetSearches(movieIds: movieIds);
      await reload();
      unawaited(
        ref.read(movieSubscriptionStatusCountsProvider.notifier).refresh(),
      );
      return MovieSubscriptionActionResult.success(response.resetCount);
    } catch (error) {
      return MovieSubscriptionActionResult.failure(_resetErrorMessage(error));
    } finally {
      _setPending(movieNumber, pending: false);
    }
  }

  Future<MovieSubscriptionActionResult> resetAllExhausted() async {
    final current = state.value;
    if (current != null && current.isBatchRunning) {
      return const MovieSubscriptionActionResult.success(0);
    }
    _setBatchAction(MovieSubscriptionBatchAction.resetAllExhausted);
    try {
      final response = await ref
          .read(movieSubscriptionsApiProvider)
          .resetSearches();
      unawaited(
        ref.read(movieSubscriptionStatusCountsProvider.notifier).refresh(),
      );
      await reload();
      return MovieSubscriptionActionResult.success(response.resetCount);
    } catch (error) {
      return MovieSubscriptionActionResult.failure(_resetErrorMessage(error));
    } finally {
      _setBatchAction(null);
    }
  }

  String _resetErrorMessage(Object error) {
    return ref.apiErrorMessage(
      error,
      fallback: ref
          .read(appLocalizationsProvider)
          .errorResetSubscriptionSearchFailed,
    );
  }

  Future<MovieSubscriptionToggleResult> unsubscribe(String movieNumber) async {
    final current = state.value;
    if (current == null || current.isPending(movieNumber)) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    _setPending(movieNumber, pending: true);
    try {
      await ref
          .read(moviesApiProvider)
          .unsubscribeMovie(movieNumber: movieNumber);
      _removeRows(<String>{movieNumber});
      _broadcastUnsubscribed(<String>[movieNumber]);
      return const MovieSubscriptionToggleResult.unsubscribed();
    } catch (error) {
      if (isMovieSubscriptionBlockedByMedia(error)) {
        return const MovieSubscriptionToggleResult.blockedByMedia();
      }
      return MovieSubscriptionToggleResult.failed(
        message: ref.apiErrorMessage(
          error,
          fallback: ref
              .read(appLocalizationsProvider)
              .errorUnsubscribeMovieFailed,
        ),
      );
    } finally {
      _setPending(movieNumber, pending: false);
    }
  }

  Future<MovieSubscriptionBatchToggleResult> batchUnsubscribe({
    required Iterable<String> movieNumbers,
  }) async {
    const emptyResult = MovieSubscriptionBatchToggleResult(
      requestedCount: 0,
      updatedCount: 0,
      skippedMovieNotFoundNumbers: <String>[],
      skippedHasMediaNumbers: <String>[],
    );
    final current = state.value;
    if (current == null || current.isBatchRunning) return emptyResult;
    final requested = movieNumbers.toSet();
    final targets = current.paged.items
        .map((item) => item.movieNumber)
        .where(requested.contains)
        .toList(growable: false);
    if (targets.isEmpty) return emptyResult;

    _setBatchAction(MovieSubscriptionBatchAction.unsubscribe);
    try {
      final response = await ref
          .read(moviesApiProvider)
          .batchUnsubscribeMovies(movieNumbers: targets);
      final skippedNotFound = response.movieNumbersSkippedBecause(
        MovieSubscriptionSkipReason.movieNotFound,
      );
      final skippedHasMedia = response.movieNumbersSkippedBecause(
        MovieSubscriptionSkipReason.hasMedia,
      );
      final skipped = <String>{...skippedNotFound, ...skippedHasMedia};
      final accepted = targets
          .where((number) => !skipped.contains(number))
          .toList(growable: false);

      _removeRows(accepted.toSet());
      if (accepted.isNotEmpty) {
        _broadcastUnsubscribed(accepted, fromBatch: true);
      }
      return MovieSubscriptionBatchToggleResult(
        requestedCount: response.requestedCount,
        updatedCount: response.updatedCount,
        skippedMovieNotFoundNumbers: skippedNotFound,
        skippedHasMediaNumbers: skippedHasMedia,
      );
    } catch (error) {
      return MovieSubscriptionBatchToggleResult.failed(
        requestedCount: targets.length,
        message: ref.apiErrorMessage(
          error,
          fallback: ref
              .read(appLocalizationsProvider)
              .errorBatchUnsubscribeMoviesFailed,
        ),
      );
    } finally {
      _setBatchAction(null);
    }
  }

  void _broadcastUnsubscribed(
    List<String> movieNumbers, {
    bool fromBatch = false,
  }) {
    final notifier = ref.read(movieSubscriptionEventsProvider.notifier);
    if (!fromBatch && movieNumbers.length == 1) {
      notifier.reportChange(
        movieNumber: movieNumbers.single,
        isSubscribed: false,
      );
      return;
    }
    notifier.reportBatch(<MovieSubscriptionChange>[
      for (final number in movieNumbers)
        MovieSubscriptionChange(
          movieNumber: number,
          isSubscribed: false,
          fromBatch: fromBatch,
        ),
    ]);
  }

  void _applyExternalSubscriptionChanges(
    List<MovieSubscriptionChange> changes,
  ) {
    final removed = <String>{
      for (final change in changes)
        if (!change.isSubscribed) change.movieNumber,
    };
    if (removed.isNotEmpty) _removeRows(removed);
    unawaited(
      ref.read(movieSubscriptionStatusCountsProvider.notifier).refresh(),
    );
  }

  void _removeRows(Set<String> movieNumbers) {
    final current = state.value;
    if (current == null || movieNumbers.isEmpty) return;

    final nextPending = Set<String>.of(current.pendingMovieNumbers)
      ..removeAll(movieNumbers);
    final nextPaged = current.paged.removeWhere(
      (item) => movieNumbers.contains(item.movieNumber),
    );
    state = AsyncData(
      current.copyWith(
        paged: identical(nextPaged, current.paged) ? current.paged : nextPaged,
        pendingMovieNumbers: nextPending,
      ),
    );
  }

  void _setPending(String movieNumber, {required bool pending}) {
    final current = state.value;
    if (current == null) return;
    final next = Set<String>.of(current.pendingMovieNumbers);
    if (pending) {
      next.add(movieNumber);
    } else {
      next.remove(movieNumber);
    }
    state = AsyncData(current.copyWith(pendingMovieNumbers: next));
  }

  void _setBatchAction(MovieSubscriptionBatchAction? action) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(runningBatchAction: action));
  }
}

final movieSubscriptionStatusSelectionProvider =
    NotifierProvider<
      MovieSubscriptionStatusSelection,
      MovieSubscriptionStatus?
    >(MovieSubscriptionStatusSelection.new);

class MovieSubscriptionStatusSelection
    extends Notifier<MovieSubscriptionStatus?> {
  @override
  MovieSubscriptionStatus? build() {
    invalidateOnSessionChange(ref);
    return MovieSubscriptionFilterState.initial.status;
  }

  void select(MovieSubscriptionStatus? status) => state = status;
}
