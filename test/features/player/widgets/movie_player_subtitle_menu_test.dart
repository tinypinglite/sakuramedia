import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/providers/player_subtitle_preference_provider.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_subtitle_button.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const sampleSubtitleState = MoviePlayerSubtitleState(
    options: <MoviePlayerSubtitleOption>[
      MoviePlayerSubtitleOption(
        subtitleId: 7,
        label: 'SSNI-644-2.srt',
        resolvedUrl: 'https://example.com/subtitle-2.vtt',
      ),
      MoviePlayerSubtitleOption(
        subtitleId: 8,
        label: 'SSNI-644-1.srt',
        resolvedUrl: 'https://example.com/subtitle-1.vtt',
      ),
    ],
    selectedSubtitleId: null,
    isLoading: false,
    fetchStatus: 'ready',
    errorMessage: null,
  );

  Future<void> pumpSubtitleApp(WidgetTester tester, Widget child) async {
    await pumpWithProviders(
      tester,
      theme: sakuraThemeData,
      wrapInOkToast: false,
      home: Scaffold(body: child),
    );
    await tester.pumpAndSettle();
  }

  MoviePlayerSubtitleCoordinator buildCoordinator({
    MoviePlayerSubtitleState initialState = sampleSubtitleState,
    VoidCallback? onSearchOnlineSubtitles,
    Future<void> Function(int? subtitleId)? onSubtitleApplied,
    Future<bool> Function(double offsetSeconds)? setSubtitleDelay,
  }) {
    final coordinator = MoviePlayerSubtitleCoordinator(
      initialState: initialState,
      setSubtitleTrack: (_) async {},
      loadSubtitleText: (_) async => '1\n00:00:01,000 --> 00:00:02,000\nhi\n',
      setSubtitleDelay: setSubtitleDelay,
      onSearchOnlineSubtitles: onSearchOnlineSubtitles,
      onError: () {},
      onApplied: (subtitleId) => onSubtitleApplied?.call(subtitleId),
      enabled: true,
    );
    addTearDown(coordinator.dispose);
    return coordinator;
  }

  MoviePlayerSubtitleButton buildSubtitleButton({
    Future<void> Function(int? subtitleId)? onSubtitleSelected,
  }) {
    return MoviePlayerSubtitleButton(
      coordinator: buildCoordinator(onSubtitleApplied: onSubtitleSelected),
    );
  }

  testWidgets('桌面字幕设置在浮层内完成，滑杆、恢复默认和返回列表正常且不穿透底层', (tester) async {
    var underlayTaps = 0;
    await pumpSubtitleApp(
      tester,
      Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const Key('movie-player-subtitle-test-underlay'),
              behavior: HitTestBehavior.opaque,
              onTap: () => underlayTaps++,
              child: const ColoredBox(color: Colors.black),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 80),
              child: SizedBox(
                width: 180,
                height: 40,
                child: buildSubtitleButton(),
              ),
            ),
          ),
        ],
      ),
    );

    await tester.tap(find.text('字幕'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('字幕设置'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('movie-player-subtitle-settings')),
      findsOneWidget,
    );
    expect(find.text('SSNI-644-2.srt'), findsNothing);
    expect(
      find.byKey(const Key('movie-player-subtitle-settings-modal')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('movie-player-subtitle-settings-offset')),
      findsNothing,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('movie-player-subtitle-settings'))),
      listen: false,
    );
    await tester.drag(
      find.byKey(const Key('movie-player-subtitle-settings-scale-slider')),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(
      container.read(playerSubtitlePreferenceControllerProvider).value!.scale,
      isNot(1.0),
    );

    await tester.tap(
      find.byKey(const Key('movie-player-subtitle-settings-reset')),
    );
    await tester.pumpAndSettle();
    expect(
      container
          .read(playerSubtitlePreferenceControllerProvider)
          .value!
          .isDefault,
      isTrue,
    );
    expect(underlayTaps, 0);

    await tester.tap(
      find.byKey(const Key('movie-player-subtitle-settings-back')),
    );
    await tester.pumpAndSettle();
    expect(find.text('SSNI-644-2.srt'), findsOneWidget);
  });

  testWidgets('桌面字幕浮层打开时锁定控制条，选择或关闭/销毁后释放', (tester) async {
    var acquireCount = 0;
    var releaseCount = 0;
    int? selectedSubtitleId;

    await pumpSubtitleApp(
      tester,
      Center(
        child: SakuraDesktopVideoControlsOverlayLockScope(
          acquire: () => acquireCount++,
          release: () => releaseCount++,
          child: SizedBox(
            width: 180,
            height: 40,
            child: buildSubtitleButton(
              onSubtitleSelected: (subtitleId) async {
                selectedSubtitleId = subtitleId;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('字幕'));
    await tester.pumpAndSettle();
    expect(acquireCount, 1);
    expect(releaseCount, 0);

    await tester.tap(find.text('SSNI-644-1.srt'));
    await tester.pumpAndSettle();
    expect(selectedSubtitleId, 8);
    expect(find.byKey(const Key('movie-player-subtitle-menu')), findsNothing);
    expect(releaseCount, 1);

    await tester.tap(find.text('字幕'));
    await tester.pumpAndSettle();
    expect(acquireCount, 2);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(releaseCount, 2);

    await tester.tap(find.text('字幕'));
    await tester.pumpAndSettle();
    expect(acquireCount, 3);
    await pumpSubtitleApp(tester, const SizedBox.shrink());
    expect(releaseCount, 3);
  });

  testWidgets('移动字幕抽屉内联切换设置，返回后仍可选择字幕', (tester) async {
    final coordinator = buildCoordinator();
    int? selectedSubtitleId;

    await pumpSubtitleApp(
      tester,
      Builder(
        builder: (context) => buildMoviePlayerMobileDrawerOverlay(
          context: context,
          activeDrawer: MoviePlayerMobileDrawerType.subtitle,
          currentRate: 1,
          subtitleCoordinator: coordinator,
          onDismiss: () {},
          onRateSelected: (_) async {},
          onSubtitleSelected: (subtitleId) async {
            selectedSubtitleId = subtitleId;
          },
        ),
      ),
    );

    await tester.tap(find.text('字幕设置'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-player-subtitle-settings')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('movie-player-subtitle-settings-modal')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('movie-player-subtitle-settings-back')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('SSNI-644-2.srt'));
    await tester.pumpAndSettle();
    expect(selectedSubtitleId, 7);
  });

  testWidgets('字幕菜单可检索在线字幕；未选字幕时偏移禁用，选中后支持两档偏移、归零与恢复默认', (tester) async {
    var searchCount = 0;
    final coordinator = buildCoordinator(
      onSearchOnlineSubtitles: () => searchCount++,
    );
    await pumpSubtitleApp(
      tester,
      Builder(
        builder: (context) => buildMoviePlayerMobileDrawerOverlay(
          context: context,
          activeDrawer: MoviePlayerMobileDrawerType.subtitle,
          currentRate: 1,
          subtitleCoordinator: coordinator,
          onDismiss: () {},
          onRateSelected: (_) async {},
          onSubtitleSelected: (_) async {},
        ),
      ),
    );

    await tester.tap(find.text('搜索在线字幕'));
    await tester.tap(find.text('字幕设置'));
    await tester.pumpAndSettle();
    expect(searchCount, 1);

    await tester.tap(find.text('-0.5s'));
    await tester.pumpAndSettle();
    expect(coordinator.currentOffsetSeconds, 0.0);

    coordinator.updateState(
      const MoviePlayerSubtitleState(
        options: <MoviePlayerSubtitleOption>[
          MoviePlayerSubtitleOption(
            subtitleId: 7,
            label: 'SSNI-644-2.srt',
            resolvedUrl: 'https://example.com/subtitle-2.vtt',
          ),
        ],
        selectedSubtitleId: 7,
        isLoading: false,
        fetchStatus: 'ready',
        errorMessage: null,
      ),
      isSurfaceReady: true,
    );
    await tester.pumpAndSettle();

    for (final (label, expected) in [
      ('-0.5s', -0.5),
      ('-10s', -10.5),
      ('归零', 0.0),
      ('+10s', 10.0),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(coordinator.currentOffsetSeconds, expected);
    }
    await tester.tap(
      find.byKey(const Key('movie-player-subtitle-settings-reset')),
    );
    await tester.pumpAndSettle();
    expect(coordinator.currentOffsetSeconds, 0);
  });
}
