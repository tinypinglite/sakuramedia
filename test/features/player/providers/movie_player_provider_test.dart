import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';

class _FakeApiClient extends Fake implements ApiClient {
  _FakeApiClient(this.onGetText);

  final Future<String> Function(String url, bool auth) onGetText;

  @override
  Future<String> getText(
    String pathOrUrl, {
    bool requiresAuth = true,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) => onGetText(pathOrUrl, requiresAuth);
}

class _FakeMoviesApi extends Fake implements MoviesApi {
  _FakeMoviesApi({required this.detail, required this.subtitles});

  final Future<MovieDetailDto> Function() detail;
  final Future<MovieSubtitleListDto> Function() subtitles;

  @override
  Future<MovieDetailDto> getMovieDetail({required String movieNumber}) =>
      detail();

  @override
  Future<MovieSubtitleListDto> getMovieSubtitles({
    required String movieNumber,
  }) => subtitles();
}

class _FakeMediaApi extends Fake implements MediaApi {
  _FakeMediaApi({required this.thumbnails, required this.progress});

  final Future<List<MovieMediaThumbnailDto>> Function(int mediaId) thumbnails;
  final Future<MovieMediaProgressDto> Function(int mediaId, int positionSeconds)
  progress;

  @override
  Future<List<MovieMediaThumbnailDto>> getMediaThumbnails({
    required int mediaId,
  }) => thumbnails(mediaId);

  @override
  Future<MovieMediaProgressDto> updateMediaProgress({
    required int mediaId,
    required int positionSeconds,
  }) => progress(mediaId, positionSeconds);
}

typedef _PlayerHarness = ({
  ProviderContainer container,
  MoviePlayerScope scope,
  MoviePlayer notifier,
  MoviePlayerState Function() read,
  List<Map<String, Object?>> progressReports,
  List<int> thumbnailRequests,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MovieMediaItemDto mediaItem({
    int mediaId = 100,
    String playUrl = '/files/media/movies/ABC-001/video.mp4',
    String fileName = 'ABC-001.mp4',
    MovieMediaProgressDto? progress = const MovieMediaProgressDto(
      lastPositionSeconds: 12,
      lastWatchedAt: null,
    ),
    List<MovieMediaPointDto> points = const <MovieMediaPointDto>[],
  }) => MovieMediaItemDto(
    mediaId: mediaId,
    libraryId: 1,
    providerKey: 'filesystem',
    playUrl: playUrl,
    fileName: fileName,
    resolution: '1920x1080',
    fileSizeBytes: 1024,
    durationSeconds: 7200,
    valid: true,
    progress: progress,
    points: points,
  );

  MovieDetailDto buildMovieDetail({List<MovieMediaItemDto>? mediaItems}) =>
      MovieDetailDto(
        movieNumber: 'ABC-001',
        title: 'Movie 1',
        seriesName: '',
        makerName: '',
        directorName: '',
        coverImage: null,
        releaseDate: DateTime.parse('2026-03-08'),
        durationMinutes: 120,
        interactionStats: const <String, num>{'score': 4.5},
        statsSource: 'legacy:host',
        heat: 18,
        isCollection: false,
        isSubscribed: true,
        canPlay: true,
        summary: '',
        thinCoverImage: null,
        plotImages: const <MovieImageDto>[],
        actors: const <MovieActorDto>[],
        tags: const <MovieTagDto>[],
        playlists: const <MoviePlaylistSummaryDto>[],
        mediaItems: mediaItems ?? <MovieMediaItemDto>[mediaItem()],
      );

  List<MovieMediaThumbnailDto> buildThumbnails() => const [
    MovieMediaThumbnailDto(
      thumbnailId: 1,
      mediaId: 100,
      offsetSeconds: 10,
      image: MovieImageDto(id: 10, origin: 'thumb-10.webp'),
    ),
    MovieMediaThumbnailDto(
      thumbnailId: 2,
      mediaId: 100,
      offsetSeconds: 20,
      image: MovieImageDto(id: 11, origin: 'thumb-20.webp'),
    ),
    MovieMediaThumbnailDto(
      thumbnailId: 3,
      mediaId: 100,
      offsetSeconds: 35,
      image: MovieImageDto(id: 12, origin: 'thumb-35.webp'),
    ),
  ];

  MovieSubtitleListDto buildSubtitleList() => MovieSubtitleListDto(
    movieNumber: 'ABC-001',
    fetchStatus: 'succeeded',
    lastAttemptedAt: DateTime.parse('2026-04-10T09:00:00'),
    lastSucceededAt: DateTime.parse('2026-04-10T09:01:00'),
    lastError: null,
    items: const [
      MovieSubtitleItemDto(
        subtitleId: 501,
        fileName: 'ABC-001.zh.srt',
        createdAt: null,
        url: '/files/subtitles/501?expires=1700000900&signature=subtitle',
      ),
    ],
  );

  Future<_PlayerHarness> buildLoaded({
    int? initialMediaId,
    int? initialPositionSeconds,
    Duration? startupPosition,
    List<MovieMediaItemDto>? mediaItems,
    bool failThumbnails = false,
    bool failSubtitles = false,
    ApiClient? apiClient,
  }) async {
    final progressReports = <Map<String, Object?>>[];
    final thumbnailRequests = <int>[];
    final scope = MoviePlayerScope(
      movieNumber: 'ABC-001',
      baseUrl: 'https://api.example.com',
      initialMediaId: initialMediaId,
      initialPositionSeconds: initialPositionSeconds,
    );
    final container = ProviderContainer(
      overrides: [
        if (apiClient != null) apiClientProvider.overrideWithValue(apiClient),
        moviesApiProvider.overrideWithValue(
          _FakeMoviesApi(
            detail: () async => buildMovieDetail(mediaItems: mediaItems),
            subtitles: () async {
              if (failSubtitles) throw Exception('subtitle boom');
              return buildSubtitleList();
            },
          ),
        ),
        mediaApiProvider.overrideWithValue(
          _FakeMediaApi(
            thumbnails: (mediaId) async {
              thumbnailRequests.add(mediaId);
              if (failThumbnails) throw Exception('boom');
              return buildThumbnails();
            },
            progress: (mediaId, positionSeconds) async {
              progressReports.add({
                'mediaId': mediaId,
                'positionSeconds': positionSeconds,
              });
              return MovieMediaProgressDto(
                lastPositionSeconds: positionSeconds,
                lastWatchedAt: DateTime.parse('2026-03-12T10:20:00Z'),
              );
            },
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(
      moviePlayerProvider(scope),
      (_, __) {},
      fireImmediately: true,
    );
    final notifier = container.read(moviePlayerProvider(scope).notifier);
    await notifier.load(startupPosition: startupPosition);
    return (
      container: container,
      scope: scope,
      notifier: notifier,
      read: () => container.read(moviePlayerProvider(scope)),
      progressReports: progressReports,
      thumbnailRequests: thumbnailRequests,
    );
  }

  test(
    'load keeps signed play URL, loads thumbnails and resolves subtitles disabled by default',
    () async {
      final p = await buildLoaded();
      final state = p.read();

      expect(state.selectedMedia?.mediaId, 100);
      expect(
        state.selectedMedia?.playUrl,
        '/files/media/movies/ABC-001/video.mp4',
      );
      expect(state.thumbnails, hasLength(3));
      expect(p.thumbnailRequests, <int>[100]);
      expect(p.notifier.currentPlaybackSeconds, 0);
      expect(p.notifier.activeThumbnailIndexListenable.value, 0);
      expect(state.subtitleState.fetchStatus, 'succeeded');
      expect(state.selectedSubtitleId, isNull);
      expect(
        state.subtitleState.options.single.resolvedUrl,
        'https://api.example.com/files/subtitles/501?expires=1700000900&signature=subtitle',
      );
    },
  );

  test(
    'load falls back to first playable media when initial media is invalid',
    () async {
      final p = await buildLoaded(
        initialMediaId: 999,
        mediaItems: [
          mediaItem(
            mediaId: 90,
            playUrl: '',
            fileName: 'missing.mp4',
            progress: null,
          ),
          mediaItem(mediaId: 100, progress: null),
        ],
      );

      expect(p.read().selectedMedia?.mediaId, 100);
    },
  );

  test(
    'thumbnail and subtitle failures do not block resolved playback URL',
    () async {
      final thumbFailed = await buildLoaded(failThumbnails: true);
      expect(
        thumbFailed.read().resolvedPlayUrl(thumbFailed.scope.baseUrl),
        'https://api.example.com/files/media/movies/ABC-001/video.mp4',
      );
      expect(thumbFailed.read().thumbnailErrorMessage, isNotNull);
      expect(thumbFailed.read().thumbnails, isEmpty);

      final subFailed = await buildLoaded(failSubtitles: true);
      expect(
        subFailed.read().resolvedPlayUrl(subFailed.scope.baseUrl),
        'https://api.example.com/files/media/movies/ABC-001/video.mp4',
      );
      expect(subFailed.read().subtitleState.fetchStatus, 'failed');
      expect(subFailed.read().subtitleState.errorMessage, '请稍后重试。');
      expect(subFailed.read().subtitleState.options, isEmpty);
    },
  );

  test(
    'subtitle selection rejects unknown ids and survives subtitle reload',
    () async {
      final p = await buildLoaded();
      p.notifier.setSelectedSubtitleId(999);
      expect(p.read().selectedSubtitleId, isNull);

      p.notifier.setSelectedSubtitleId(501);
      expect(p.read().selectedSubtitleId, 501);

      await p.notifier.loadSubtitles();
      expect(p.read().selectedSubtitleId, 501);
    },
  );

  test(
    'handlePlaybackPosition updates active thumbnail index without noisy provider notifications',
    () async {
      final p = await buildLoaded();
      var stateNotifications = 0;
      p.container.listen(
        moviePlayerProvider(p.scope),
        (_, __) => stateNotifications++,
      );
      final activeIndexChanges = <int?>[];
      p.notifier.activeThumbnailIndexListenable.addListener(() {
        activeIndexChanges.add(p.notifier.activeThumbnailIndexListenable.value);
      });

      p.notifier.handlePlaybackPosition(const Duration(seconds: 15));
      p.notifier.handlePlaybackPosition(const Duration(seconds: 15));
      p.notifier.handlePlaybackPosition(const Duration(seconds: 19));
      p.notifier.handlePlaybackPosition(const Duration(seconds: 20));
      p.notifier.handlePlaybackPosition(const Duration(seconds: 34));
      p.notifier.handlePlaybackPosition(const Duration(seconds: 35));

      expect(p.notifier.currentPlaybackSeconds, 35);
      expect(p.notifier.activeThumbnailIndexListenable.value, 2);
      expect(activeIndexChanges, <int?>[1, 2]);
      expect(stateNotifications, 0);
    },
  );

  test(
    'stored progress prompts resume while explicit entry or retry position bypasses it',
    () async {
      final prompted = await buildLoaded();
      expect(prompted.read().startupPlaybackPosition, isNull);
      expect(
        prompted.read().resumePlaybackPosition,
        const Duration(seconds: 12),
      );
      expect(prompted.read().isResumeDecisionPending, isTrue);
      prompted.notifier.handlePlaybackPosition(const Duration(seconds: 35));
      expect(
        prompted.read().resumePlaybackPosition,
        const Duration(seconds: 12),
      );

      final explicit = await buildLoaded(initialPositionSeconds: 90);
      expect(
        explicit.read().startupPlaybackPosition,
        const Duration(seconds: 90),
      );
      expect(explicit.read().resumePlaybackPosition, isNull);
      expect(explicit.read().isResumeDecisionPending, isFalse);

      final retried = await buildLoaded(
        initialPositionSeconds: 90,
        startupPosition: const Duration(seconds: 245),
      );
      expect(
        retried.read().startupPlaybackPosition,
        const Duration(seconds: 245),
      );
      expect(retried.read().resumePlaybackPosition, isNull);
      expect(retried.notifier.currentPlaybackSeconds, 245);
    },
  );

  test(
    'flushPlaybackProgress waits for resume decision and reports pending position once',
    () async {
      final p = await buildLoaded();

      p.notifier.handlePlaybackPosition(const Duration(seconds: 42));
      await p.notifier.flushPlaybackProgress();
      expect(p.progressReports, isEmpty);

      p.notifier.resolveResumePrompt();
      await p.notifier.flushPlaybackProgress();
      await p.notifier.flushPlaybackProgress();

      expect(p.progressReports, hasLength(1));
      expect(p.progressReports.single['positionSeconds'], 42);
    },
  );

  group('clip selection', () {
    test(
      'mode toggle releases scroll lock, restores previous lock on exit, and clears endpoints',
      () async {
        final p = await buildLoaded();
        expect(p.read().clipSelectionMode, isFalse);
        expect(p.read().isThumbnailScrollLocked, isTrue);

        p.notifier.toggleClipSelectionMode();
        expect(p.read().clipSelectionMode, isTrue);
        expect(p.read().isThumbnailScrollLocked, isFalse);

        p.notifier.handleClipSelectionTap(0);
        p.notifier.toggleClipSelectionMode();
        expect(p.read().clipSelectionMode, isFalse);
        expect(p.read().isThumbnailScrollLocked, isTrue);
        expect(p.read().clipStartIndex, isNull);
        expect(p.read().clipEndIndex, isNull);

        p.notifier.toggleThumbnailScrollLock();
        expect(p.read().isThumbnailScrollLocked, isFalse);
        p.notifier.toggleClipSelectionMode();
        p.notifier.toggleClipSelectionMode();
        expect(p.read().isThumbnailScrollLocked, isFalse);
      },
    );

    test(
      'tap cycle sets start/end duration, ignores duplicate tap, and clear resets',
      () async {
        final p = await buildLoaded();
        p.notifier.toggleClipSelectionMode();

        p.notifier.handleClipSelectionTap(0);
        p.notifier.handleClipSelectionTap(0);
        expect(p.read().clipStartIndex, 0);
        expect(p.read().clipEndIndex, isNull);
        expect(p.read().canCreateClip, isFalse);

        p.notifier.handleClipSelectionTap(2);
        expect(p.read().clipEndIndex, 2);
        expect(p.read().canCreateClip, isTrue);
        // 缩略图 offset 10 与 35 → 时长 25 秒。
        expect(p.read().clipSelectionDurationSeconds, 25);
        expect(p.read().clipStartThumbnail?.thumbnailId, 1);
        expect(p.read().clipEndThumbnail?.thumbnailId, 3);

        p.notifier.handleClipSelectionTap(1);
        expect(p.read().clipStartIndex, 1);
        expect(p.read().clipEndIndex, isNull);
        expect(p.read().canCreateClip, isFalse);

        p.notifier.handleClipSelectionTap(2);
        p.notifier.clearClipSelection();
        expect(p.read().clipStartIndex, isNull);
        expect(p.read().clipEndIndex, isNull);
      },
    );
  });

  test('在线字幕按需检索、已有在线结果时不重复请求、空结果或失败后可重试', () async {
    final requests = <(String?, bool)>[];
    var mode = 'empty';
    final p = await buildLoaded(
      apiClient: _FakeApiClient((url, auth) async {
        requests.add((Uri.parse(url).queryParameters['name'], auth));
        return switch (mode) {
          'fail' => throw Exception('network error'),
          'empty' => jsonEncode({'code': 0, 'data': []}),
          _ => jsonEncode({
            'code': 0,
            'data': [
              {
                'cid': 'CID_${requests.length}',
                'url': 'https://subtitle.example.com/${requests.length}.srt',
                'ext': 'srt',
                'name': 'ABC-001.srt',
              },
            ],
          }),
        };
      }),
    );
    MoviePlayerSubtitleState subtitles() => p.read().subtitleState;
    expect(requests, isEmpty);

    await p.notifier.searchOnlineSubtitles();
    expect(requests.single, ('ABC-001', false));
    expect(
      subtitles().onlineSearchStatus,
      MoviePlayerOnlineSubtitleSearchStatus.loaded,
    );
    expect(subtitles().options.map((item) => item.subtitleId), [501]);

    mode = 'fail';
    await p.notifier.searchOnlineSubtitles();
    expect(requests, hasLength(2));
    expect(
      subtitles().onlineSearchStatus,
      MoviePlayerOnlineSubtitleSearchStatus.failed,
    );

    mode = 'hit';
    await p.notifier.searchOnlineSubtitles();
    expect(requests, hasLength(3));
    expect(
      subtitles().options.map((item) => (item.subtitleId, item.isOnline)),
      [(501, false), (-1, true)],
    );

    await p.notifier.searchOnlineSubtitles();
    expect(requests, hasLength(3));
  });

  test('loadSubtitles 成功或失败都不会清空已检索的在线字幕、状态和当前选中项', () async {
    var failBackend = false;
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(
          _FakeApiClient((url, auth) async {
            return jsonEncode({
              'code': 0,
              'data': [
                {
                  'cid': 'CID_KEEP',
                  'url': 'https://subtitle.example.com/keep.srt',
                  'ext': 'srt',
                  'name': 'ABC-001.srt',
                },
              ],
            });
          }),
        ),
        moviesApiProvider.overrideWithValue(
          _FakeMoviesApi(
            detail: () async => buildMovieDetail(),
            subtitles: () async {
              if (failBackend) throw Exception('boom');
              return MovieSubtitleListDto(
                movieNumber: 'ABC-001',
                fetchStatus: 'ready',
                lastAttemptedAt: null,
                lastSucceededAt: null,
                lastError: null,
                items: [
                  MovieSubtitleItemDto(
                    subtitleId: 501,
                    fileName: 'ABC-001.zh.srt',
                    createdAt: null,
                    url: '/subtitles/501/content',
                  ),
                ],
              );
            },
          ),
        ),
        mediaApiProvider.overrideWithValue(
          _FakeMediaApi(
            thumbnails: (_) async => const [],
            progress: (_, positionSeconds) async => MovieMediaProgressDto(
              lastPositionSeconds: positionSeconds,
              lastWatchedAt: null,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    const scope = MoviePlayerScope(
      movieNumber: 'ABC-001',
      baseUrl: 'https://example.com',
    );
    final notifier = container.read(moviePlayerProvider(scope).notifier);
    await notifier.load();
    await notifier.searchOnlineSubtitles();
    notifier.setSelectedSubtitleId(-1);

    await notifier.loadSubtitles();
    var state = container.read(moviePlayerProvider(scope)).subtitleState;
    expect(state.onlineSearchStatus, MoviePlayerOnlineSubtitleSearchStatus.loaded);
    expect(state.selectedSubtitleId, -1);
    expect(state.options.map((e) => (e.subtitleId, e.isOnline)), [
      (501, false),
      (-1, true),
    ]);

    failBackend = true;
    await notifier.loadSubtitles();
    state = container.read(moviePlayerProvider(scope)).subtitleState;
    expect(state.onlineSearchStatus, MoviePlayerOnlineSubtitleSearchStatus.loaded);
    expect(state.selectedSubtitleId, -1);
    expect(state.options.map((e) => (e.subtitleId, e.isOnline)), [
      (-1, true),
    ]);
  });

  test('markedThumbnailIds 取自媒体时刻并可增删', () async {
    MovieMediaPointDto point(int thumbnailId) => MovieMediaPointDto(
      pointId: thumbnailId,
      mediaId: 100,
      thumbnailId: thumbnailId,
      offsetSeconds: 20,
      image: null,
    );
    final p = await buildLoaded(
      mediaItems: [
        mediaItem(points: [point(2), point(0)]),
      ],
    );
    expect(p.read().markedThumbnailIds, {2});

    p.notifier.setThumbnailMarked(3, marked: true);
    p.notifier.setThumbnailMarked(2, marked: false);
    expect(p.read().markedThumbnailIds, {3});
  });
}
