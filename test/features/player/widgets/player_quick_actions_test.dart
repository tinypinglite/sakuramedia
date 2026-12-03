import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/player/widgets/collection_filmstrip_controller.dart';
import 'package:sakuramedia/features/player/widgets/player_quick_actions.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';

import '../../../support/test_api_bundle.dart';
import '../../../support/test_playlist_player.dart';

class _FakeVideoController extends Fake implements VideoController {
  _FakeVideoController(this.player);

  @override
  final Player player;

  @override
  final ValueNotifier<PlatformVideoController?> notifier =
      ValueNotifier<PlatformVideoController?>(null);

  @override
  final Future<void> waitUntilFirstFrameRendered = Future<void>.value();
}

const _sampleThumbnail = MovieMediaThumbnailDto(
  thumbnailId: 42,
  mediaId: 10,
  offsetSeconds: 65,
  image: MovieImageDto(id: 99, origin: '/images/thumb-42.webp'),
);

Map<String, dynamic> _mediaPointPayload() => <String, dynamic>{
  'point_id': 7,
  'media_id': 10,
  'thumbnail_id': 42,
  'offset_seconds': 65,
  'image': <String, dynamic>{'id': 100, 'origin': '/images/point-7.webp'},
  'created_at': '2026-12-04T00:00:00Z',
};

void main() {
  late TestApiBundle bundle;
  late TestPlaylistPlayer nativePlayer;
  late ThrottlingPlayer player;
  late _FakeVideoController videoController;
  late PlayerQuickActionController quickActions;

  setUp(() async {
    bundle = await createTestApiBundle();
    nativePlayer = TestPlaylistPlayer();
    player = ThrottlingPlayer(platformPlayer: nativePlayer);
    videoController = _FakeVideoController(player);
    quickActions = PlayerQuickActionController();
    await player.open(
      Playlist([
        Media(
          'https://api.example.com/media/10/play.mp4',
          start: const Duration(seconds: 65),
        ),
      ]),
      play: true,
    );
    nativePlayer.reportDuration(const Duration(minutes: 10));
    nativePlayer.calls.clear();
  });

  tearDown(() async {
    quickActions.dispose();
    videoController.notifier.dispose();
    await player.dispose();
    bundle.dispose();
  });

  Future<({GoRouter router, ProviderContainer container})> pumpDesktopHarness(
    WidgetTester tester, {
    required bool imageSearchEnabled,
    MovieMediaThumbnailDto? thumbnail = _sampleThumbnail,
    String? currentMovieNumber = 'ABC-001',
    List<String>? navigatedLocations,
    List<Object?>? navigatedExtras,
  }) async {
    final locations = navigatedLocations ?? <String>[];
    final extras = navigatedExtras ?? <Object?>[];
    final router = GoRouter(
      initialLocation: '/player',
      routes: <RouteBase>[
        GoRoute(
          path: '/player',
          builder: (context, _) => Consumer(
            builder: (context, ref, _) {
              final searchEnabled = ref.watch(imageSearchEnabledProvider);
              void addMoment() {
                quickActions.addCurrentMoment(
                  context: context,
                  ref: ref,
                  resolveThumbnail: () => thumbnail,
                );
              }

              void searchFrame() {
                quickActions.searchCurrentFrame(
                  context: context,
                  ref: ref,
                  resolvePlayer: () => player,
                  resolveFallbackThumbnail: () => thumbnail,
                  routePath: desktopImageSearchPath,
                  resolveFallbackPath: () =>
                      '/desktop/movies/ABC-001/player?positionSeconds=65',
                  resolveFileNamePrefix: () => 'movie_player_ABC-001_65s',
                  resolveCurrentMovieNumber: () => currentMovieNumber,
                );
              }

              final onSearch = searchEnabled ? searchFrame : null;
              return Scaffold(
                body: MaterialDesktopVideoControlsTheme(
                  normal: MaterialDesktopVideoControlsThemeData(
                    visibleOnMount: true,
                    bottomButtonBar: <Widget>[
                      const Spacer(),
                      ...buildDesktopPlayerQuickActionButtons(
                        controller: quickActions,
                        onAddMoment: addMoment,
                        onSearchFrame: onSearch,
                      ),
                    ],
                  ),
                  fullscreen: const MaterialDesktopVideoControlsThemeData(),
                  child: SakuraDesktopVideoControlsExtraShortcutsScope(
                    shortcuts: buildPlayerQuickActionShortcuts(
                      onAddMoment: addMoment,
                      onSearchFrame: onSearch,
                    ),
                    child: Video(
                      controller: videoController,
                      controls: (state) =>
                          SakuraDesktopVideoControls(state: state),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        GoRoute(
          path: desktopImageSearchPath,
          builder: (_, state) {
            locations.add(state.uri.toString());
            extras.add(state.extra);
            return const Scaffold(body: Text('image-search-page'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...bundle.riverpodOverrides(),
          imageSearchEnabledProvider.overrideWithValue(imageSearchEnabled),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: buildSakuraDesktopThemeData(),
          locale: const Locale('zh'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          builder: (context, child) =>
              OKToast(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
      listen: false,
    );
    return (router: router, container: container);
  }

  testWidgets('桌面端按 B 幂等添加时刻：201 提示已添加、200 提示已存在且不暂停播放', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/media-points',
      statusCode: 201,
      body: _mediaPointPayload(),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/media-points',
      statusCode: 200,
      body: _mediaPointPayload(),
    );

    await pumpDesktopHarness(tester, imageSearchEnabled: true);

    expect(find.byTooltip('添加时刻 (B)'), findsOneWidget);
    expect(find.byTooltip('搜索当前画面 (S)'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('已添加时刻 01:05'), findsOneWidget);
    expect(nativePlayer.calls, isNot(contains('pause')));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('该时刻已存在 01:05'), findsOneWidget);

    final postRequests = bundle.adapter.requests
        .where((r) => r.method == 'POST' && r.path == '/media-points')
        .toList();
    expect(postRequests, hasLength(2));
    expect(postRequests.first.body, <String, dynamic>{
      'media_id': 10,
      'thumbnail_id': 42,
    });

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('无可用缩略图时添加时刻提示不可用且不发网络请求', (tester) async {
    await pumpDesktopHarness(
      tester,
      imageSearchEnabled: false,
      thumbnail: null,
    );

    expect(find.byTooltip('添加时刻 (B)'), findsOneWidget);
    expect(find.byTooltip('搜索当前画面 (S)'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('当前暂无可用缩略图，无法添加时刻'), findsOneWidget);
    expect(bundle.adapter.requests, isEmpty);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('添加时刻请求进行中连按 B 防止重复提交', (tester) async {
    final pending = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/media-points',
      responder: (_, _) => pending.future,
    );

    await pumpDesktopHarness(tester, imageSearchEnabled: false);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump(const Duration(milliseconds: 50));

    expect(bundle.adapter.requests, hasLength(1));

    pending.complete(
      ResponseBody.fromString(
        jsonEncode(_mediaPointPayload()),
        201,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('桌面端按 S 先暂停并优先实时截帧搜图，携带 currentMovieNumber 与精确返回路径', (
    tester,
  ) async {
    final frameBytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0]);
    nativePlayer.screenshotHandler =
        ({format, includeLibassSubtitles = false}) async {
          expect(format, 'image/jpeg');
          return frameBytes;
        };
    final locations = <String>[];
    final extras = <Object?>[];

    final harness = await pumpDesktopHarness(
      tester,
      imageSearchEnabled: true,
      navigatedLocations: locations,
      navigatedExtras: extras,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();

    expect(nativePlayer.calls, <String>['pause', 'screenshot:image/jpeg']);
    expect(locations, hasLength(1));
    final uri = Uri.parse(locations.single);
    expect(uri.path, desktopImageSearchPath);
    expect(uri.queryParameters['currentMovieNumber'], 'ABC-001');
    expect(extras.single, '/desktop/movies/ABC-001/player?positionSeconds=65');

    final draft = harness.container
        .read(imageSearchDraftStoreProvider)
        .get(uri.queryParameters['draftId']);
    expect(draft, isNotNull);
    expect(draft!.bytes, frameBytes);
    expect(draft.mimeType, 'image/jpeg');
    expect(bundle.adapter.requests, isEmpty);
  });

  testWidgets('实时截帧失败时自动降级到当前缩略图搜图', (tester) async {
    nativePlayer.screenshotHandler =
        ({format, includeLibassSubtitles = false}) async {
          throw StateError('hwdec readback failed');
        };
    final thumbBytes = Uint8List.fromList(<int>[0x52, 0x49, 0x46, 0x46]);
    bundle.adapter.enqueueBytes(
      method: 'GET',
      path: '/images/thumb-42.webp',
      body: thumbBytes,
    );
    final locations = <String>[];

    final harness = await pumpDesktopHarness(
      tester,
      imageSearchEnabled: true,
      navigatedLocations: locations,
    );

    await tester.tap(find.byTooltip('搜索当前画面 (S)'));
    await tester.pumpAndSettle();

    expect(locations, hasLength(1));
    final uri = Uri.parse(locations.single);
    final draft = harness.container
        .read(imageSearchDraftStoreProvider)
        .get(uri.queryParameters['draftId']);
    expect(draft!.bytes, thumbBytes);
    expect(draft.mimeType, 'image/webp');
  });

  testWidgets('实时截帧返回空且无可用缩略图时弹错并不跳转', (tester) async {
    nativePlayer.screenshotHandler =
        ({format, includeLibassSubtitles = false}) async => null;
    final locations = <String>[];

    await pumpDesktopHarness(
      tester,
      imageSearchEnabled: true,
      thumbnail: null,
      navigatedLocations: locations,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('未能获取当前画面，请稍后重试'), findsOneWidget);
    expect(locations, isEmpty);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('关闭图搜能力时隐藏搜图按钮且按 S 不触发截帧', (tester) async {
    await pumpDesktopHarness(tester, imageSearchEnabled: false);

    expect(find.byTooltip('搜索当前画面 (S)'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    expect(nativePlayer.calls, isEmpty);
  });

  testWidgets('移动端右侧悬浮快捷按钮随控制栏展示并可点，点击空白区透传给控制层且不误触', (tester) async {
    var addCount = 0;
    var searchCount = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildSakuraMobileThemeData(),
          locale: const Locale('zh'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: MaterialVideoControlsTheme(
              normal: MaterialVideoControlsThemeData(
                visibleOnMount: true,
                primaryButtonBar: buildMobilePlayerPrimaryButtonBar(
                  controller: quickActions,
                  onAddMoment: () => addCount++,
                  onSearchFrame: () => searchCount++,
                ),
              ),
              fullscreen: const MaterialVideoControlsThemeData(),
              child: Video(
                controller: videoController,
                controls: (state) => MaterialVideoControls(state),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('添加时刻'), findsOneWidget);
    expect(find.byTooltip('搜索当前画面'), findsOneWidget);

    await tester.tap(find.byTooltip('添加时刻'));
    await tester.tap(find.byTooltip('搜索当前画面'));
    await tester.pump();
    expect(addCount, 1);
    expect(searchCount, 1);

    // 点击左侧空白区：不误触右侧按钮，并正常触发控制层隐藏
    await tester.tapAt(const Offset(40, 200));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(addCount, 1);
    expect(searchCount, 1);
    expect(find.byTooltip('添加时刻'), findsNothing);
  });

  test(
    'CollectionFilmstripController.currentThumbnail 在播放早于首帧时回落当前集首帧',
    () async {
      final filmstrip = CollectionFilmstripController(
        episodeCount: 1,
        frameLoader: (_) async => const [
          (
            offsetSeconds: 10,
            image: MovieImageDto(id: 1, origin: '/images/ep0-10.webp'),
            mediaId: 10,
            thumbnailId: 101,
            width: 320,
            height: 180,
          ),
          (
            offsetSeconds: 30,
            image: MovieImageDto(id: 2, origin: '/images/ep0-30.webp'),
            mediaId: 10,
            thumbnailId: 102,
            width: 320,
            height: 180,
          ),
        ],
      );
      addTearDown(filmstrip.dispose);

      await filmstrip.start();
      filmstrip.updatePosition(0, 3);
      expect(filmstrip.activeIndex.value, isNull);
      expect(filmstrip.currentThumbnail?.thumbnailId, 101);

      filmstrip.updatePosition(0, 35);
      expect(filmstrip.currentThumbnail?.thumbnailId, 102);
    },
  );
}
