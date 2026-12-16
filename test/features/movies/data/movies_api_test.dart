import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_manual_scrape_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/l10n/app_localizations_en.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late MoviesApi moviesApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    moviesApi = MoviesApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test('getMovies encodes complex filter query parameters', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 77,
            'movie_number': 'BLK-001',
            'title': 'Blocked Movie',
            'is_subscribed': false,
            'is_blacklisted': true,
            'can_play': false,
          },
          <String, dynamic>{
            'id': 78,
            'movie_number': 'NRM-002',
            'title': 'Normal Movie',
            'is_subscribed': false,
            'can_play': true,
          },
        ],
        'page': 1,
        'page_size': 24,
        'total': 2,
      },
    );

    final page = await moviesApi.getMovies(
      status: MovieStatusFilter.unsubscribed,
      collectionType: MovieCollectionTypeFilter.single,
      sort: 'release_date:desc',
      interaction: MovieInteractionFilter.initial.withRange(
        MovieInteractionMetric.heat,
        min: 1000,
        max: 5000,
      ),
      actorId: 7,
      years: const <int>[2024, 2026],
      actorAgeMin: 20,
      actorAgeMax: 30,
      query: '温泉 三上',
      tagIds: const <int>[1, 2, 3],
      tagMatch: TagMatchMode.and,
      mediaTagIds: const <int>[4, 9],
      mediaTagMatch: TagMatchMode.and,
      includeBlacklisted: true,
      blacklisted: true,
      page: 1,
      pageSize: 24,
    );

    final query = bundle.adapter.requests.single.uri.queryParameters;
    expect(query, <String, String>{
      'page': '1',
      'page_size': '24',
      'query': '温泉 三上',
      'status': 'unsubscribed',
      'collection_type': 'single',
      'sort': 'release_date:desc',
      'actor_id': '7',
      'year': '2026,2024',
      'heat_min': '1000',
      'heat_max': '5000',
      'actor_age_min': '20',
      'actor_age_max': '30',
      'blacklisted': 'true',
      'include_blacklisted': 'true',
      'tag_ids': '1,2,3',
      'tag_match': 'and',
      'media_tag_ids': '4,9',
      'media_tag_match': 'and',
    });
    expect(page.items[0].isBlacklisted, isTrue);
    expect(page.items[1].isBlacklisted, isFalse);
    expect(
      page.items[0].copyWithSubscriptionStatus(true).isBlacklisted,
      isFalse,
    );
  });

  test('getMovies omits unset or empty optional query parameters', () async {
    for (var i = 0; i < 2; i++) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: _emptyMoviePage(),
      );
    }

    await moviesApi.getMovies();
    await moviesApi.getMovies(
      years: const <int>[],
      tagIds: const <int>[],
      tagMatch: TagMatchMode.and,
      mediaTagIds: const <int>[],
      mediaTagMatch: TagMatchMode.and,
      page: 1,
      pageSize: 24,
    );

    expect(
      bundle.adapter.requests.every(
        (request) => request.uri.queryParameters.keys.toSet().difference(
          const <String>{'page', 'page_size'},
        ).isEmpty,
      ),
      isTrue,
    );
  });

  group('searchOnlineMoviesStream', () {
    test('parses completed SSE result', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: search_started\n'
              'data: {"movie_number":"ABP-123"}\n\n',
          'event: movie_found\n'
              'data: {"movies":[{"movie_number":"ABP-123","title":"title-ABP-123","cover_image":"https://example.com/cover.jpg"}],"total":1}\n\n',
          'event: upsert_started\n'
              'data: {"total":1}\n\n',
          'event: completed\n'
              'data: {"success":true,"movies":[{"movie_number":"ABP-123","title":"Movie 1","cover_image":null,"release_date":null,"duration_minutes":120,"is_subscribed":false,"can_play":true}],"failed_items":[],"stats":{"total":1,"created_count":1,"already_exists_count":0,"failed_count":0}}\n\n',
        ],
      );

      final updates = await moviesApi
          .searchOnlineMoviesStream(movieNumber: 'ABP-123')
          .toList();

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/movies/metadata-imports');
      expect(request.body, <String, dynamic>{'movie_number': 'ABP-123'});
      expect(updates.map((u) => u.stage), <String>[
        'search_started',
        'movie_found',
        'upsert_started',
        'completed',
      ]);
      expect(updates.last.message, '在线搜索已完成');
      expect(updates.last.success, isTrue);
      expect(updates.last.results.single.movieNumber, 'ABP-123');
    });

    test('exposes metadata fallback source errors', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: movie_found\n'
              'data: {"movies":[{"movie_number":"ABP-123","title":"fallback","cover_image":null}],"total":1,"source_errors":[{"source":"metadata_one","source_name":"Metadata One","reason":"metadata_fetch_failed","detail":"plugin offline"}]}\n\n',
          'event: completed\n'
              'data: {"success":true,"movies":[{"movie_number":"ABP-123","title":"fallback","cover_image":null,"release_date":null,"duration_minutes":0,"is_subscribed":false,"can_play":false}],"source_errors":[{"source":"metadata_one","source_name":"Metadata One","reason":"metadata_fetch_failed","detail":"plugin offline"}],"stats":{"total":1,"created_count":1,"already_exists_count":0,"failed_count":0}}\n\n',
        ],
      );

      final updates = await moviesApi
          .searchOnlineMoviesStream(movieNumber: 'ABP-123')
          .toList();

      expect(updates.first.sourceErrors.single.reason, 'metadata_fetch_failed');
      expect(updates.last.sourceErrors.single.sourceName, 'Metadata One');
    });

    test('localizes progress messages', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: search_started\n'
              'data: {"movie_number":"ABP-123"}\n\n',
          'event: completed\n'
              'data: {"success":true,"movies":[],"failed_items":[],"stats":{"total":0,"created_count":0,"already_exists_count":0,"failed_count":0}}\n\n',
        ],
      );

      final englishApi = MoviesApi(
        apiClient: bundle.apiClient,
        l10n: () => AppLocalizationsEn(),
      );
      final updates = await englishApi
          .searchOnlineMoviesStream(movieNumber: 'ABP-123')
          .toList();

      expect(updates.first.message, 'Searching external sources for movies...');
      expect(updates.last.message, 'Online search complete');
    });

    test('keeps not found as non-error completion', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: search_started\n'
              'data: {"movie_number":"ABP-404"}\n\n',
          'event: completed\n'
              'data: {"success":false,"reason":"movie_not_found","movies":[]}\n\n',
        ],
      );

      final updates = await moviesApi
          .searchOnlineMoviesStream(movieNumber: 'ABP-404')
          .toList();

      expect(updates.last.success, isFalse);
      expect(updates.last.reason, 'movie_not_found');
      expect(updates.last.results, isEmpty);
    });

    test('supports chunked SSE events', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: completed\n',
          'data: {"success":true,"movies":[{"movie_number":"MovieA1",',
          '"movie_number":"ABP-123","title":"Movie 1","cover_image":null,',
          '"release_date":null,"duration_minutes":120,"is_subscribed":false,"can_play":true}],"failed_items":[],"stats":{"total":1,"created_count":1,"already_exists_count":0,"failed_count":0}}\n\n',
        ],
      );

      final updates = await moviesApi
          .searchOnlineMoviesStream(movieNumber: 'ABP-123')
          .toList();

      expect(updates.single.results.single.movieNumber, 'ABP-123');
    });

    test('converts invalid SSE payload to ApiException', () async {
      bundle.adapter.enqueueSse(
        method: 'POST',
        path: '/movies/metadata-imports',
        chunks: <String>[
          'event: completed\n'
              'data: not-json\n\n',
        ],
      );

      await expectLater(
        () =>
            moviesApi.searchOnlineMoviesStream(movieNumber: 'ABP-123').toList(),
        throwsA(isA<ApiException>()),
      );
    });
  });

  test(
    'setMoviesBlacklisted uses PUT for blacklist and DELETE for unblacklist',
    () async {
      bundle.adapter
        ..enqueueJson(method: 'PUT', path: '/movies/blacklist', statusCode: 204)
        ..enqueueJson(
          method: 'DELETE',
          path: '/movies/blacklist',
          statusCode: 204,
        );

      await moviesApi.setMoviesBlacklisted(
        movieNumbers: const <String>['ABC-001', 'ABC-002'],
        isBlacklisted: true,
      );
      await moviesApi.setMoviesBlacklisted(
        movieNumbers: const <String>['ABC-001'],
        isBlacklisted: false,
      );

      expect(bundle.adapter.requests.map((r) => r.method), <String>[
        'PUT',
        'DELETE',
      ]);
      expect(bundle.adapter.requests.first.body, <String, dynamic>{
        'movie_numbers': <String>['ABC-001', 'ABC-002'],
      });
      expect(bundle.adapter.requests.last.body, <String, dynamic>{
        'movie_numbers': <String>['ABC-001'],
      });
    },
  );

  test(
    'getMergedPlayback sends library_id and optional ordered media_ids',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'GET',
          path: '/movies/ABC-001/merged-playback',
          body: <String, dynamic>{
            'play_url': '/media/merged-play/index.m3u8?media_ids=10,11',
          },
        )
        ..enqueueJson(
          method: 'GET',
          path: '/movies/ABC-001/merged-playback',
          body: <String, dynamic>{
            'play_url': '/media/merged-play/stream.mp4?media_ids=12,10',
          },
        );

      final defaultPlayback = await moviesApi.getMergedPlayback(
        movieNumber: 'ABC-001',
        libraryId: 9,
      );
      await moviesApi.getMergedPlayback(
        movieNumber: 'ABC-001',
        libraryId: 9,
        mediaIds: const <int>[12, 10],
      );

      expect(
        defaultPlayback.playUrl,
        contains('/media/merged-play/index.m3u8'),
      );
      expect(
        bundle.adapter.requests.first.uri.queryParameters,
        <String, String>{'library_id': '9'},
      );
      expect(bundle.adapter.requests.last.uri.queryParameters, <String, String>{
        'library_id': '9',
        'media_ids': '12,10',
      });
    },
  );

  test(
    'translateMovie posts force and backfill_summary and parses result',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/translate',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'title': '中文标题',
          'summary': '中文简介',
          'title_translated': true,
          'summary_translated': true,
          'summary_backfilled': true,
          'title_status': 'translated',
          'summary_status': 'translated',
          'error_message': null,
        },
      );

      final result = await moviesApi.translateMovie(movieNumber: 'ABC-001');

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/movies/ABC-001/translate');
      expect(request.body, const <String, dynamic>{
        'force': true,
        'backfill_summary': true,
      });
      expect(result.movieNumber, 'ABC-001');
      expect(result.title, '中文标题');
      expect(result.summary, '中文简介');
      expect(result.titleTranslated, isTrue);
      expect(result.summaryTranslated, isTrue);
      expect(result.summaryBackfilled, isTrue);
      expect(result.titleStatus, 'translated');
      expect(result.summaryStatus, 'translated');
      expect(result.errorMessage, isNull);
    },
  );

  test('manual scrape API methods encode payloads and parse responses', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'dmm',
          'display_name': 'DMM',
          'matches_movie_number': true,
          'supported_number_kinds': <String>['standard'],
          'provided_fields': <String>['title', 'summary', 'cover_image'],
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'expires_at': '2026-12-13T13:00:00Z',
        'movie_number': 'SSIS-001',
        'queried_movie_number': 'SSIS-001',
        'source': <String, dynamic>{'plugin_id': 'dmm', 'display_name': 'DMM'},
        'available_fields': <String>['title', 'summary', 'cover_image'],
        'title': 'New Title',
        'summary': 'New Summary',
        'cover_image_url': '/files/images/manual_scrape_previews/a/cover.jpg',
        'plot_image_urls': <String>[],
        'actors': <Map<String, dynamic>>[],
        'tags': <String>[],
        'failed_plot_image_count': 0,
      },
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/apply',
      body: const <String, dynamic>{
        'id': 1,
        'movie_number': 'SSIS-001',
        'title': 'New Title',
        'summary': 'New Summary',
        'duration_minutes': 120,
        'is_collection': false,
        'is_subscribed': false,
        'can_play': false,
        'actors': <Map<String, dynamic>>[],
        'tags': <Map<String, dynamic>>[],
        'plot_images': <Map<String, dynamic>>[],
        'media_items': <Map<String, dynamic>>[],
        'playlists': <Map<String, dynamic>>[],
      },
    );
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path:
          '/movies/SSIS-001/manual-scrape/previews/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      statusCode: 204,
    );

    final sources = await moviesApi.getManualScrapeSources(
      movieNumber: 'SSIS-001',
    );
    expect(sources.single.pluginId, 'dmm');
    expect(sources.single.displayName, 'DMM');
    expect(sources.single.matchesMovieNumber, isTrue);

    final preview = await moviesApi.previewManualScrape(
      movieNumber: 'SSIS-001',
      pluginId: 'dmm',
      queryMovieNumber: ' SSIS-001 ',
    );
    expect(preview.previewId, 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
    expect(preview.title, 'New Title');
    expect(
      preview.coverImageUrl,
      '/files/images/manual_scrape_previews/a/cover.jpg',
    );

    final applied = await moviesApi.applyManualScrape(
      movieNumber: 'SSIS-001',
      previewId: preview.previewId,
      fields: const <MovieManualScrapeField>[
        MovieManualScrapeField.title,
        MovieManualScrapeField.summary,
      ],
    );
    expect(applied.title, 'New Title');
    expect(applied.summary, 'New Summary');

    await moviesApi.discardManualScrapePreview(
      movieNumber: 'SSIS-001',
      previewId: preview.previewId,
    );

    expect(bundle.adapter.requests[1].body, const <String, dynamic>{
      'plugin_id': 'dmm',
      'query_movie_number': 'SSIS-001',
    });
    expect(bundle.adapter.requests[2].body, const <String, dynamic>{
      'preview_id': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      'fields': <String>['title', 'summary'],
    });
    expect(bundle.adapter.requests[3].method, 'DELETE');
  });

  test(
    'getMovieMakers and getMovieSeries encode parameters and parse DTOs',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/makers',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'name': 'S1', 'movie_count': 42},
        ],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/series',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'series_id': 7, 'name': '温泉系列', 'movie_count': 8},
        ],
      );

      final makers = await moviesApi.getMovieMakers(query: ' S1 ', limit: 20);
      final series = await moviesApi.getMovieSeries(ids: const <int>[7]);
      final emptySeries = await moviesApi.getMovieSeries(ids: const <int>[]);

      expect(makers.single.name, 'S1');
      expect(makers.single.movieCount, 42);
      expect(series.single.seriesId, 7);
      expect(series.single.name, '温泉系列');
      expect(series.single.movieCount, 8);
      expect(emptySeries, isEmpty);
      expect(bundle.adapter.requests[0].uri.queryParameters, <String, String>{
        'limit': '20',
        'query': 'S1',
      });
      expect(bundle.adapter.requests[1].uri.queryParameters, <String, String>{
        'ids': '7',
      });
      expect(bundle.adapter.requests, hasLength(2));
    },
  );
}

Map<String, dynamic> _emptyMoviePage() => <String, dynamic>{
  'items': const <Map<String, dynamic>>[],
  'page': 1,
  'page_size': 20,
  'total': 0,
};
