import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/providers/player_video_fit_preference_provider.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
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

void main() {
  late TestPlaylistPlayer nativePlayer;
  late ThrottlingPlayer player;
  late _FakeVideoController videoController;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    nativePlayer = TestPlaylistPlayer();
    player = ThrottlingPlayer(platformPlayer: nativePlayer);
    videoController = _FakeVideoController(player);
  });

  tearDown(() async {
    dismissAllToast(showAnim: false);
    videoController.notifier.dispose();
    await player.dispose();
  });

  Future<void> hoverWidget(WidgetTester tester, Finder target) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('点击顶栏画面比例图标按钮在 3 档间循环并驱动 ThemedVideoPlayer 的 Video.fit 与提示', (
    tester,
  ) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: ThemedVideoPlayer(
        videoController: videoController,
        useTouchOptimizedControls: false,
        topControls: buildMoviePlayerTopControls(
          movieNumber: 'ABC-001',
          onBackPressed: () {},
          onInfoPressed: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await hoverWidget(tester, find.byType(ThemedVideoPlayer));

    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.contain);
    expect(find.byTooltip('画面比例：适应'), findsOneWidget);
    expect(find.byIcon(Icons.fit_screen_outlined), findsOneWidget);

    await tester.tap(find.byTooltip('画面比例：适应'));
    await tester.pump();
    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.cover);
    expect(find.byTooltip('画面比例：填充'), findsOneWidget);
    expect(find.byIcon(Icons.crop_free_rounded), findsOneWidget);
    expect(find.text('画面比例：填充'), findsOneWidget);

    await tester.tap(find.byTooltip('画面比例：填充'));
    await tester.pump();
    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.fill);
    expect(find.byTooltip('画面比例：拉伸'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
    expect(find.text('画面比例：拉伸'), findsOneWidget);

    await tester.tap(find.byTooltip('画面比例：拉伸'));
    await tester.pump();
    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.contain);
    expect(find.byTooltip('画面比例：适应'), findsOneWidget);
    expect(find.text('画面比例：适应'), findsOneWidget);

    // 推进假时钟让 toast 与控制条自动隐藏计时器自然结束。
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('MoviePlayerSurface 顶栏比例按钮可实时切换 Video.fit', (tester) async {
    final bundle = await createTestApiBundle();
    final surfaceController = MoviePlayerSurfaceController();
    final surfaceNative = TestPlaylistPlayer();
    late _FakeVideoController surfaceVideoController;
    addTearDown(() async {
      surfaceController.dispose();
      surfaceVideoController.notifier.dispose();
      bundle.dispose();
    });

    await pumpWithProviders(
      tester,
      mobile: false,
      bundle: bundle,
      home: MoviePlayerSurface(
        movieNumber: 'ABC-001',
        resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
        surfaceController: surfaceController,
        compactControls: false,
        onBackPressed: () {},
        playbackFactory: () {
          final surfacePlayer = ThrottlingPlayer(platformPlayer: surfaceNative);
          surfaceVideoController = _FakeVideoController(surfacePlayer);
          return (
            player: surfacePlayer,
            videoController: surfaceVideoController,
          );
        },
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 3));
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
    await hoverWidget(tester, find.byType(MoviePlayerSurface));

    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.contain);
    await tester.tap(find.byTooltip('画面比例：适应'));
    await tester.pump();
    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.cover);
    expect(find.byTooltip('画面比例：填充'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('英文环境下顶栏画面比例按钮与提示走 ARB 英文文案', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      locale: const Locale('en'),
      home: const Center(child: MoviePlayerVideoFitButton()),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byTooltip('Aspect ratio: Fit'), findsOneWidget);

    await tester.tap(find.byTooltip('Aspect ratio: Fit'));
    await tester.pump();
    expect(find.byTooltip('Aspect ratio: Cover'), findsOneWidget);
    expect(find.text('Aspect ratio: Cover'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('buildMoviePlayerTopControls 默认装入 44x44 比例按钮且支持关闭，窄屏不溢出', (
    tester,
  ) async {
    final lock = PlayerOrientationLock();
    addTearDown(lock.dispose);

    await pumpWithProviders(
      tester,
      mobile: true,
      physicalSize: const Size(360, 640),
      home: SakuraDesktopShortcutHelpScope(
        openHelp: () {},
        child: Row(
          children: buildMoviePlayerTopControls(
            movieNumber: 'VERY-LONG-MOVIE-NUMBER-001',
            onBackPressed: () {},
            onInfoPressed: () {},
            compact: true,
            orientationLock: lock,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final infoRect = tester.getRect(find.byTooltip('播放信息'));
    final fitRect = tester.getRect(find.byTooltip('画面比例：适应'));
    final shortcutsRect = tester.getRect(find.byTooltip('快捷键 (?)'));
    expect(fitRect.size, infoRect.size);
    expect(fitRect.left, greaterThanOrEqualTo(infoRect.right));
    expect(shortcutsRect.left, greaterThanOrEqualTo(fitRect.right));
    expect((fitRect.center.dy - infoRect.center.dy).abs(), lessThan(1));
    expect(tester.takeException(), isNull);

    final excluded = buildMoviePlayerTopControls(
      movieNumber: '',
      onBackPressed: () {},
      includeVideoFitButton: false,
      includeShortcutsButton: false,
    );
    expect(
      excluded.whereType<MoviePlayerVideoFitButton>(),
      isEmpty,
      reason: 'includeVideoFitButton: false 时不应插入画面比例按钮',
    );
  });

  testWidgets('初始持久化偏好在挂载后自动同步到 Video.fit', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'player.video.fit_mode': PlayerVideoFitMode.fill.name,
    });

    await pumpWithProviders(
      tester,
      mobile: false,
      home: ThemedVideoPlayer(
        videoController: videoController,
        useTouchOptimizedControls: false,
        topControls: const <Widget>[Spacer(), MoviePlayerVideoFitButton()],
      ),
    );
    await tester.pump();
    await tester.pump();
    await hoverWidget(tester, find.byType(ThemedVideoPlayer));

    expect(tester.widget<Video>(find.byType(Video)).fit, BoxFit.fill);
    expect(find.byTooltip('画面比例：拉伸'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
  });
}
