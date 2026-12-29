import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ProviderContainer container;
  late MovieDetailInteraction notifier;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, _) => null,
    );
    container.listen(movieDetailInteractionProvider('ABC-001'), (_, _) {});
    container.listen(movieDetailProvider('ABC-001'), (_, _) {});
    notifier = container.read(
      movieDetailInteractionProvider('ABC-001').notifier,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  MovieDetailInteractionState state() =>
      container.read(movieDetailInteractionProvider('ABC-001'));

  test(
    'selection and point overrides stay local and reset falls back after media deletion',
    () {
      final detail = container.read(movieDetailProvider('ABC-001').notifier);
      final movie = _movie();
      detail.applyMovie(movie);
      notifier.selectMedia(movie.mediaItems[1]);
      notifier.applyPointsOverride(const <MovieMediaPointDto>[
        MovieMediaPointDto(
          pointId: 91,
          mediaId: 20,
          thumbnailId: 91,
          offsetSeconds: 12,
          image: null,
        ),
      ]);

      final derived = state().derive(movie);
      expect(derived.selectedMedia?.mediaId, 20);
      expect(derived.points.single.pointId, 91);
      expect(movie.points, isEmpty);

      detail.applyMovie(_movie(mediaIds: const <int>[10]));
      notifier.resetAfterRefresh(deletedMediaId: 20);
      expect(state().selectedMediaId, 10);
      expect(state().pointsOverride, isNull);
    },
  );

  test('removePoint drops a server point including an orphan', () {
    final detail = container.read(movieDetailProvider('ABC-001').notifier);
    final movie = MovieDetailDto.fromJson(
      _movieJson()
        ..['points'] = <Map<String, dynamic>>[
          {'point_id': 1, 'media_id': 10, 'offset_seconds': 5},
          {'point_id': 2, 'media_id': null, 'offset_seconds': 500},
        ],
    );
    detail.applyMovie(movie);
    expect(movie.points.last.mediaId, isNull);

    notifier.removePoint(2);

    expect(state().derive(movie).points.map((point) => point.pointId), [1]);
    expect(notifier.findCurrentPoint(2), isNull);
    expect(notifier.findCurrentPoint(1)?.mediaId, 10);
  });

  test(
    'an in-flight movie action locks favorite and blacklist writes',
    () async {
      final requestGate = Completer<void>();
      bundle.adapter.enqueueResponder(
        method: 'PUT',
        path: '/movies/ABC-001/subscription',
        responder: (_, _) async {
          await requestGate.future;
          return ResponseBody.fromBytes(const <int>[], 204);
        },
      );

      final subscribe = notifier.toggleSubscription(isSubscribed: false);
      await Future<void>.delayed(Duration.zero);
      expect(state().isActionLocked, isTrue);

      final favorite = await notifier.toggleFavorite(
        movie: _movie(),
        isFavorite: false,
      );
      final blacklist = await notifier.setBlacklisted(isBlacklisted: true);
      expect(favorite.status, MovieDetailActionResultStatus.ignored);
      expect(blacklist.status, MovieDetailActionResultStatus.ignored);

      requestGate.complete();
      await subscribe;
      expect(state().isActionLocked, isFalse);
      expect(state().derive(_movie()).isSubscribed, isTrue);
    },
  );

  test(
    'blacklist, collection and favorite actions update state and hit endpoints',
    () async {
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/blacklist',
        statusCode: 204,
      );
      expect(
        (await notifier.setBlacklisted(isBlacklisted: true)).status,
        MovieDetailActionResultStatus.success,
      );
      expect(state().derive(_movie()).isBlacklisted, isTrue);

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/movies/collection-type',
        body: const <String, dynamic>{'requested_count': 1, 'updated_count': 1},
      );
      expect(
        (await notifier.toggleCollection(isCollection: false)).status,
        MovieDetailActionResultStatus.success,
      );
      expect(state().derive(_movie()).isCollection, isTrue);

      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/playlists/7/movies/ABC-001',
        statusCode: 204,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson(),
      );
      expect(
        (await notifier.toggleFavorite(
          movie: _movie(),
          isFavorite: false,
        )).status,
        MovieDetailActionResultStatus.success,
      );
      expect(bundle.adapter.hitCount('PUT', '/playlists/7/movies/ABC-001'), 1);
      expect(bundle.adapter.hitCount('GET', '/movies/ABC-001'), 1);
    },
  );

  test(
    'refresh metadata applies returned detail while keeping media selection, and preserves detail on error',
    () async {
      final detail = container.read(movieDetailProvider('ABC-001').notifier);
      final movie = _movie();
      detail.applyMovie(movie);
      notifier.selectMedia(movie.mediaItems[1]);
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/metadata-refresh',
        body: _movieJson(title: 'Refreshed movie'),
      );

      final ok = await notifier.refreshMetadata();
      expect(ok.status, MovieDetailActionResultStatus.success);
      expect(
        container.read(movieDetailProvider('ABC-001')).movie?.title,
        'Refreshed movie',
      );
      // 刷新元数据后会重新拉取字幕列表以反映本地扫描库同级目录变化。
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001/subtitles',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'subtitle_id': 9,
              'file_name': 'ABC-001.srt',
              'created_at': '2026-12-30T10:00:00Z',
              'url': '/files/subtitles/9',
              'source_kind': 'external_scan',
            },
          ],
        },
      );
      final refreshedSubs = await container.read(
        movieSubtitlesProvider('ABC-001').future,
      );
      expect(refreshedSubs.items.map((e) => e.fileName), <String>[
        'ABC-001.srt',
      ]);
      expect(state().selectedMediaId, 20);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/metadata-refresh',
        statusCode: 502,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'movie_metadata_refresh_failed',
            'message': '刷新失败',
          },
        },
      );
      final failed = await notifier.refreshMetadata();
      expect(failed.status, MovieDetailActionResultStatus.error);
      expect(
        container.read(movieDetailProvider('ABC-001')).movie?.title,
        'Refreshed movie',
      );
      expect(state().isActionLocked, isFalse);
    },
  );

  test(
    'translateText prevents re-entry, refreshes detail on success and reports partial/full errors',
    () async {
      final detail = container.read(movieDetailProvider('ABC-001').notifier);
      detail.applyMovie(_movie());

      final gate = Completer<void>();
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/movies/ABC-001/translate',
        responder: (_, _) async {
          await gate.future;
          return ResponseBody.fromString(
            '{"movie_number":"ABC-001","title":"译文标题","summary":"译文简介",'
            '"title_translated":true,"summary_translated":true,'
            '"summary_backfilled":false,"title_status":"translated",'
            '"summary_status":"translated","error_message":null}',
            200,
            headers: const <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson(title: '译文标题')..['summary'] = '译文简介',
      );

      final firstCall = notifier.translateText();
      await Future<void>.delayed(Duration.zero);
      expect(state().isActionLocked, isTrue);

      final concurrentCall = await notifier.translateText();
      expect(concurrentCall.status, MovieDetailActionResultStatus.ignored);

      gate.complete();
      final ok = await firstCall;
      expect(ok.status, MovieDetailActionResultStatus.success);
      expect(
        container.read(movieDetailProvider('ABC-001')).movie?.title,
        '译文标题',
      );
      expect(
        container.read(movieDetailProvider('ABC-001')).movie?.summary,
        '译文简介',
      );
      expect(state().isActionLocked, isFalse);

      // 部分失败：标题已译但简介失败，刷新详情并返回 warning。
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/translate',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'title': '新标题',
          'summary': '',
          'title_translated': true,
          'summary_translated': false,
          'summary_backfilled': false,
          'title_status': 'translated',
          'summary_status': 'failed',
          'error_message': 'rate limited',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson(title: '新标题'),
      );
      final partial = await notifier.translateText();
      expect(partial.status, MovieDetailActionResultStatus.warning);
      expect(partial.message, contains('rate limited'));
      expect(
        container.read(movieDetailProvider('ABC-001')).movie?.title,
        '新标题',
      );

      // 完全失败：不重拉详情并返回 error。
      final detailHitsBefore = bundle.adapter.hitCount(
        'GET',
        '/movies/ABC-001',
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/translate',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'title': '新标题',
          'summary': '',
          'title_translated': false,
          'summary_translated': false,
          'summary_backfilled': false,
          'title_status': 'failed',
          'summary_status': 'failed',
          'error_message': 'upstream timeout',
        },
      );
      final failed = await notifier.translateText();
      expect(failed.status, MovieDetailActionResultStatus.error);
      expect(failed.message, contains('upstream timeout'));
      expect(
        bundle.adapter.hitCount('GET', '/movies/ABC-001'),
        detailHitsBefore,
      );
    },
  );

  test(
    'subscribing clears local blacklist state and syncs blacklist events',
    () async {
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/ABC-001/subscription',
        statusCode: 204,
      );
      final blacklistedMovie = _movie(isSubscribed: false, isBlacklisted: true);

      final result = await notifier.toggleSubscription(isSubscribed: false);
      expect(result.status, MovieSubscriptionToggleStatus.subscribed);
      final derived = state().derive(blacklistedMovie);
      expect(derived.isSubscribed, isTrue);
      expect(derived.isBlacklisted, isFalse);

      final events = container.read(movieBlacklistEventsProvider.notifier);
      events.reportChange(movieNumber: 'ABC-001', isBlacklisted: true);
      expect(state().derive(blacklistedMovie).isBlacklisted, isTrue);

      events.reportChange(movieNumber: 'ABC-001', isBlacklisted: false);
      expect(state().derive(blacklistedMovie).isBlacklisted, isFalse);
    },
  );
}

MovieDetailDto _movie({
  List<int> mediaIds = const <int>[10, 20],
  bool isSubscribed = true,
  bool isBlacklisted = false,
}) => MovieDetailDto.fromJson(
  _movieJson(
    mediaIds: mediaIds,
    isSubscribed: isSubscribed,
    isBlacklisted: isBlacklisted,
  ),
);

Map<String, dynamic> _movieJson({
  List<int> mediaIds = const <int>[10, 20],
  String title = 'Movie 1',
  bool isSubscribed = true,
  bool isBlacklisted = false,
}) => <String, dynamic>{
  'id': 5,
  'movie_number': 'ABC-001',
  'title': title,
  'release_date': '2024-01-02',
  'duration_minutes': 120,
  'is_collection': false,
  'is_subscribed': isSubscribed,
  'is_blacklisted': isBlacklisted,
  'can_play': true,
  'summary': '',
  'actors': const <Map<String, dynamic>>[],
  'tags': const <Map<String, dynamic>>[],
  'plot_images': const <Map<String, dynamic>>[],
  'media_items': <Map<String, dynamic>>[
    for (final id in mediaIds)
      <String, dynamic>{
        'media_id': id,
        'file_name': 'movie-$id.mp4',
        'file_size_bytes': 1024,
        'duration_seconds': 60,
        'play_url': 'https://cdn.example.com/movie-$id.mp4',
        'valid': true,
        'points': const <Map<String, dynamic>>[],
      },
  ],
  'playlists': const <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 7,
      'name': 'Favorites',
      'kind': 'favorites',
      'is_system': true,
    },
  ],
  'favorite_playlist_id': 7,
};
