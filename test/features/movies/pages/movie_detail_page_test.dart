import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_tile.dart';
import 'package:sakuramedia/features/movies/pages/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/external_player_preference_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets('merged playback waits for external player preference', (
    tester,
  ) async {
    final preferenceGate = Completer<ExternalPlayerSelection>();
    _primeSupportingRequests(bundle);
    final movie = _movieJson()
      ..['media_items'] = <Map<String, dynamic>>[
        _mediaJson(mediaId: 10, fileName: 'movie-10.mp4'),
        _mediaJson(mediaId: 11, fileName: 'movie-11.mp4'),
      ];
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001',
      body: movie,
    );
    await _pumpPage(
      tester,
      bundle,
      mobile: true,
      overrides: <Override>[
        externalPlayerPreferenceProvider.overrideWith(
          () => _GatedExternalPlayerPreference(preferenceGate),
        ),
      ],
    );

    await tester.tap(
      find.byKey(const Key('movie-detail-hero-more-actions-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-detail-hero-action-mergePlayback')),
      findsNothing,
    );

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    preferenceGate.complete(const ExternalPlayerSelection());
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('movie-detail-hero-more-actions-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-detail-hero-action-mergePlayback')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  });

  testWidgets('moments show movie-level points including orphans', (
    tester,
  ) async {
    _primeSupportingRequests(bundle);
    final movie = _movieJson()
      ..['points'] = <Map<String, dynamic>>[
        {'point_id': 1, 'media_id': 10, 'thumbnail_id': 7, 'offset_seconds': 5},
        {'point_id': 2, 'media_id': null, 'offset_seconds': 500},
      ];
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001',
      body: movie,
    );
    await _pumpPage(tester, bundle, mobile: true);

    expect(find.text('00:05'), findsOneWidget);
    expect(find.text('08:20'), findsOneWidget);
  });

  testWidgets('loading renders skeleton before detail arrives', (tester) async {
    final detailGate = Completer<ResponseBody>();
    _primeSupportingRequests(bundle);
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/movies/ABC-001',
      responder: (_, _) => detailGate.future,
    );

    await _pumpPage(tester, bundle, mobile: true);

    expect(find.byType(AppSkeletonizer), findsOneWidget);
    expect(find.byType(AppErrorState), findsNothing);

    detailGate.complete(
      ResponseBody.fromString(
        jsonEncode(_movieJson()),
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      ),
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('movie-detail-page')), findsOneWidget);
  });

  testWidgets('detail failure renders the error state and retries', (
    tester,
  ) async {
    _primeSupportingRequests(bundle);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'boom'},
    );

    await _pumpPage(tester, bundle, mobile: true);

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001',
      body: _movieJson(),
    );
    await tester.tap(find.text('重试'));
    await _pumpFrames(tester);

    expect(find.byType(AppErrorState), findsNothing);
    expect(find.byKey(const Key('movie-detail-page')), findsOneWidget);
  });

  testWidgets('refresh metadata confirms and applies returned detail', (
    tester,
  ) async {
    _primeContentRequests(bundle);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/ABC-001/metadata-refresh',
      body: _movieJson(title: 'Refreshed movie'),
    );
    await _pumpPage(tester, bundle, mobile: false);

    await tester.tap(
      find.byKey(const Key('movie-detail-hero-more-actions-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('movie-detail-hero-action-refreshMetadata')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('movie-detail-refresh-metadata-dialog')),
        matching: find.text('确认刷新'),
      ),
    );
    await _pumpFrames(tester);

    expect(
      bundle.adapter.hitCount('POST', '/movies/ABC-001/metadata-refresh'),
      1,
    );
    expect(find.text('Refreshed movie'), findsWidgets);
    await _drainToast(tester);
  });

  testWidgets(
    'translate text action triggers translation endpoint and refreshes detail',
    (tester) async {
      _primeContentRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movies/ABC-001/translate',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'title': '翻译后的标题',
          'summary': '翻译后的简介内容',
          'title_translated': true,
          'summary_translated': true,
          'summary_backfilled': false,
          'title_status': 'translated',
          'summary_status': 'translated',
          'error_message': null,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson(title: '翻译后的标题')..['summary'] = '翻译后的简介内容',
      );
      await _pumpPage(tester, bundle, mobile: false);

      await tester.tap(
        find.byKey(const Key('movie-detail-hero-more-actions-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('movie-detail-hero-action-translateText')),
      );
      await _pumpFrames(tester);

      final translateReq = bundle.adapter.requests.singleWhere(
        (req) =>
            req.method == 'POST' && req.path == '/movies/ABC-001/translate',
      );
      expect(translateReq.body, const <String, dynamic>{
        'force': true,
        'backfill_summary': true,
      });
      expect(find.text('翻译后的标题'), findsWidgets);
      expect(find.text('标题与简介已翻译'), findsOneWidget);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'blacklisted movie shows notice banner and allows unblacklisting',
    (tester) async {
      _primeBlacklistedMovie(bundle);
      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/movies/blacklist',
        statusCode: 204,
      );

      await _pumpPage(tester, bundle, mobile: false);

      expect(
        find.byKey(const Key('movie-detail-blacklisted-notice')),
        findsOneWidget,
      );
      expect(find.text('该影片已被屏蔽'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('movie-detail-unblacklist-button')),
      );
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('DELETE', '/movies/blacklist'), 1);
      expect(
        find.byKey(const Key('movie-detail-blacklisted-notice')),
        findsNothing,
      );
      await _drainToast(tester);
    },
  );

  testWidgets(
    'blacklisted movie can be subscribed directly and clears notice banner',
    (tester) async {
      _primeBlacklistedMovie(bundle);
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/ABC-001/subscription',
        statusCode: 204,
      );

      await _pumpPage(tester, bundle, mobile: true);

      expect(
        find.byKey(const Key('movie-detail-blacklisted-notice')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('movie-detail-hero-subscription-icon')),
      );
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('PUT', '/movies/ABC-001/subscription'), 1);
      expect(
        find.byKey(const Key('movie-detail-blacklisted-notice')),
        findsNothing,
      );
      await _drainToast(tester);
    },
  );

  testWidgets(
    'media delete confirmation cancels cleanly and deletes on confirm',
    (tester) async {
      _primeContentRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/media/10',
        statusCode: 204,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson()..['media_items'] = const <Map<String, dynamic>>[],
      );
      bundle.adapter.setFallbackJson(
        method: 'POST',
        path: '/view-history',
        statusCode: 204,
      );

      await _pumpPage(tester, bundle, mobile: false);

      final deleteButton = find.byKey(const Key('movie-media-delete-button'));
      await tester.ensureVisible(deleteButton);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      final confirmDialog = find.byKey(
        const Key('movie-media-delete-confirm-dialog'),
      );
      expect(confirmDialog, findsOneWidget);
      await tester.tap(
        find.descendant(of: confirmDialog, matching: find.text('取消')),
      );
      await tester.pumpAndSettle();
      expect(bundle.adapter.hitCount('DELETE', '/media/10'), 0);

      await tester.tap(deleteButton);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: confirmDialog, matching: find.text('删除')),
      );
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('DELETE', '/media/10'), 1);
      expect(deleteButton, findsNothing);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'tapping maker, director, and joined playlist chips navigates to drill-down routes',
    (tester) async {
      _primeSupportingRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson()
          ..['maker_name'] = 'Studio/One'
          ..['director_name'] = 'Director Y'
          ..['playlists'] = <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'name': '我喜欢的',
              'kind': 'favorites',
              'is_system': true,
            },
            <String, dynamic>{
              'id': 42,
              'name': '精选收藏',
              'kind': 'custom',
              'is_system': false,
            },
          ],
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        initialLocation: AppPaths.movieDetail('ABC-001'),
        routes: <RouteBase>[
          GoRoute(
            path: desktopMovieMakerPath,
            builder: (_, state) => Scaffold(
              body: Text('maker:${state.uri.queryParameters['name']}'),
            ),
          ),
          GoRoute(
            path: desktopMovieDirectorPath,
            builder: (_, state) => Scaffold(
              body: Text('director:${state.uri.queryParameters['name']}'),
            ),
          ),
          GoRoute(
            path: '$desktopMoviesPath/:movieNumber',
            builder: (_, _) => const Scaffold(
              body: MovieDetailPage(movieNumber: 'ABC-001', mobile: false),
            ),
          ),
          GoRoute(
            path: desktopFavoritesPath,
            builder: (_, _) => const Scaffold(body: Text('favorites-target')),
          ),
          GoRoute(
            path: '$desktopPlaylistsPath/:playlistId',
            builder: (_, state) => Scaffold(
              body: Text('playlist:${state.pathParameters['playlistId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        AppSurfaceRuntime.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          child: ProviderScope(
            overrides: bundle.riverpodOverrides(),
            child: AppPlatformScope(
              platform: AppPlatform.desktop,
              child: MaterialApp.router(
                theme: sakuraDesktopThemeData,
                locale: const Locale('zh'),
                localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
                routerConfig: router,
              ),
            ),
          ),
        ),
      );
      await _pumpFrames(tester);

      final makerChip = find.byKey(const Key('movie-detail-meta-maker'));
      await tester.ensureVisible(makerChip);
      await tester.tap(makerChip);
      await tester.pumpAndSettle();
      expect(find.text('maker:Studio/One'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      final directorChip = find.byKey(const Key('movie-detail-meta-director'));
      await tester.ensureVisible(directorChip);
      await tester.tap(directorChip);
      await tester.pumpAndSettle();
      expect(find.text('director:Director Y'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      final favoriteChip = find.byKey(const Key('movie-detail-playlist-1'));
      await tester.ensureVisible(favoriteChip);
      await tester.tap(favoriteChip);
      await tester.pumpAndSettle();
      expect(find.text('favorites-target'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      final customChip = find.byKey(const Key('movie-detail-playlist-42'));
      await tester.ensureVisible(customChip);
      await tester.tap(customChip);
      await tester.pumpAndSettle();
      expect(find.text('playlist:42'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping thumbnail without media shows status toast instead of inspector',
    (tester) async {
      _primeSupportingRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson()
          ..['is_subscribed'] = false
          ..['can_play'] = false
          ..['media_items'] = const <Map<String, dynamic>>[],
      );
      await _pumpPage(tester, bundle, mobile: false);

      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pump();
      expect(find.byType(MovieDetailInspectorPanel), findsNothing);
      expect(find.text('暂无媒体资源，订阅或下载入库后才会生成缩略图'), findsOneWidget);
      await _drainToast(tester);

      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/ABC-001/subscription',
        statusCode: 204,
      );
      await tester.tap(
        find.byKey(const Key('movie-detail-hero-subscription-icon')),
      );
      await _pumpFrames(tester);
      await _drainToast(tester);

      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pump();
      expect(find.byType(MovieDetailInspectorPanel), findsNothing);
      expect(find.text('已订阅但暂无媒体资源，下载入库后才会生成缩略图'), findsOneWidget);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'tapping thumbnail on blacklisted movie without media shows blacklisted toast',
    (tester) async {
      _primeBlacklistedMovie(bundle);
      await _pumpPage(tester, bundle, mobile: true);

      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pump();

      expect(find.byType(MovieDetailInspectorPanel), findsNothing);
      expect(find.text('该影片已被屏蔽，暂无媒体资源'), findsOneWidget);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'invalid media still loads historical thumbnails when present and shows invalid hint when empty',
    (tester) async {
      _primeSupportingRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: _movieJson()
          ..['can_play'] = false
          ..['media_items'] = <Map<String, dynamic>>[
            _mediaJson(mediaId: 10, fileName: 'movie-10.mp4')
              ..['valid'] = false,
          ],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/10/thumbnails',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'thumbnail_id': 1,
            'media_id': 10,
            'offset_seconds': 10,
            'image': <String, dynamic>{'id': 1, 'origin': ''},
          },
        ],
      );

      await _pumpPage(tester, bundle, mobile: false);
      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(MovieDetailInspectorPanel), findsOneWidget);
      expect(bundle.adapter.hitCount('GET', '/media/10/thumbnails'), 1);
      expect(find.byType(MovieMediaThumbnailTile), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/10/thumbnails',
        body: const <Map<String, dynamic>>[],
      );
      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pumpAndSettle();

      expect(find.text('该媒体文件已失效且暂无缩略图，无法生成'), findsOneWidget);
      expect(find.text('重新加载'), findsNothing);
      expect(find.textContaining('任务中心'), findsNothing);
    },
  );

  testWidgets(
    'subtitle section deletes non-external subtitles and keeps external_scan readonly',
    (tester) async {
      _primeContentRequests(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001/subtitles',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'subtitle_id': 11,
              'file_name': 'ABC-001-cd1.srt',
              'created_at': '2026-12-30T10:00:00Z',
              'url': '/files/subtitles/11',
              'source_kind': 'external_scan',
            },
            <String, dynamic>{
              'subtitle_id': 12,
              'file_name': 'ABC-001-plugin.srt',
              'created_at': '2026-12-30T10:01:00Z',
              'url': '/files/subtitles/12',
              'source_kind': 'plugin',
            },
          ],
        },
      );
      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/movies/ABC-001/subtitles/12',
        statusCode: 204,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001/subtitles',
        body: const <String, dynamic>{
          'movie_number': 'ABC-001',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'subtitle_id': 11,
              'file_name': 'ABC-001-cd1.srt',
              'created_at': '2026-12-30T10:00:00Z',
              'url': '/files/subtitles/11',
              'source_kind': 'external_scan',
            },
          ],
        },
      );

      await _pumpPage(tester, bundle, mobile: false);

      expect(find.text('ABC-001-cd1.srt'), findsOneWidget);
      expect(find.text('ABC-001-plugin.srt'), findsOneWidget);
      // 仅 plugin 字幕显示删除按钮，external_scan 显示只读文件夹图标。
      expect(find.byTooltip('删除字幕'), findsOneWidget);
      expect(find.byTooltip('扫描库'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('删除字幕'));
      await tester.tap(find.byTooltip('删除字幕'));
      await tester.pumpAndSettle();

      expect(find.text('确认删除字幕'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      await _drainToast(tester);

      expect(
        bundle.adapter.requests.any(
          (req) =>
              req.method == 'DELETE' &&
              req.path == '/movies/ABC-001/subtitles/12',
        ),
        isTrue,
      );
      expect(find.text('ABC-001-plugin.srt'), findsNothing);
      expect(find.text('ABC-001-cd1.srt'), findsOneWidget);
    },
  );

  testWidgets(
    'refresh metadata confirmation explains external scan local sync when movie has external_scan media',
    (tester) async {
      _primeSupportingRequests(bundle);
      final externalMovie = _movieJson()
        ..['media_items'] = <Map<String, dynamic>>[
          <String, dynamic>{
            ..._mediaJson(mediaId: 10, fileName: 'ABC-001.mp4'),
            'library_mode': 'external_scan',
          },
        ];
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABC-001',
        body: externalMovie,
      );

      await _pumpPage(tester, bundle, mobile: false);

      await tester.tap(
        find.byKey(const Key('movie-detail-hero-more-actions-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('movie-detail-hero-action-refreshMetadata')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('movie-detail-refresh-metadata-dialog')),
        findsOneWidget,
      );
      expect(find.textContaining('扫描库影片会先扫描同目录同步外挂字幕'), findsOneWidget);
    },
  );
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
  List<Override> overrides = const <Override>[],
}) async {
  await pumpWithProviders(
    tester,
    home: MovieDetailPage(movieNumber: 'ABC-001', mobile: mobile),
    bundle: bundle,
    mobile: mobile,
    overrides: overrides,
  );
  await _pumpFrames(tester);
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

void _primeContentRequests(TestApiBundle bundle) {
  _primeSupportingRequests(bundle);
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/ABC-001',
    body: _movieJson(),
  );
}

void _primeBlacklistedMovie(TestApiBundle bundle) {
  _primeSupportingRequests(bundle);
  final movie = _movieJson()
    ..['is_subscribed'] = false
    ..['is_blacklisted'] = true
    ..['can_play'] = false
    ..['media_items'] = const <Map<String, dynamic>>[];
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/ABC-001',
    body: movie,
  );
}

void _primeSupportingRequests(TestApiBundle bundle) {
  final fallbacks = <String, Object>{
    '/movies/ABC-001/similar': const <dynamic>[],
    '/movies/ABC-001/subtitles': const {'movie_number': 'ABC-001', 'items': []},
    '/movies/ABC-001/collection-status': const {
      'movie_number': 'ABC-001',
      'is_collection': false,
    },
    '/movies/ABC-001/rating': const {
      'movie_number': 'ABC-001',
      'rated': false,
      'values': [],
    },
    '/movie-rating-dimensions': const <dynamic>[],
  };
  for (final entry in fallbacks.entries) {
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: entry.key,
      body: entry.value,
    );
  }
}

Map<String, dynamic> _movieJson({String title = 'Movie 1'}) {
  return <String, dynamic>{
    'id': 5,
    'movie_number': 'ABC-001',
    'title': title,
    'release_date': '2024-01-02',
    'duration_minutes': 120,
    'is_collection': false,
    'is_subscribed': true,
    'can_play': true,
    'summary': '',
    'heat': 123,
    'stats_source': 'legacy:host',
    'interaction_stats': <String, dynamic>{'score': 4.5, 'comment_count': 3},
    'actors': const <Map<String, dynamic>>[],
    'tags': const <Map<String, dynamic>>[],
    'plot_images': const <Map<String, dynamic>>[],
    'media_items': <Map<String, dynamic>>[
      _mediaJson(mediaId: 10, fileName: 'movie-10.mp4'),
    ],
    'playlists': const <Map<String, dynamic>>[],
  };
}

Map<String, dynamic> _mediaJson({
  required int mediaId,
  required String fileName,
}) {
  return <String, dynamic>{
    'media_id': mediaId,
    'file_name': fileName,
    'file_size_bytes': 1024,
    'duration_seconds': 60,
    'play_url': 'https://cdn.example.com/$fileName',
    'valid': true,
    'library_id': 7,
    'library_name': '主媒体库',
    'points': const <Map<String, dynamic>>[],
  };
}

class _GatedExternalPlayerPreference extends ExternalPlayerPreference {
  _GatedExternalPlayerPreference(this.gate);

  final Completer<ExternalPlayerSelection> gate;

  @override
  Future<ExternalPlayerSelection> build() => gate.future;
}
