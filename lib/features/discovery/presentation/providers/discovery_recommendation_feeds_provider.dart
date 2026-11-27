import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/discovery/data/daily_recommendation_movie_dto.dart';
import 'package:sakuramedia/features/discovery/data/hot_actress_release_movie_dto.dart';
import 'package:sakuramedia/features/discovery/data/moment_recommendation_dto.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/discovery/presentation/providers/hot_actress_release_subscription_changes.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';

/// 「发现 → 全部推荐影片」分页列表(桌面/移动共用页面,family 参数为每页条数:
/// 桌面 24 / 移动 18)。
///
/// autoDispose:离开页面即释放,与迁移前「裸 `PagedLoadController` 随页面
/// State 生灭」的语义等价;本页无跨导航保活需求。
final dailyRecommendationFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      DailyRecommendationFeed,
      PagedListState<DailyRecommendationMovieDto>,
      int
    >(DailyRecommendationFeed.new, retry: kNoAsyncNotifierRetry);

class DailyRecommendationFeed
    extends AsyncNotifier<PagedListState<DailyRecommendationMovieDto>>
    with
        PagedAsyncNotifierMixin<
          PagedListState<DailyRecommendationMovieDto>,
          DailyRecommendationMovieDto
        > {
  DailyRecommendationFeed(this.itemsPerPage);

  final int itemsPerPage;

  @override
  int get pageSize => itemsPerPage;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRecommendedMovieLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRecommendedMoviesFailed;

  @override
  PagedListState<DailyRecommendationMovieDto> pagedOf(
    PagedListState<DailyRecommendationMovieDto> s,
  ) => s;

  @override
  PagedListState<DailyRecommendationMovieDto> applyPaged(
    PagedListState<DailyRecommendationMovieDto> s,
    PagedListState<DailyRecommendationMovieDto> paged,
  ) => paged;

  @override
  Future<PaginatedResponseDto<DailyRecommendationMovieDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(discoveryApiProvider)
      .getDailyRecommendations(page: page, pageSize: pageSize);

  @override
  Future<PagedListState<DailyRecommendationMovieDto>> build() async {
    attachDisposeGuard();
    return loadInitialPage();
  }
}

final hotActressReleaseFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      HotActressReleaseFeed,
      PagedListState<HotActressReleaseMovieDto>,
      int
    >(HotActressReleaseFeed.new, retry: kNoAsyncNotifierRetry);

class HotActressReleaseFeed
    extends AsyncNotifier<PagedListState<HotActressReleaseMovieDto>>
    with
        PagedAsyncNotifierMixin<
          PagedListState<HotActressReleaseMovieDto>,
          HotActressReleaseMovieDto
        > {
  HotActressReleaseFeed(this.itemsPerPage);

  final int itemsPerPage;

  @override
  int get pageSize => itemsPerPage;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorHotNewMovieLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreHotNewMoviesFailed;

  @override
  PagedListState<HotActressReleaseMovieDto> pagedOf(
    PagedListState<HotActressReleaseMovieDto> state,
  ) => state;

  @override
  PagedListState<HotActressReleaseMovieDto> applyPaged(
    PagedListState<HotActressReleaseMovieDto> state,
    PagedListState<HotActressReleaseMovieDto> paged,
  ) => paged;

  @override
  Future<PaginatedResponseDto<HotActressReleaseMovieDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(discoveryApiProvider)
      .getHotActressReleases(page: page, pageSize: pageSize);

  @override
  Future<PagedListState<HotActressReleaseMovieDto>> build() async {
    attachDisposeGuard();
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final current = state.value;
      final changes = next.value;
      if (current == null || changes == null) return;
      final items = current.items.withSubscriptionChanges(changes);
      if (!identical(items, current.items)) {
        state = AsyncData(current.copyWith(items: items));
      }
    });
    return loadInitialPage();
  }
}

/// 「发现 → 全部推荐时刻」分页列表,同上(family 参数为每页条数)。
///
/// `MomentRecommendationPageDto` 不是 `PaginatedResponseDto` 子类(多携带
/// `generatedAt`),这里做一次类型适配;适配只此一处,页面不再各自复制。
final momentRecommendationFeedProvider = AsyncNotifierProvider.autoDispose
    .family<
      MomentRecommendationFeed,
      PagedListState<MomentRecommendationDto>,
      int
    >(MomentRecommendationFeed.new, retry: kNoAsyncNotifierRetry);

class MomentRecommendationFeed
    extends AsyncNotifier<PagedListState<MomentRecommendationDto>>
    with
        PagedAsyncNotifierMixin<
          PagedListState<MomentRecommendationDto>,
          MomentRecommendationDto
        > {
  MomentRecommendationFeed(this.itemsPerPage);

  final int itemsPerPage;

  @override
  int get pageSize => itemsPerPage;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRecommendedMomentLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRecommendedMomentsFailed;

  @override
  PagedListState<MomentRecommendationDto> pagedOf(
    PagedListState<MomentRecommendationDto> s,
  ) => s;

  @override
  PagedListState<MomentRecommendationDto> applyPaged(
    PagedListState<MomentRecommendationDto> s,
    PagedListState<MomentRecommendationDto> paged,
  ) => paged;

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

  @override
  Future<PagedListState<MomentRecommendationDto>> build() async {
    attachDisposeGuard();
    return loadInitialPage();
  }
}
