import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  MovieSubscriptionEvents subscriptionBroadcaster() =>
      container.read(movieSubscriptionEventsProvider.notifier);
  MovieCollectionTypeEvents collectionBroadcaster() =>
      container.read(movieCollectionTypeEventsProvider.notifier);
  MovieBlacklistEvents blacklistBroadcaster() =>
      container.read(movieBlacklistEventsProvider.notifier);

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        statsFeaturesEnabledProvider.overrideWithValue(true),
      ],
      retry: (_, __) => null,
    );
    container.listen(movieSubscriptionEventsProvider, (_, __) {});
    container.listen(movieCollectionTypeEventsProvider, (_, __) {});
    container.listen(movieMediaEventsProvider, (_, __) {});
    container.listen(actorSubscriptionEventsProvider, (_, __) {});
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<void> prime(
    MovieSummaryScope scope,
    List<Map<String, dynamic>> items, {
    int? total,
  }) {
    final path = switch (scope.source) {
      MovieSummarySource.latest => '/movies/latest',
      MovieSummarySource.subscribedActorsLatest =>
        '/movies/subscribed-actors/latest',
      MovieSummarySource.playlist => '/playlists/${scope.resourceId}/movies',
      MovieSummarySource.series => '/movies/by-series',
      _ => '/movies',
    };
    final method = scope.source == MovieSummarySource.series ? 'POST' : 'GET';
    bundle.adapter.enqueueJson(
      method: method,
      path: path,
      body: _page(
        items: items,
        total: total ?? items.length,
        pageSize: scope.pageSize,
      ),
    );
    container.listen(movieSummaryProvider(scope), (_, __) {});
    return container.read(movieSummaryProvider(scope).future);
  }

  test('分辨率筛选发送参数，退出可播放后清空并回到第一页', () async {
    const scope = MovieSummaryScope.actor(actorId: 8, pageSize: 1);
    await prime(scope, [_movie('ABC-001')]);
    final notifier = container.read(movieSummaryProvider(scope).notifier);
    final filter = MovieFilterState.initial.copyWith(
      status: MovieStatusFilter.playable,
      resolution: PlaylistResolutionFilter.k4k,
    );
    for (final next in [
      filter,
      filter.copyWith(status: MovieStatusFilter.all),
      filter
          .copyWith(status: MovieStatusFilter.all)
          .copyWith(status: MovieStatusFilter.playable),
    ]) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: _page(items: [_movie('ABC-002')], total: 1, pageSize: 1),
      );
      await notifier.applyMovieFilter(next);
      expect(
        bundle.adapter.requests.last.uri.queryParameters['resolution'],
        next.resolution?.apiValue,
      );
      expect(bundle.adapter.requests.last.uri.queryParameters['page'], '1');
    }
  });

  test('媒体变更同步女优影片状态，保留已加载分页且不重拉列表', () async {
    const scope = MovieSummaryScope.actor(actorId: 8, pageSize: 1);
    await prime(scope, [_movie('ABC-001')], total: 3);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(items: [_movie('ABC-002')], total: 3, pageSize: 1, page: 2),
    );
    await container.read(movieSummaryProvider(scope).notifier).loadMore();
    final before = container.read(movieSummaryProvider(scope)).requireValue;

    container
        .read(movieMediaEventsProvider.notifier)
        .reportChange(
          const MovieMediaChange(
            movieNumber: 'ABC-002',
            canPlay: false,
            isSubscribed: true,
          ),
        );
    await _settleEvents();

    final after = container.read(movieSummaryProvider(scope)).requireValue;
    expect(after.paged.items.map((i) => i.movieNumber), ['ABC-001', 'ABC-002']);
    expect(after.paged.items.first.canPlay, isTrue);
    expect(after.paged.items.last.canPlay, isFalse);
    expect(after.paged.items.last.isSubscribed, isTrue);
    expect(after.paged.currentPage, 2);
    expect(after.paged.total, 3);
    expect(after.paged.hasMore, isTrue);
    expect(after.paged.syncedAt, before.paged.syncedAt);
    expect(bundle.adapter.requests, hasLength(2));
  });

  for (final status in [
    MovieStatusFilter.playable,
    MovieStatusFilter.subscribed,
    MovieStatusFilter.unsubscribed,
  ]) {
    test('媒体变更移除不符合女优影片 ${status.apiValue} 筛选的条目', () async {
      const scope = MovieSummaryScope.actor(actorId: 8);
      final subscribed = status != MovieStatusFilter.unsubscribed;
      final movies = [
        _movie('ABC-001', isSubscribed: subscribed),
        _movie('ABC-002', isSubscribed: subscribed),
      ];
      await prime(scope, movies);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: _page(items: movies, total: 2),
      );
      await container
          .read(movieSummaryProvider(scope).notifier)
          .applyMovieFilter(MovieFilterState(status: status));

      final event = MovieMediaChange(
        movieNumber: 'ABC-001',
        canPlay: false,
        isSubscribed: !subscribed,
      );
      container.read(movieMediaEventsProvider.notifier).reportChange(event);
      await _settleEvents();
      container.read(movieMediaEventsProvider.notifier).reportChange(event);
      await _settleEvents();

      final state = container.read(movieSummaryProvider(scope)).requireValue;
      expect(state.paged.items.single.movieNumber, 'ABC-002');
      expect(state.paged.total, 1);
      expect(state.paged.hasMore, isFalse);
      expect(bundle.adapter.requests, hasLength(2));
    });
  }

  test('actor scope 携带 actor_id 与组合筛选参数，movies scope 合集变更就地移除单体条目', () async {
    const actorScope = MovieSummaryScope.actor(actorId: 8);
    await prime(actorScope, [_movie('ABC-001')]);
    expect(
      bundle.adapter.requests.single.uri.queryParameters,
      allOf([
        containsPair('actor_id', '8'),
        containsPair('collection_type', 'single'),
      ]),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(items: [_movie('ABC-002')], total: 1),
    );
    await container
        .read(movieSummaryProvider(actorScope).notifier)
        .applyMovieFilter(
          MovieFilterState(
            status: MovieStatusFilter.subscribed,
            years: const <int>{2023, 2024},
            interaction: MovieInteractionFilter.initial.withRange(
              MovieInteractionMetric.heat,
              min: 1000,
              max: 20000,
            ),
          ),
        );
    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([
        containsPair('status', 'subscribed'),
        containsPair('year', '2024,2023'),
        containsPair('heat_min', '1000'),
        containsPair('heat_max', '20000'),
      ]),
    );

    const moviesScope = MovieSummaryScope.movies(
      instanceKey: 'desktop:movies:list',
    );
    await prime(moviesScope, [_movie('ABC-001'), _movie('ABC-002')]);
    collectionBroadcaster().reportChange(
      movieNumber: 'ABC-002',
      targetType: MovieCollectionType.collection,
    );
    await _settleEvents();
    final state = container
        .read(movieSummaryProvider(moviesScope))
        .requireValue;
    expect(state.paged.items.map((i) => i.movieNumber), ['ABC-001']);
    expect(state.paged.total, 1);
  });

  test('tags scope 无预选时懒加载，预选标签首拉即请求且同值同步短路', () async {
    const lazyScope = MovieSummaryScope.tags(instanceKey: 'desktop:tags:list');
    container.listen(movieSummaryProvider(lazyScope), (_, _) {});
    final emptyState = await container.read(
      movieSummaryProvider(lazyScope).future,
    );
    expect(bundle.adapter.requests, isEmpty);
    expect(emptyState.paged.currentPage, 0);
    expect(emptyState.paged.items, isEmpty);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(items: [_movie('ABC-001')], total: 1),
    );
    await container
        .read(movieSummaryProvider(lazyScope).notifier)
        .applyTagFilter(tagIds: const <int>[7], tagMatch: TagMatchMode.or);
    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([containsPair('tag_ids', '7'), containsPair('tag_match', 'or')]),
    );

    const preselectedScope = MovieSummaryScope.tags(
      instanceKey: 'mobile:tags:detail:7',
      initialTagIds: <int>[7],
      initialTagMatch: TagMatchMode.and,
    );
    await prime(preselectedScope, [_movie('ABC-002')]);
    final requestsBefore = bundle.adapter.requests.length;
    await container
        .read(movieSummaryProvider(preselectedScope).notifier)
        .applyTagFilter(tagIds: const <int>[7], tagMatch: TagMatchMode.and);
    expect(bundle.adapter.requests, hasLength(requestsBefore));
  });

  test('屏蔽影片 scope 与普通影片列表的黑名单事件双向同步', () async {
    const blacklistedScope = MovieSummaryScope.blacklisted();
    await prime(blacklistedScope, [_movie('ABC-001'), _movie('ABC-002')]);
    final req = bundle.adapter.requests.single;
    expect(req.uri.queryParameters['blacklisted'], 'true');
    expect(req.uri.queryParameters.containsKey('collection_type'), isFalse);

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/movies/blacklist',
      statusCode: 204,
    );
    await container
        .read(movieSummaryProvider(blacklistedScope).notifier)
        .unblacklistMovie(movieNumber: 'ABC-001');
    expect(
      container
          .read(movieSummaryProvider(blacklistedScope))
          .requireValue
          .paged
          .items
          .single
          .movieNumber,
      'ABC-002',
    );
    expect(bundle.adapter.requests.last.body, const {
      'movie_numbers': ['ABC-001'],
    });

    // 订阅屏蔽影片会自动从屏蔽列表中移除。
    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-002',
      isSubscribed: true,
    );
    expect(
      container
          .read(movieSummaryProvider(blacklistedScope))
          .requireValue
          .paged
          .items,
      isEmpty,
    );

    const normalScope = MovieSummaryScope.movies();
    await prime(normalScope, [
      _movie('ABC-001'),
      _movie('ABC-002'),
      _movie('ABC-003'),
    ]);
    blacklistBroadcaster().reportChange(
      movieNumber: 'ABC-001',
      isBlacklisted: true,
    );
    expect(
      container
          .read(movieSummaryProvider(normalScope))
          .requireValue
          .paged
          .items
          .map((i) => i.movieNumber),
      ['ABC-002', 'ABC-003'],
    );

    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/movies/blacklist',
      statusCode: 204,
    );
    await container
        .read(movieSummaryProvider(normalScope).notifier)
        .blacklistMovies(movieNumbers: const <String>['ABC-002']);
    final afterBlacklist = container
        .read(movieSummaryProvider(normalScope))
        .requireValue;
    expect(afterBlacklist.paged.items.single.movieNumber, 'ABC-003');
    expect(afterBlacklist.paged.total, 1);
  });

  test('播放列表 scope 发送预填筛选，临时清空保留空覆盖参数且支持强制刷新', () async {
    final initialFilter = PlaylistFilterState.initial.copyWith(
      statuses: const {MovieStatusFilter.playable},
      statusMatch: TagMatchMode.and,
      watchStatuses: const {MovieWatchStatusFilter.unwatched},
      years: const {2024},
      resolutions: const {PlaylistResolutionFilter.k4k},
      mediaTagIds: const [3],
      mediaTagMatch: TagMatchMode.and,
    );
    final scope = MovieSummaryScope.playlist(
      playlistId: 7,
      initialPlaylistFilter: initialFilter,
      initialTagIds: const [1, 2],
      initialTagMatch: TagMatchMode.and,
    );
    await prime(scope, [_movie('PLAY-001')]);

    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([
        containsPair('statuses', 'playable'),
        containsPair('status_match', 'and'),
        containsPair('watch_statuses', 'unwatched'),
        containsPair('watch_match', 'or'),
        containsPair('year', '2024'),
        containsPair('resolutions', '4K'),
        containsPair('tag_ids', '1,2'),
        containsPair('tag_match', 'and'),
        containsPair('media_tag_ids', '3'),
        containsPair('media_tag_match', 'and'),
      ]),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/7/movies',
      body: _page(
        items: [_movie('PLAY-002')],
        total: 1,
        pageSize: scope.pageSize,
      ),
    );
    final notifier = container.read(movieSummaryProvider(scope).notifier);
    await notifier.applyPlaylistViewFilter(
      PlaylistFilterState.initial,
      tagIds: const <int>[],
      tagMatch: TagMatchMode.or,
    );
    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([
        containsPair('statuses', ''),
        containsPair('watch_statuses', ''),
        containsPair('year', ''),
        containsPair('resolutions', ''),
        containsPair('tag_ids', ''),
        containsPair('media_tag_ids', ''),
      ]),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/7/movies',
      body: _page(
        items: [_movie('PLAY-003')],
        total: 1,
        pageSize: scope.pageSize,
      ),
    );
    await notifier.applyPlaylistViewFilter(
      PlaylistFilterState.initial,
      tagIds: const <int>[],
      tagMatch: TagMatchMode.or,
      refreshIfUnchanged: true,
    );
    expect(bundle.adapter.hitCount('GET', '/playlists/7/movies'), 3);
    expect(
      container
          .read(movieSummaryProvider(scope))
          .requireValue
          .paged
          .items
          .single
          .movieNumber,
      'PLAY-003',
    );
  });

  test('女优上新 scope 响应订阅/合集广播并在女优退订后重拉列表', () async {
    const scope = MovieSummaryScope.subscribedActorsLatest();
    await prime(scope, [
      _movie('ABC-001', isSubscribed: false),
      _movie('ABC-002', isSubscribed: true),
    ]);

    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-001',
      isSubscribed: true,
    );
    collectionBroadcaster().reportChange(
      movieNumber: 'ABC-002',
      targetType: MovieCollectionType.collection,
    );
    await _settleEvents();
    final afterEvents = container
        .read(movieSummaryProvider(scope))
        .requireValue;
    expect(afterEvents.paged.items.single.movieNumber, 'ABC-001');
    expect(afterEvents.paged.items.single.isSubscribed, isTrue);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/subscribed-actors/latest',
      body: _page(items: const [], total: 0, pageSize: scope.pageSize),
    );
    container
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(actorId: 3, isSubscribed: false);
    await _waitFor(
      () =>
          container
              .read(movieSummaryProvider(scope))
              .value
              ?.paged
              .items
              .isEmpty ??
          false,
    );
    expect(
      container.read(movieSummaryProvider(scope)).requireValue.paged.items,
      isEmpty,
    );
  });

  test('状态筛选视图：单条翻转留行就地更新，批量翻转即时移除', () async {
    const subScope = MovieSummaryScope.movies(
      instanceKey: 'desktop:movies:sub',
    );
    await prime(subScope, [
      _movie('ABC-001', isSubscribed: true),
      _movie('ABC-002', isSubscribed: true),
    ]);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(
        items: [
          _movie('ABC-001', isSubscribed: true),
          _movie('ABC-002', isSubscribed: true),
        ],
        total: 2,
      ),
    );
    await container
        .read(movieSummaryProvider(subScope).notifier)
        .applyMovieFilter(
          const MovieFilterState(status: MovieStatusFilter.subscribed),
        );

    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-001',
      isSubscribed: false,
    );
    await _settleEvents();
    var state = container.read(movieSummaryProvider(subScope)).requireValue;
    expect(state.paged.items.map((i) => i.movieNumber), ['ABC-001', 'ABC-002']);
    expect(state.paged.items.first.isSubscribed, isFalse);

    subscriptionBroadcaster().reportBatch(const [
      MovieSubscriptionChange(
        movieNumber: 'ABC-001',
        isSubscribed: false,
        fromBatch: true,
      ),
    ]);
    await _settleEvents();
    state = container.read(movieSummaryProvider(subScope)).requireValue;
    expect(state.paged.items.map((i) => i.movieNumber), ['ABC-002']);
    expect(state.paged.total, 1);

    const unsubScope = MovieSummaryScope.movies(
      instanceKey: 'desktop:movies:unsub',
    );
    await prime(unsubScope, [_movie('ABC-001', isSubscribed: false)]);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(items: [_movie('ABC-001', isSubscribed: false)], total: 1),
    );
    await container
        .read(movieSummaryProvider(unsubScope).notifier)
        .applyMovieFilter(
          const MovieFilterState(status: MovieStatusFilter.unsubscribed),
        );

    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-001',
      isSubscribed: true,
    );
    await _settleEvents();
    state = container.read(movieSummaryProvider(unsubScope)).requireValue;
    expect(state.paged.items.single.isSubscribed, isTrue);
    expect(state.paged.total, 1);
  });

  test('最近订阅 scope 按订阅时间倒序，退订即移除，已翻页时订阅广播暖刷新前插新片且保留后续页', () async {
    const scope = MovieSummaryScope.recentlySubscribed();
    await prime(scope, [
      _movie('ABC-001', isSubscribed: true),
      _movie('ABC-002', isSubscribed: true),
    ], total: 4);
    expect(
      bundle.adapter.requests.single.uri.queryParameters,
      allOf([
        containsPair('status', 'subscribed'),
        containsPair('sort', 'subscribed_at:desc'),
      ]),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(
        items: [
          _movie('ABC-003', isSubscribed: true),
          _movie('ABC-004', isSubscribed: true),
        ],
        total: 4,
        pageSize: scope.pageSize,
        page: 2,
      ),
    );
    await container.read(movieSummaryProvider(scope).notifier).loadMore();

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(
        items: [
          _movie('ABC-005', isSubscribed: true),
          _movie('ABC-001', isSubscribed: true),
        ],
        total: 5,
        pageSize: scope.pageSize,
      ),
    );
    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-005',
      isSubscribed: true,
    );
    await _waitFor(
      () =>
          container
              .read(movieSummaryProvider(scope))
              .value
              ?.paged
              .items
              .any((i) => i.movieNumber == 'ABC-005') ??
          false,
    );
    await _settleEvents();

    var state = container.read(movieSummaryProvider(scope)).requireValue;
    expect(state.paged.items.map((i) => i.movieNumber), [
      'ABC-005',
      'ABC-001',
      'ABC-002',
      'ABC-003',
      'ABC-004',
    ]);
    expect(state.paged.currentPage, 2);
    expect(state.paged.total, 5);

    subscriptionBroadcaster().reportChange(
      movieNumber: 'ABC-005',
      isSubscribed: false,
    );
    await _settleEvents();
    state = container.read(movieSummaryProvider(scope)).requireValue;
    expect(state.paged.items.first.movieNumber, 'ABC-001');
    expect(state.paged.total, 4);
  });

  test('批量取消订阅精准回滚 skipped 并以 fromBatch=true 广播已接受项', () async {
    const scope = MovieSummaryScope.latest();
    await prime(scope, [
      _movie('ABC-001', isSubscribed: true),
      _movie('ABC-002', isSubscribed: true),
    ]);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/unsubscriptions',
      body: const {
        'requested_count': 2,
        'updated_count': 1,
        'skipped_count': 1,
        'skipped': [
          {'movie_number': 'ABC-002', 'reason': 'has_media'},
        ],
      },
    );

    final broadcastChanges = <MovieSubscriptionChange>[];
    container.listen(movieSubscriptionEventsProvider, (_, next) {
      if (next.hasValue) broadcastChanges.addAll(next.requireValue);
    });
    final result = await container
        .read(movieSummaryProvider(scope).notifier)
        .batchToggleSubscription(
          movieNumbers: const <String>['ABC-001', 'ABC-002'],
          subscribe: false,
        );

    expect(result.updatedCount, 1);
    expect(result.skippedHasMediaNumbers, const ['ABC-002']);
    expect(broadcastChanges.single.movieNumber, 'ABC-001');
    expect(broadcastChanges.single.fromBatch, isTrue);
    expect(
      container
          .read(movieSummaryProvider(scope))
          .requireValue
          .paged
          .items
          .map((i) => i.isSubscribed),
      const [false, true],
    );
  });

  test('我的评分 scope 请求 rated=true 与总分排序，并保留筛选覆盖', () async {
    const scope = MovieSummaryScope.ratedList;
    await prime(scope, [
      <String, dynamic>{..._movie('ABC-001'), 'my_score': 4.5},
    ]);

    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([
        containsPair('rated', 'true'),
        containsPair('status', 'all'),
        containsPair('collection_type', 'all'),
        containsPair('number_source', 'all'),
        containsPair('sort', 'my_score:desc'),
      ]),
    );
    final state = container.read(movieSummaryProvider(scope)).requireValue;
    expect(state.paged.items.single.myScore, 4.5);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _page(items: [_movie('ABC-002')], total: 1),
    );
    await container
        .read(movieSummaryProvider(scope).notifier)
        .applyMovieFilter(
          state.filter.movie.copyWith(
            status: MovieStatusFilter.subscribed,
            collectionType: MovieCollectionTypeFilter.single,
            numberSource: MovieNumberSourceFilter.fc2,
          ),
        );
    expect(
      bundle.adapter.requests.last.uri.queryParameters,
      allOf([
        containsPair('status', 'subscribed'),
        containsPair('collection_type', 'single'),
        containsPair('number_source', 'fc2'),
        containsPair('sort', 'my_score:desc'),
      ]),
    );
  });
}

Future<void> _settleEvents() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Future<void> _waitFor(bool Function() condition) async {
  for (var attempt = 0; attempt < 200 && !condition(); attempt++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Map<String, dynamic> _page({
  required List<Map<String, dynamic>> items,
  required int total,
  int pageSize = 24,
  int page = 1,
}) => <String, dynamic>{
  'items': items,
  'page': page,
  'page_size': pageSize,
  'total': total,
};

Map<String, dynamic> _movie(String movieNumber, {bool isSubscribed = false}) =>
    <String, dynamic>{
      'movie_number': movieNumber,
      'title': 'Movie $movieNumber',
      'cover_image': null,
      'release_date': '2024-01-02',
      'duration_minutes': 120,
      'heat': 1,
      'is_subscribed': isSubscribed,
      'can_play': true,
    };
