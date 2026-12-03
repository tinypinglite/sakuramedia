import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 影片评论区状态。排序切换与翻页复用通用 [PagedListState]。
@immutable
class MovieDetailReviewState {
  const MovieDetailReviewState({
    this.sort = MovieReviewSort.hotly,
    this.paged = const PagedListState<MovieReviewDto>(),
  });

  final MovieReviewSort sort;
  final PagedListState<MovieReviewDto> paged;

  MovieDetailReviewState copyWith({
    MovieReviewSort? sort,
    PagedListState<MovieReviewDto>? paged,
  }) => MovieDetailReviewState(
    sort: sort ?? this.sort,
    paged: paged ?? this.paged,
  );
}

final movieDetailReviewProvider = AsyncNotifierProvider.autoDispose
    .family<MovieDetailReview, MovieDetailReviewState, String>(
      MovieDetailReview.new,
      retry: kNoAsyncNotifierRetry,
    );

class MovieDetailReview extends AsyncNotifier<MovieDetailReviewState>
    with
        PagedAsyncNotifierMixin<MovieDetailReviewState, MovieReviewDto>,
        FilterablePagedAsyncNotifierMixin<
          MovieDetailReviewState,
          MovieReviewDto,
          MovieReviewSort
        > {
  MovieDetailReview(this.movieNumber);

  final String movieNumber;

  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  int get pageSize => 20;

  @override
  MovieReviewSort get initialFilter => MovieReviewSort.hotly;

  @override
  String get initialLoadErrorText => _l10n.errorReviewLoadFailed;

  @override
  String get loadMoreErrorText => _l10n.errorReviewLoadMoreFailed;

  @override
  String get filterUpdateErrorText => _l10n.errorReviewFilterUpdateFailed;

  @override
  PagedListState<MovieReviewDto> pagedOf(MovieDetailReviewState state) =>
      state.paged;

  @override
  MovieDetailReviewState applyPaged(
    MovieDetailReviewState state,
    PagedListState<MovieReviewDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  MovieDetailReviewState applyFilterToState(
    MovieDetailReviewState state,
    MovieReviewSort filter,
  ) => state.copyWith(sort: filter);

  @override
  Object? itemKeyOf(MovieReviewDto item) => item.id;

  @override
  Future<MovieDetailReviewState> build() async {
    final paged = await loadInitialPage();
    return MovieDetailReviewState(sort: activeFilter, paged: paged);
  }

  @override
  Future<PaginatedResponseDto<MovieReviewDto>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final reviews = await ref
        .read(moviesApiProvider)
        .getMovieReviews(
          movieNumber: movieNumber,
          page: page,
          pageSize: pageSize,
          sort: activeFilter,
        );
    final loadedBefore = page == initialPage
        ? 0
        : (state.value?.paged.items.length ?? 0);
    // 评论接口不返回 total，仅在满页时将合成 total 置为大于已加载条数以延续翻页。
    final syntheticTotal = reviews.length >= pageSize
        ? loadedBefore + reviews.length + 1
        : 0;
    return PaginatedResponseDto<MovieReviewDto>(
      items: reviews,
      page: page,
      pageSize: pageSize,
      total: syntheticTotal,
    );
  }

  Future<void> setSort(MovieReviewSort nextSort) => applyFilterState(nextSort);

  Future<void> retrySort() => retryFilter();
}
