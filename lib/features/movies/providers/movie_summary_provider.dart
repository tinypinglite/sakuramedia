import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/media/providers/media_tags_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_mutation_mixin.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/providers/optimistic_patch_mixin.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 互动数滑块上限跟随库内数据变化，面板每次打开时按需拉取，不做全局常驻缓存。
final movieInteractionFilterOptionsProvider =
    FutureProvider.autoDispose<MovieInteractionFilterOptionsDto>((ref) {
      return ref.read(moviesApiProvider).getInteractionFilterOptions();
    });

/// 影片摘要分页列表的来源与实例边界。
enum MovieSummarySource {
  latest,
  movies,
  tags,
  subscribedActorsLatest,
  recentlySubscribed,
  blacklisted,
  actor,
  playlist,
  series,
  rated,
}

@immutable
class MovieSummaryScope {
  const MovieSummaryScope._({
    required this.source,
    required this.pageSize,
    this.initialLoadErrorTextOverride,
    this.resourceId,
    this.instanceKey,
    this.initialTagIds = const <int>[],
    this.initialTagMatch = TagMatchMode.or,
    this.initialMovieFilter,
    this.initialPlaylistFilter,
  });

  const MovieSummaryScope.latest({int pageSize = 24})
    : this._(source: MovieSummarySource.latest, pageSize: pageSize);

  const MovieSummaryScope.movies({String? instanceKey, int pageSize = 24})
    : this._(
        source: MovieSummarySource.movies,
        instanceKey: instanceKey,
        pageSize: pageSize,
      );

  const MovieSummaryScope.subscribedActorsLatest({
    int pageSize = 24,
    String? initialLoadErrorTextOverride,
  }) : this._(
         source: MovieSummarySource.subscribedActorsLatest,
         pageSize: pageSize,
         initialLoadErrorTextOverride: initialLoadErrorTextOverride,
       );

  const MovieSummaryScope.recentlySubscribed({int pageSize = 24})
    : this._(source: MovieSummarySource.recentlySubscribed, pageSize: pageSize);

  const MovieSummaryScope.blacklisted({int pageSize = 24})
    : this._(source: MovieSummarySource.blacklisted, pageSize: pageSize);

  const MovieSummaryScope.tags({
    required String instanceKey,
    int pageSize = 24,
    List<int> initialTagIds = const <int>[],
    TagMatchMode initialTagMatch = TagMatchMode.or,
  }) : this._(
         source: MovieSummarySource.tags,
         instanceKey: instanceKey,
         pageSize: pageSize,
         initialTagIds: initialTagIds,
         initialTagMatch: initialTagMatch,
       );

  const MovieSummaryScope.actor({required int actorId, int pageSize = 24})
    : this._(
        source: MovieSummarySource.actor,
        resourceId: actorId,
        pageSize: pageSize,
      );

  const MovieSummaryScope.playlist({
    required int playlistId,
    int pageSize = 24,
    MovieFilterState? initialMovieFilter,
    PlaylistFilterState? initialPlaylistFilter,
    List<int> initialTagIds = const <int>[],
    TagMatchMode initialTagMatch = TagMatchMode.or,
  }) : this._(
         source: MovieSummarySource.playlist,
         resourceId: playlistId,
         pageSize: pageSize,
         initialMovieFilter: initialMovieFilter,
         initialPlaylistFilter: initialPlaylistFilter,
         initialTagIds: initialTagIds,
         initialTagMatch: initialTagMatch,
       );

  const MovieSummaryScope.series({required int seriesId, int pageSize = 24})
    : this._(
        source: MovieSummarySource.series,
        resourceId: seriesId,
        pageSize: pageSize,
      );

  const MovieSummaryScope.rated({int pageSize = 24})
    : this._(
        source: MovieSummarySource.rated,
        pageSize: pageSize,
        initialMovieFilter: const MovieFilterState(
          collectionType: MovieCollectionTypeFilter.all,
          sortField: MovieSortField.myScore,
        ),
      );

  static const MovieSummaryScope ratedList = MovieSummaryScope.rated();

  final MovieSummarySource source;
  final int? resourceId;
  final String? instanceKey;
  final int pageSize;
  final String? initialLoadErrorTextOverride;
  final List<int> initialTagIds;
  final TagMatchMode initialTagMatch;
  final MovieFilterState? initialMovieFilter;
  final PlaylistFilterState? initialPlaylistFilter;

  @override
  bool operator ==(Object other) {
    return other is MovieSummaryScope &&
        other.source == source &&
        other.resourceId == resourceId &&
        other.instanceKey == instanceKey &&
        other.pageSize == pageSize &&
        other.initialLoadErrorTextOverride == initialLoadErrorTextOverride &&
        listEquals(other.initialTagIds, initialTagIds) &&
        other.initialTagMatch == initialTagMatch &&
        (other.initialMovieFilter == null) == (initialMovieFilter == null) &&
        (other.initialMovieFilter == null ||
            other.initialMovieFilter!.matches(initialMovieFilter!)) &&
        (other.initialPlaylistFilter == null) ==
            (initialPlaylistFilter == null) &&
        (other.initialPlaylistFilter == null ||
            other.initialPlaylistFilter!.matches(initialPlaylistFilter!));
  }

  @override
  int get hashCode => Object.hash(
    source,
    resourceId,
    instanceKey,
    pageSize,
    initialLoadErrorTextOverride,
    Object.hashAll(initialTagIds),
    initialTagMatch,
    initialMovieFilter?.sortExpression,
    initialMovieFilter?.watchStatus,
    initialPlaylistFilter?.hashCode,
  );
}

extension MovieSummaryScopeX on MovieSummaryScope {
  String errorText(AppLocalizations l10n) {
    final override = initialLoadErrorTextOverride;
    if (override != null) {
      return override;
    }
    return switch (source) {
      MovieSummarySource.latest => l10n.errorLatestMovieListLoadFailed,
      MovieSummarySource.movies ||
      MovieSummarySource.actor ||
      MovieSummarySource.playlist => l10n.errorMovieListLoadFailed,
      MovieSummarySource.tags => l10n.errorTagMovieListLoadFailed,
      MovieSummarySource.subscribedActorsLatest =>
        l10n.errorFollowedMovieListLoadFailed,
      MovieSummarySource.recentlySubscribed =>
        l10n.errorRecentlySubscribedMovieListLoadFailed,
      MovieSummarySource.blacklisted =>
        l10n.errorBlacklistedMovieListLoadFailed,
      MovieSummarySource.series => l10n.errorSeriesMovieListLoadFailed,
      MovieSummarySource.rated => l10n.errorMyRatingMovieListLoadFailed,
    };
  }
}

/// 影片摘要列表的筛选值。两类筛选共用同一个值对象，以便同一 family 既可服务
/// `/movies`，也可服务播放列表端点，而不把筛选状态留在页面 State 里。
@immutable
class MovieSummaryFilter {
  const MovieSummaryFilter({
    this.movie = MovieFilterState.initial,
    this.playlist = PlaylistFilterState.initial,
    this.tagIds = const <int>[],
    this.tagMatch = TagMatchMode.or,
  });

  static const MovieSummaryFilter initial = MovieSummaryFilter();

  final MovieFilterState movie;
  final PlaylistFilterState playlist;
  final List<int> tagIds;
  final TagMatchMode tagMatch;

  MovieSummaryFilter copyWith({
    MovieFilterState? movie,
    PlaylistFilterState? playlist,
    List<int>? tagIds,
    TagMatchMode? tagMatch,
  }) {
    return MovieSummaryFilter(
      movie: movie ?? this.movie,
      playlist: playlist ?? this.playlist,
      tagIds: tagIds ?? this.tagIds,
      tagMatch: tagMatch ?? this.tagMatch,
    );
  }

  MovieSummaryFilter withoutStatsFeatures() => copyWith(
    movie: movie.withoutStatsFeatures(),
    playlist: playlist.withoutStatsFeatures(),
  );

  @override
  bool operator ==(Object other) {
    return other is MovieSummaryFilter &&
        movie.matches(other.movie) &&
        playlist.matches(other.playlist) &&
        listEquals(tagIds, other.tagIds) &&
        tagMatch == other.tagMatch;
  }

  @override
  int get hashCode => Object.hash(
    movie.status,
    movie.watchStatus,
    movie.collectionType,
    movie.numberSource,
    movie.sortField,
    movie.sortDirection,
    movie.dimensionSortId,
    Object.hashAllUnordered(movie.years),
    movie.resolution,
    Object.hashAll(movie.mediaTagIds),
    movie.mediaTagMatch,
    playlist.hashCode,
    Object.hashAll(tagIds),
    tagMatch,
  );
}

@immutable
class MovieSummaryState
    implements SubscriptionMovieListState<MovieSummaryState, MovieListItemDto> {
  const MovieSummaryState({
    required this.paged,
    required this.filter,
    this.subscriptionUpdatingMovieNumbers = const <String>{},
  });

  @override
  final PagedListState<MovieListItemDto> paged;
  final MovieSummaryFilter filter;
  @override
  final Set<String> subscriptionUpdatingMovieNumbers;

  bool isSubscriptionUpdating(String movieNumber) =>
      subscriptionUpdatingMovieNumbers.contains(movieNumber);

  MovieSummaryState copyWith({
    PagedListState<MovieListItemDto>? paged,
    MovieSummaryFilter? filter,
    Set<String>? subscriptionUpdatingMovieNumbers,
  }) {
    return MovieSummaryState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
      subscriptionUpdatingMovieNumbers:
          subscriptionUpdatingMovieNumbers ??
          this.subscriptionUpdatingMovieNumbers,
    );
  }

  @override
  MovieSummaryState applySubscriptionMutation({
    PagedListState<MovieListItemDto>? paged,
    Set<String>? subscriptionUpdatingMovieNumbers,
  }) => copyWith(
    paged: paged,
    subscriptionUpdatingMovieNumbers: subscriptionUpdatingMovieNumbers,
  );
}

/// 影片摘要分页状态，以 [MovieSummaryScope] family 隔离实例并监听订阅/合集广播。
final movieSummaryProvider = AsyncNotifierProvider.autoDispose
    .family<MovieSummary, MovieSummaryState, MovieSummaryScope>(
      MovieSummary.new,
    );

class MovieSummary extends AsyncNotifier<MovieSummaryState>
    with
        PagedAsyncNotifierMixin<MovieSummaryState, MovieListItemDto>,
        FilterablePagedAsyncNotifierMixin<
          MovieSummaryState,
          MovieListItemDto,
          MovieSummaryFilter
        >,
        OptimisticPatchMixin<MovieSummaryState>,
        MovieSubscriptionMutationMixin<MovieSummaryState, MovieListItemDto> {
  MovieSummary(this.scope);

  final MovieSummaryScope scope;

  Future<void>? _broadcastRefreshInFlight;
  @override
  int get pageSize => scope.pageSize;

  @override
  String get initialLoadErrorText =>
      scope.errorText(ref.read(appLocalizationsProvider));

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  bool get _isFilterableSource =>
      scope.source == MovieSummarySource.movies ||
      scope.source == MovieSummarySource.tags ||
      scope.source == MovieSummarySource.actor ||
      scope.source == MovieSummarySource.rated;

  MovieSummaryFilter _sanitize(MovieSummaryFilter filter) =>
      ref.read(statsFeaturesEnabledProvider)
      ? filter
      : filter.withoutStatsFeatures();

  @override
  MovieSummaryFilter get initialFilter => _sanitize(
    MovieSummaryFilter(
      movie: scope.initialMovieFilter ?? MovieFilterState.initial,
      playlist: scope.initialPlaylistFilter ?? PlaylistFilterState.initial,
      tagIds: scope.initialTagIds,
      tagMatch: scope.initialTagMatch,
    ),
  );

  @override
  PagedListState<MovieListItemDto> pagedOf(MovieSummaryState state) =>
      state.paged;

  @override
  MovieSummaryState applyPaged(
    MovieSummaryState state,
    PagedListState<MovieListItemDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  MovieSummaryState applyFilterToState(
    MovieSummaryState state,
    MovieSummaryFilter filter,
  ) => state.copyWith(filter: filter);

  @override
  Future<PaginatedResponseDto<MovieListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    final filter = _sanitize(activeFilter);
    final moviesApi = ref.read(moviesApiProvider);
    final movie = filter.movie;
    return switch (scope.source) {
      MovieSummarySource.latest => moviesApi.getLatestMovies(
        page: page,
        pageSize: pageSize,
      ),
      MovieSummarySource.movies ||
      MovieSummarySource.tags ||
      MovieSummarySource.actor => moviesApi.getMovies(
        actorId: scope.source == MovieSummarySource.actor
            ? scope.resourceId!
            : null,
        tagIds: filter.tagIds,
        tagMatch: filter.tagMatch,
        mediaTagIds: scope.source == MovieSummarySource.tags
            ? const <int>[]
            : movie.mediaTagIds,
        mediaTagMatch: scope.source == MovieSummarySource.tags
            ? TagMatchMode.or
            : movie.mediaTagMatch,
        page: page,
        pageSize: pageSize,
        status: movie.status,
        watchStatus: movie.watchStatus,
        collectionType: movie.collectionType,
        numberSource: movie.numberSource,
        sort: movie.sortExpression,
        years: movie.years.toList(),
        interaction: movie.interaction,
        actorAgeMin: scope.source == MovieSummarySource.actor
            ? null
            : movie.actorAgeMin,
        actorAgeMax: scope.source == MovieSummarySource.actor
            ? null
            : movie.actorAgeMax,
        resolution: movie.resolution?.apiValue,
      ),
      MovieSummarySource.subscribedActorsLatest =>
        moviesApi.getSubscribedActorsLatestMovies(
          page: page,
          pageSize: pageSize,
        ),
      MovieSummarySource.recentlySubscribed => moviesApi.getMovies(
        status: MovieStatusFilter.subscribed,
        sort: 'subscribed_at:desc',
        page: page,
        pageSize: pageSize,
      ),
      MovieSummarySource.blacklisted => moviesApi.getMovies(
        blacklisted: true,
        page: page,
        pageSize: pageSize,
      ),
      MovieSummarySource.playlist =>
        ref
            .read(playlistsApiProvider)
            .getPlaylistMovies(
              playlistId: scope.resourceId!,
              page: page,
              pageSize: pageSize,
              sort: filter.playlist.sortExpression,
              statuses: [
                for (final value in filter.playlist.statuses) value.apiValue,
              ],
              statusMatch: filter.playlist.statusMatch.apiValue,
              watchStatuses: [
                for (final value in filter.playlist.watchStatuses)
                  value.apiValue,
              ],
              watchMatch: filter.playlist.watchMatch.apiValue,
              years: filter.playlist.years.toList(),
              resolutions: [
                for (final value in filter.playlist.resolutions) value.apiValue,
              ],
              tagIds: filter.tagIds,
              tagMatch: filter.tagMatch.apiValue,
              mediaTagIds: filter.playlist.mediaTagIds,
              mediaTagMatch: filter.playlist.mediaTagMatch.apiValue,
            ),
      MovieSummarySource.series => moviesApi.getMoviesBySeries(
        seriesId: scope.resourceId!,
        page: page,
        pageSize: pageSize,
      ),
      MovieSummarySource.rated => moviesApi.getMovies(
        rated: true,
        status: movie.status,
        watchStatus: movie.watchStatus,
        collectionType: movie.collectionType,
        numberSource: movie.numberSource,
        sort: movie.sortExpression,
        page: page,
        pageSize: pageSize,
      ),
    };
  }

  @override
  Future<MovieSummaryState> build() async {
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null) return;
      applySubscriptionChanges(changes);
      // 「最近订阅」无法凭空插入新订阅的影片，收到订阅广播时暖刷新一次；退订走就地移除。
      if (scope.source == MovieSummarySource.recentlySubscribed &&
          changes.any((change) => change.isSubscribed)) {
        _scheduleBroadcastRefresh();
      }
    });
    if (scope.source == MovieSummarySource.subscribedActorsLatest) {
      // 影片行没有演员字段，女优订阅变化无法就地摘除/插入；暖刷新收敛。
      ref.listen(actorSubscriptionEventsProvider, (_, next) {
        if (next.value != null) _scheduleBroadcastRefresh();
      });
    }
    ref.listen(movieCollectionTypeEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) _applyCollectionTypeChange(change);
    });
    ref.listen(movieMediaEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) _applyMediaChange(change);
    });
    ref.listen(movieBlacklistEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null) _applyBlacklistChanges(changes);
    });
    ref.listen(mediaTagAssignmentEventsProvider, (_, next) {
      if (next.value != null && activeFilter.movie.mediaTagIds.isNotEmpty) {
        _scheduleBroadcastRefresh();
      }
    });
    ref.listen(statsFeaturesEnabledProvider, (_, enabled) {
      if (enabled) return;
      final sanitized = activeFilter.withoutStatsFeatures();
      if (sanitized != activeFilter) {
        applyFilterState(sanitized);
      }
    });
    if (scope.source == MovieSummarySource.tags &&
        activeFilter.tagIds.isEmpty) {
      invalidateInFlightLoadMore();
      return MovieSummaryState(
        paged: const PagedListState<MovieListItemDto>(),
        filter: activeFilter,
      );
    }
    final paged = await loadInitialPage();
    return MovieSummaryState(paged: paged, filter: activeFilter);
  }

  /// 广播触发的暖刷新，并发去重。
  void _scheduleBroadcastRefresh() {
    _broadcastRefreshInFlight ??= _warmRefreshFromBroadcast().whenComplete(
      () => _broadcastRefreshInFlight = null,
    );
  }

  /// 广播暖刷新：仍在第一页时走 [refresh]；已翻到后续页时只合并第一页的新增项，
  /// 避免把已加载的后续页全部丢掉导致滚动跳变。
  Future<void> _warmRefreshFromBroadcast() async {
    final current = state.value;
    if (!ref.mounted || current == null) return;
    if (pagedOf(current).currentPage <= initialPage) {
      await refresh();
      return;
    }
    try {
      final response = await fetchPage(initialPage, pageSize);
      final latest = state.value;
      if (!ref.mounted || latest == null) return;
      final paged = pagedOf(latest);
      final seen = <String>{for (final item in paged.items) item.movieNumber};
      final fresh = <MovieListItemDto>[
        for (final item in response.items)
          if (seen.add(item.movieNumber)) item,
      ];
      if (fresh.isEmpty && paged.total == response.total) return;
      final items = <MovieListItemDto>[...fresh, ...paged.items];
      state = AsyncData(
        applyPaged(
          latest,
          paged.copyWith(
            items: items,
            total: response.total,
            hasMore: items.length < response.total,
            syncedAt: response.syncedAt,
          ),
        ),
      );
    } catch (_) {
      // 暖刷新失败静默：保留现有列表，等下一次广播或用户刷新收敛。
    }
  }

  Future<void> applyMovieFilter(MovieFilterState filter) =>
      applyFilterState(_sanitize(activeFilter.copyWith(movie: filter)));

  Future<void> applyPlaylistFilter(PlaylistFilterState filter) =>
      applyFilterState(_sanitize(activeFilter.copyWith(playlist: filter)));

  Future<void> applyPlaylistViewFilter(
    PlaylistFilterState filter, {
    required List<int> tagIds,
    required TagMatchMode tagMatch,
    bool refreshIfUnchanged = false,
  }) async {
    final next = _sanitize(
      activeFilter.copyWith(
        playlist: filter,
        tagIds: tagIds,
        tagMatch: tagMatch,
      ),
    );
    if (refreshIfUnchanged && activeFilter == next) {
      await refresh();
      return;
    }
    await applyFilterState(next);
  }

  Future<void> applyTagFilter({
    required Iterable<int> tagIds,
    required TagMatchMode tagMatch,
  }) async {
    final ordered = <int>{
      for (final tagId in tagIds)
        if (tagId > 0) tagId,
    }.toList();
    if (ordered.isEmpty) return;
    await applyFilterState(
      activeFilter.copyWith(tagIds: ordered, tagMatch: tagMatch),
    );
  }

  /// 清空标签条件。只服务于把标签当附加筛选的入口（女优详情等）；
  /// 标签页依赖"空标签不请求"语义，不调用本方法。
  Future<void> clearTagFilter() => applyFilterState(
    activeFilter.copyWith(tagIds: const <int>[], tagMatch: TagMatchMode.or),
  );

  Future<void> blacklistMovies({required Iterable<String> movieNumbers}) async {
    final ordered = <String>{
      for (final movieNumber in movieNumbers)
        if (movieNumber.isNotEmpty) movieNumber,
    }.toList();
    if (ordered.isEmpty) return;
    await ref
        .read(moviesApiProvider)
        .setMoviesBlacklisted(movieNumbers: ordered, isBlacklisted: true);
    removeMovies(ordered);
    ref
        .read(movieBlacklistEventsProvider.notifier)
        .reportBatch(<MovieBlacklistChange>[
          for (final movieNumber in ordered)
            MovieBlacklistChange(movieNumber: movieNumber, isBlacklisted: true),
        ]);
  }

  Future<void> unblacklistMovie({required String movieNumber}) async {
    if (movieNumber.isEmpty) return;
    await ref
        .read(moviesApiProvider)
        .setMoviesBlacklisted(
          movieNumbers: <String>[movieNumber],
          isBlacklisted: false,
        );
    removeMovies(<String>[movieNumber]);
    ref
        .read(movieBlacklistEventsProvider.notifier)
        .reportChange(movieNumber: movieNumber, isBlacklisted: false);
  }

  void _applyBlacklistChanges(List<MovieBlacklistChange> changes) {
    if (changes.isEmpty) return;
    if (scope.source == MovieSummarySource.blacklisted) {
      final unblacklisted = <String>[
        for (final change in changes)
          if (!change.isBlacklisted) change.movieNumber,
      ];
      if (unblacklisted.isNotEmpty) {
        removeMovies(unblacklisted);
      }
      if (changes.any((change) => change.isBlacklisted)) {
        _scheduleBroadcastRefresh();
      }
      return;
    }
    final newlyBlacklisted = <String>[
      for (final change in changes)
        if (change.isBlacklisted) change.movieNumber,
    ];
    if (newlyBlacklisted.isNotEmpty) {
      removeMovies(newlyBlacklisted);
    }
  }

  void removeMovies(Iterable<String> movieNumbers) {
    final numbers = movieNumbers.toSet();
    final current = state.value;
    if (numbers.isEmpty || current == null) return;
    final paged = current.paged.removeWhere(
      (item) => numbers.contains(item.movieNumber),
    );
    if (!identical(paged, current.paged)) {
      state = AsyncData(current.copyWith(paged: paged));
    }
  }

  void _applyMediaChange(MovieMediaChange change) {
    final current = state.value;
    if (current == null) return;
    final remove =
        _isFilterableSource &&
        switch (current.filter.movie.status) {
          MovieStatusFilter.all => false,
          MovieStatusFilter.playable => !change.canPlay,
          MovieStatusFilter.subscribed => !change.isSubscribed,
          MovieStatusFilter.unsubscribed => change.isSubscribed,
        };
    final paged = remove
        ? current.paged.removeWhere(
            (item) => item.movieNumber == change.movieNumber,
          )
        : current.paged.patchWhere(
            (item) =>
                item.movieNumber == change.movieNumber &&
                (item.canPlay != change.canPlay ||
                    item.isSubscribed != change.isSubscribed),
            (item) => item.copyWith(
              canPlay: change.canPlay,
              isSubscribed: change.isSubscribed,
            ),
          );
    if (!identical(paged, current.paged)) {
      state = AsyncData(current.copyWith(paged: paged));
    }
  }

  void _applyCollectionTypeChange(MovieCollectionTypeChange change) {
    if (change.targetType != MovieCollectionType.collection ||
        !_removesCollectionMovies) {
      return;
    }
    removeMovies(<String>[change.movieNumber]);
  }

  bool get _removesCollectionMovies =>
      scope.source == MovieSummarySource.subscribedActorsLatest ||
      (_isFilterableSource &&
          activeFilter.movie.collectionType ==
              MovieCollectionTypeFilter.single);

  @override
  bool shouldRemoveSubscriptionChange(MovieSubscriptionChange change) {
    // 屏蔽列表中订阅影片会自动解除屏蔽，因此同步移出。
    if (scope.source == MovieSummarySource.blacklisted) {
      return change.isSubscribed;
    }
    // 「最近订阅」是订阅集合语义：退订即不再属于该列表。
    if (scope.source == MovieSummarySource.recentlySubscribed) {
      return !change.isSubscribed;
    }
    // 状态筛选视图：单条心形切换保留行、就地翻态；批量操作把不再满足条件的行移出。
    if (!change.fromBatch || !_isFilterableSource) {
      return false;
    }
    return switch (activeFilter.movie.status) {
      MovieStatusFilter.subscribed => !change.isSubscribed,
      MovieStatusFilter.unsubscribed => change.isSubscribed,
      _ => false,
    };
  }
}
