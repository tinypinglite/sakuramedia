import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';

/// 将跨页订阅变更映射回热门女优推荐的嵌套影片 DTO。
extension HotActressReleaseSubscriptionChanges
    on List<HotActressReleaseMovieDto> {
  List<HotActressReleaseMovieDto> withSubscriptionChanges(
    Iterable<MovieSubscriptionChange> changes,
  ) {
    final subscriptions = <String, bool>{
      for (final change in changes) change.movieNumber: change.isSubscribed,
    };
    if (subscriptions.isEmpty) return this;

    var didPatch = false;
    final items = map((item) {
      final isSubscribed = subscriptions[item.movie.movieNumber];
      if (isSubscribed == null || item.movie.isSubscribed == isSubscribed) {
        return item;
      }
      didPatch = true;
      return item.copyWith(
        movie: item.movie.copyWith(isSubscribed: isSubscribed),
      );
    }).toList(growable: false);
    return didPatch
        ? List<HotActressReleaseMovieDto>.unmodifiable(items)
        : this;
  }
}

abstract class _DiscoveryPagedFeed<T> extends AsyncNotifier<PagedListState<T>>
    with PagedAsyncNotifierMixin<PagedListState<T>, T> {
  _DiscoveryPagedFeed(this.itemsPerPage);

  final int itemsPerPage;

  @override
  int get pageSize => itemsPerPage;

  @override
  PagedListState<T> pagedOf(PagedListState<T> s) => s;

  @override
  PagedListState<T> applyPaged(PagedListState<T> s, PagedListState<T> paged) =>
      paged;

  @override
  Future<PagedListState<T>> build() async {
    attachDisposeGuard();
    return loadInitialPage();
  }
}

/// 「发现 → 全部推荐影片」分页列表（family 参数为每页条数：桌面 24 / 移动 18）。
final dailyRecommendationFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      DailyRecommendationFeed,
      PagedListState<DailyRecommendationMovieDto>,
      int
    >(DailyRecommendationFeed.new, retry: kNoAsyncNotifierRetry);

class DailyRecommendationFeed
    extends _DiscoveryPagedFeed<DailyRecommendationMovieDto> {
  DailyRecommendationFeed(super.itemsPerPage);

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRecommendedMovieLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRecommendedMoviesFailed;

  @override
  Future<PaginatedResponseDto<DailyRecommendationMovieDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(discoveryApiProvider)
      .getDailyRecommendations(page: page, pageSize: pageSize);
}

final hotActressReleaseFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      HotActressReleaseFeed,
      PagedListState<HotActressReleaseMovieDto>,
      int
    >(HotActressReleaseFeed.new, retry: kNoAsyncNotifierRetry);

class HotActressReleaseFeed
    extends _DiscoveryPagedFeed<HotActressReleaseMovieDto> {
  HotActressReleaseFeed(super.itemsPerPage);

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorHotNewMovieLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreHotNewMoviesFailed;

  @override
  Future<PaginatedResponseDto<HotActressReleaseMovieDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(discoveryApiProvider)
      .getHotActressReleases(page: page, pageSize: pageSize);

  @override
  Future<PagedListState<HotActressReleaseMovieDto>> build() {
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final current = state.value;
      final changes = next.value;
      if (current == null || changes == null) return;
      final items = current.items.withSubscriptionChanges(changes);
      if (!identical(items, current.items)) {
        state = AsyncData(current.copyWith(items: items));
      }
    });
    return super.build();
  }
}

/// 「发现 → 全部推荐时刻」分页列表（family 参数为每页条数）。
final momentRecommendationFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      MomentRecommendationFeed,
      PagedListState<MomentRecommendationDto>,
      int
    >(MomentRecommendationFeed.new, retry: kNoAsyncNotifierRetry);

class MomentRecommendationFeed
    extends _DiscoveryPagedFeed<MomentRecommendationDto> {
  MomentRecommendationFeed(super.itemsPerPage);

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRecommendedMomentLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRecommendedMomentsFailed;

  @override
  Future<PaginatedResponseDto<MomentRecommendationDto>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final response = await ref
        .read(discoveryApiProvider)
        .getMomentRecommendations(page: page, pageSize: pageSize);
    return PaginatedResponseDto<MomentRecommendationDto>(
      items: response.items,
      page: response.page,
      pageSize: response.pageSize,
      total: response.total,
    );
  }
}
