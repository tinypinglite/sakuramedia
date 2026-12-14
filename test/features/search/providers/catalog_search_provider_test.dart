import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/search/providers/catalog_search_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';

const _scope = 'test:catalog-search';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ProviderContainer container;
  late CatalogSearch notifier;

  CatalogSearchState readState() =>
      container.read(catalogSearchProvider(_scope));

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        statsFeaturesEnabledProvider.overrideWithValue(true),
      ],
      retry: (_, __) => null,
    );
    container.listen(catalogSearchProvider(_scope), (_, __) {});
    notifier = container.read(catalogSearchProvider(_scope).notifier);
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test(
    'local search queries movies and actors, switching tab when only actors match',
    () async {
      _enqueueLocalSearch(
        bundle,
        movies: [_movieItem()],
        actors: [_actorItem()],
      );
      await notifier.submit('abp123', useOnlineSearch: false);

      expect(bundle.adapter.hitCount('POST', '/movies/search/parse-number'), 0);
      expect(readState().activeKind, CatalogSearchKind.movies);
      expect(readState().isOnlineSearchActive, isFalse);
      expect(readState().movieResults.single.movieNumber, 'ABP-123');
      expect(readState().actorResults.single.id, 1);

      _enqueueLocalSearch(bundle, actors: [_actorItem()]);
      await notifier.submit('mikami', useOnlineSearch: false);
      expect(readState().activeKind, CatalogSearchKind.actors);
      expect(readState().movieResults, isEmpty);
      expect(readState().actorResults.single.id, 1);
    },
  );

  test('local search forwards movie filters and explicit sort', () async {
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies',
      body: _page([_movieItem()]),
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/actors',
      body: _page(const []),
    );

    await notifier.submit('abp123', useOnlineSearch: false);
    await notifier.applyMovieFilter(
      const MovieFilterState(
        status: MovieStatusFilter.playable,
        watchStatus: MovieWatchStatusFilter.watched,
        collectionType: MovieCollectionTypeFilter.all,
        years: <int>{2024},
      ),
    );
    await notifier.setMovieSort(
      field: MovieSortField.heat,
      direction: SortDirection.desc,
    );

    final movieRequests = bundle.adapter.requests
        .where((r) => r.path == '/movies')
        .toList();
    expect(movieRequests, hasLength(3));
    expect(movieRequests.first.uri.queryParameters['collection_type'], 'all');
    expect(
      movieRequests.last.uri.queryParameters,
      allOf([
        containsPair('query', 'abp123'),
        containsPair('status', 'playable'),
        containsPair('watch_status', 'watched'),
        containsPair('collection_type', 'all'),
        containsPair('year', '2024'),
        containsPair('sort', 'heat:desc'),
        containsPair('include_blacklisted', 'true'),
      ]),
    );
  });

  test('local search failure exposes error and clears results', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      statusCode: 500,
      body: const {
        'error': {'code': 'server_error', 'message': 'boom'},
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _page(const []),
    );

    await notifier.submit('abp123', useOnlineSearch: false);
    expect(readState().query, 'abp123');
    expect(readState().isLoading, isFalse);
    expect(readState().movieResults, isEmpty);
    expect(readState().actorResults, isEmpty);
    expect(readState().errorMessage, contains('boom'));
  });

  test(
    'online SSE movie search streams progress and re-runs same query',
    () async {
      _enqueueOnlineMovieSearch(
        bundle,
        chunks: [
          'event: search_started\ndata: {"movie_number":"ABP-123"}\n\n',
          'event: upsert_started\ndata: {"total":1}\n\n',
          _sseCompletedChunk(movies: const []),
        ],
      );
      await notifier.submit('abp123', useOnlineSearch: true);
      expect(readState().isOnlineSearchActive, isTrue);
      expect(readState().streamStatus?.message, '在线搜索已完成');
      expect(readState().movieResults, isEmpty);

      _enqueueOnlineMovieSearch(
        bundle,
        chunks: [
          _sseCompletedChunk(movies: [_movieItem()]),
        ],
      );
      await notifier.submit('abp123', useOnlineSearch: true);
      expect(bundle.adapter.hitCount('POST', '/movies/search/parse-number'), 2);
      expect(bundle.adapter.hitCount('POST', '/movies/metadata-imports'), 2);
      expect(readState().movieResults.single.movieNumber, 'ABP-123');
      expect(readState().errorMessage, isNull);
    },
  );

  test('online SSE stream parse error surfaces as search failure', () async {
    _enqueueOnlineMovieSearch(
      bundle,
      chunks: const ['event: completed\ndata: not-json\n\n'],
    );
    await notifier.submit('abp123', useOnlineSearch: true);

    expect(readState().movieResults, isEmpty);
    expect(readState().actorResults, isEmpty);
    expect(readState().errorMessage, isNotNull);
  });

  test('new local query cancels an in-flight online SSE stream', () async {
    _enqueueOnlineMovieSearch(
      bundle,
      chunks: const [
        'event: search_started\ndata: {"movie_number":"ABP-123"}\n\n',
      ],
      keepOpen: true,
    );
    _enqueueLocalSearch(bundle, actors: [_actorItem()]);

    unawaited(notifier.submit('abp123', useOnlineSearch: true));
    await _waitForRequest(bundle, 'POST', '/movies/metadata-imports');

    await notifier.submit('mikami', useOnlineSearch: false);
    expect(readState().query, 'mikami');
    expect(readState().activeKind, CatalogSearchKind.actors);
    expect(readState().isOnlineSearchActive, isFalse);
    expect(readState().actorResults.single.id, 1);
    expect(readState().errorMessage, isNull);
  });

  test(
    'online non-number query searches GFriends candidates and imports candidate',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/search/parse-number',
        body: const {
          'query': 'mikami',
          'parsed': false,
          'movie_number': null,
          'reason': 'movie_number_not_found',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors/gfriends/search',
        body: const [
          {
            'candidate_id': 'candidate-a',
            'name': '三上悠亚',
            'alias_names': ['三上悠亜'],
            'avatar_url': 'https://cdn.example/actor.jpg',
            'existing_actor_id': null,
          },
        ],
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/actors/gfriends/import',
        statusCode: 201,
        body: const {
          'id': 9,
          'name': '三上悠亚',
          'alias_name': '三上悠亚 / 三上悠亜',
          'profile_image': null,
          'is_subscribed': false,
        },
      );

      await notifier.submit('mikami', useOnlineSearch: true);
      expect(readState().isOnlineSearchActive, isTrue);
      expect(readState().actorCandidates.single.candidateId, 'candidate-a');

      final actor = await notifier.importActorCandidate('candidate-a');
      expect(actor?.summary.id, 9);
      expect(readState().actorCandidates.single.existingActorId, 9);
      expect(readState().importingActorCandidateIds, isEmpty);
    },
  );

  test(
    'local search includes blacklisted movies, clears blacklist on subscribe and syncs events',
    () async {
      _enqueueLocalSearch(
        bundle,
        movies: [_movieItem(movieNumber: 'BLK-001', isBlacklisted: true)],
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/BLK-001/subscription',
        statusCode: 204,
      );

      await notifier.submit('blk', useOnlineSearch: false);
      expect(readState().movieResults.single.isBlacklisted, isTrue);
      expect(
        bundle.adapter.requests
            .firstWhere((r) => r.path == '/movies')
            .uri
            .queryParameters['include_blacklisted'],
        'true',
      );

      final subResult = await notifier.toggleMovieSubscription('BLK-001');
      expect(subResult.status, MovieSubscriptionToggleStatus.subscribed);
      expect(readState().movieResults.single.isSubscribed, isTrue);
      expect(readState().movieResults.single.isBlacklisted, isFalse);

      final blacklistEvents = container.read(
        movieBlacklistEventsProvider.notifier,
      );
      blacklistEvents.reportChange(movieNumber: 'BLK-001', isBlacklisted: true);
      expect(readState().movieResults.single.isBlacklisted, isTrue);

      blacklistEvents.reportChange(
        movieNumber: 'BLK-001',
        isBlacklisted: false,
      );
      expect(readState().movieResults.single.isBlacklisted, isFalse);
    },
  );

  test(
    'local search paginates movies and actors with pageSize 24 and syncs watch state',
    () async {
      final page1Movies = List<Map<String, dynamic>>.generate(
        24,
        (i) => _movieItem(movieNumber: 'PAG-${i + 1}'),
      );
      final page2Movies = <Map<String, dynamic>>[
        _movieItem(movieNumber: 'PAG-24'), // duplicate guard
        _movieItem(movieNumber: 'PAG-25'),
      ];
      final page1Actors = List<Map<String, dynamic>>.generate(
        24,
        (i) => _actorItem(id: i + 1),
      );
      final page2Actors = <Map<String, dynamic>>[_actorItem(id: 25)];

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'items': page1Movies,
          'page': 1,
          'page_size': 24,
          'total': 25,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors',
        body: <String, dynamic>{
          'items': page1Actors,
          'page': 1,
          'page_size': 24,
          'total': 25,
        },
      );

      await notifier.submit('pag', useOnlineSearch: false);
      expect(readState().movieResults, hasLength(24));
      expect(readState().movieTotal, 25);
      expect(readState().hasMoreMovies, isTrue);
      expect(readState().actorResults, hasLength(24));
      expect(readState().actorTotal, 25);
      expect(readState().hasMoreActors, isTrue);

      final firstMovieReq = bundle.adapter.requests.firstWhere(
        (r) => r.path == '/movies',
      );
      expect(firstMovieReq.uri.queryParameters['page_size'], '24');
      expect(firstMovieReq.uri.queryParameters['page'], '1');

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'items': page2Movies,
          'page': 2,
          'page_size': 24,
          'total': 25,
        },
      );
      await notifier.loadMoreMovies();

      expect(readState().movieResults, hasLength(25));
      expect(readState().movieResults.last.movieNumber, 'PAG-25');
      expect(readState().moviePage, 2);
      expect(readState().hasMoreMovies, isFalse);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors',
        body: <String, dynamic>{
          'items': page2Actors,
          'page': 2,
          'page_size': 24,
          'total': 25,
        },
      );
      await notifier.loadMoreActors();

      expect(readState().actorResults, hasLength(25));
      expect(readState().actorResults.last.id, 25);
      expect(readState().actorPage, 2);
      expect(readState().hasMoreActors, isFalse);

      container
          .read(movieWatchStateEventsProvider.notifier)
          .reportChange(movieNumber: 'PAG-1', isWatched: true);
      expect(readState().movieResults.first.watchProgress?.finished, isTrue);

      container
          .read(movieWatchStateEventsProvider.notifier)
          .reportChange(movieNumber: 'PAG-1', isWatched: false);
      expect(readState().movieResults.first.watchProgress, isNull);
    },
  );

  test(
    'local search auto-falls back to online search when local catalog is empty',
    () async {
      _enqueueLocalSearch(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/status',
        body: const <String, dynamic>{
          'movies': <String, dynamic>{
            'total': 0,
            'subscribed': 0,
            'playable': 0,
          },
        },
      );
      _enqueueOnlineMovieSearch(
        bundle,
        chunks: [
          _sseCompletedChunk(movies: [_movieItem()]),
        ],
      );

      await notifier.submit('abp123', useOnlineSearch: false);

      expect(bundle.adapter.hitCount('GET', '/status'), 1);
      expect(bundle.adapter.hitCount('POST', '/movies/search/parse-number'), 1);
      expect(readState().useOnlineSearch, isTrue);
      expect(readState().isOnlineSearchActive, isTrue);
      expect(readState().movieResults.single.movieNumber, 'ABP-123');
    },
  );

  test(
    'local search stays local on zero hits when catalog already has movies',
    () async {
      _enqueueLocalSearch(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/status',
        body: const <String, dynamic>{
          'movies': <String, dynamic>{
            'total': 12,
            'subscribed': 3,
            'playable': 10,
          },
        },
      );

      await notifier.submit('abp999', useOnlineSearch: false);

      expect(bundle.adapter.hitCount('GET', '/status'), 1);
      expect(bundle.adapter.hitCount('POST', '/movies/search/parse-number'), 0);
      expect(readState().useOnlineSearch, isFalse);
      expect(readState().isOnlineSearchActive, isFalse);
      expect(readState().movieResults, isEmpty);
      expect(readState().errorMessage, isNull);
    },
  );
}

Map<String, dynamic> _movieItem({
  String movieNumber = 'ABP-123',
  bool isSubscribed = false,
  bool isBlacklisted = false,
}) => <String, dynamic>{
  'id': 11,
  'movie_number': movieNumber,
  'title': 'Movie 1',
  'cover_image': null,
  'release_date': null,
  'duration_minutes': 120,
  'is_subscribed': isSubscribed,
  'is_blacklisted': isBlacklisted,
  'can_play': true,
};

Map<String, dynamic> _actorItem({int id = 1}) => <String, dynamic>{
  'id': id,
  'name': '三上悠亚',
  'alias_name': '三上悠亚 / 鬼头桃菜',
  'profile_image': null,
  'is_subscribed': false,
};

Map<String, dynamic> _page(List<Map<String, dynamic>> items) =>
    <String, dynamic>{
      'items': items,
      'page': 1,
      'page_size': 50,
      'total': items.length,
    };

void _enqueueLocalSearch(
  TestApiBundle bundle, {
  List<Map<String, dynamic>> movies = const [],
  List<Map<String, dynamic>> actors = const [],
}) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies',
    body: _page(movies),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/actors',
    body: _page(actors),
  );
}

void _enqueueOnlineMovieSearch(
  TestApiBundle bundle, {
  required List<String> chunks,
  bool keepOpen = false,
}) {
  bundle.adapter.enqueueJson(
    method: 'POST',
    path: '/movies/search/parse-number',
    body: const {
      'query': 'abp123',
      'parsed': true,
      'movie_number': 'ABP-123',
      'reason': null,
    },
  );
  bundle.adapter.enqueueSse(
    method: 'POST',
    path: '/movies/metadata-imports',
    chunks: chunks,
    keepOpen: keepOpen,
  );
}

String _sseCompletedChunk({required List<Map<String, dynamic>> movies}) {
  final payload = jsonEncode({
    'success': true,
    'movies': movies,
    'failed_items': const [],
    'stats': {
      'total': movies.length,
      'created_count': movies.length,
      'already_exists_count': 0,
      'failed_count': 0,
    },
  });
  return 'event: completed\ndata: $payload\n\n';
}

Future<void> _waitForRequest(
  TestApiBundle bundle,
  String method,
  String path,
) async {
  for (var index = 0; index < 200; index += 1) {
    if (bundle.adapter.hitCount(method, path) > 0) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('$method $path was not requested');
}
