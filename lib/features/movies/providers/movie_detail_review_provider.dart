import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 影片评论区状态。排序切换同步更新选中态、保留旧评论并通过共享防抖器刷新第一页。
@immutable
class MovieDetailReviewState {
  const MovieDetailReviewState({
    this.sort = MovieReviewSort.hotly,
    this.items = const <MovieReviewDto>[],
    this.isLoadingMore = false,
    this.hasNextPage = true,
    this.loadedPage = 0,
    this.loadMoreErrorMessage,
    this.filterUpdate = const FilterUpdateState.idle(),
  });

  final MovieReviewSort sort;
  final List<MovieReviewDto> items;
  final bool isLoadingMore;
  final bool hasNextPage;
  final int loadedPage;
  final String? loadMoreErrorMessage;
  final FilterUpdateState filterUpdate;

  /// 当前是否允许自动请求下一页；失败后只保留页脚重试。
  bool get canAutoLoadMore =>
      filterUpdate.isIdle &&
      hasNextPage &&
      !isLoadingMore &&
      loadMoreErrorMessage == null &&
      items.isNotEmpty;

  MovieDetailReviewState copyWith({
    MovieReviewSort? sort,
    List<MovieReviewDto>? items,
    bool? isLoadingMore,
    bool? hasNextPage,
    int? loadedPage,
    Object? loadMoreErrorMessage = _sentinel,
    FilterUpdateState? filterUpdate,
  }) {
    return MovieDetailReviewState(
      sort: sort ?? this.sort,
      items: items ?? this.items,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasNextPage: hasNextPage ?? this.hasNextPage,
      loadedPage: loadedPage ?? this.loadedPage,
      loadMoreErrorMessage: identical(loadMoreErrorMessage, _sentinel)
          ? this.loadMoreErrorMessage
          : loadMoreErrorMessage as String?,
      filterUpdate: filterUpdate ?? this.filterUpdate,
    );
  }
}

const Object _sentinel = Object();

final movieDetailReviewProvider = AsyncNotifierProvider.autoDispose
    .family<MovieDetailReview, MovieDetailReviewState, String>(
      MovieDetailReview.new,
      retry: kNoAsyncNotifierRetry,
    );

class MovieDetailReview extends AsyncNotifier<MovieDetailReviewState> {
  MovieDetailReview(this.movieNumber);

  final String movieNumber;

  static const int _pageSize = 20;

  MovieReviewSort _activeSort = MovieReviewSort.hotly;
  late final DebouncedLatestRequest _filterRequests = DebouncedLatestRequest();

  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  Future<MovieDetailReviewState> build() async {
    // invalidateSelf 重建复用同一 notifier 实例，必须用 cancel 而非 dispose，
    // 否则协调器被永久标记为已销毁导致后续切换排序失效。
    ref.onDispose(_filterRequests.cancel);
    final sort = _activeSort;
    final reviews = await _fetchPage(1, sort);
    return MovieDetailReviewState(
      sort: sort,
      items: reviews,
      loadedPage: 1,
      hasNextPage: reviews.length >= _pageSize,
    );
  }

  Future<List<MovieReviewDto>> _fetchPage(int page, MovieReviewSort sort) => ref
      .read(moviesApiProvider)
      .getMovieReviews(
        movieNumber: movieNumber,
        page: page,
        pageSize: _pageSize,
        sort: sort,
      );

  Future<void> reload() async {
    _filterRequests.cancel();
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }

  Future<void> setSort(MovieReviewSort nextSort) async {
    if (!ref.mounted || _activeSort == nextSort) return;
    _activeSort = nextSort;
    final current = state.value;
    if (current == null) {
      return reload();
    }
    state = AsyncData(
      current.copyWith(
        sort: nextSort,
        isLoadingMore: false,
        loadMoreErrorMessage: null,
        filterUpdate: const FilterUpdateState.waiting(),
      ),
    );
    return _filterRequests.schedule(_loadSortedFirstPage);
  }

  Future<void> retrySort() async {
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData(
      current.copyWith(
        isLoadingMore: false,
        loadMoreErrorMessage: null,
        filterUpdate: const FilterUpdateState.loading(),
      ),
    );
    return _filterRequests.runNow(_loadSortedFirstPage);
  }

  Future<void> _loadSortedFirstPage(int requestId) async {
    final sort = _activeSort;
    final current = state.value;
    if (!ref.mounted ||
        !_filterRequests.isCurrent(requestId) ||
        current == null) {
      return;
    }
    state = AsyncData(
      current.copyWith(filterUpdate: const FilterUpdateState.loading()),
    );
    try {
      final reviews = await _fetchPage(1, sort);
      final latest = state.value;
      if (!ref.mounted ||
          !_filterRequests.isCurrent(requestId) ||
          _activeSort != sort ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          items: reviews,
          loadedPage: 1,
          hasNextPage: reviews.length >= _pageSize,
          loadMoreErrorMessage: null,
          filterUpdate: const FilterUpdateState.idle(),
        ),
      );
    } catch (error) {
      final latest = state.value;
      if (!ref.mounted ||
          !_filterRequests.isCurrent(requestId) ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          filterUpdate: FilterUpdateState.failed(
            ref.apiErrorMessage(
              error,
              fallback: _l10n.errorReviewFilterUpdateFailed,
            ),
          ),
        ),
      );
    }
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (!ref.mounted || current == null || !current.canAutoLoadMore) {
      return;
    }

    state = AsyncData(
      current.copyWith(isLoadingMore: true, loadMoreErrorMessage: null),
    );

    final sort = current.sort;
    final nextPage = current.loadedPage + 1;
    try {
      final reviews = await _fetchPage(nextPage, sort);
      final latest = state.value;
      if (!ref.mounted || _activeSort != sort || latest == null) {
        return;
      }
      if (reviews.isEmpty) {
        state = AsyncData(latest.copyWith(hasNextPage: false));
      } else {
        state = AsyncData(
          latest.copyWith(
            items: <MovieReviewDto>[...latest.items, ...reviews],
            loadedPage: nextPage,
            hasNextPage: reviews.length >= _pageSize,
            loadMoreErrorMessage: null,
          ),
        );
      }
    } catch (error) {
      final latest = state.value;
      if (!ref.mounted || _activeSort != sort || latest == null) return;
      state = AsyncData(
        latest.copyWith(
          loadMoreErrorMessage: ref.apiErrorMessage(
            error,
            fallback: _l10n.errorReviewLoadMoreFailed,
          ),
        ),
      );
    } finally {
      final latest = state.value;
      if (ref.mounted && _activeSort == sort && latest != null) {
        state = AsyncData(latest.copyWith(isLoadingMore: false));
      }
    }
  }
}
