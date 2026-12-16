import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';

import '../../../../support/test_playlist_player.dart';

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

class _MutableMediaTestPlayer extends TestPlaylistPlayer {
  @override
  Future<void> pause() async {
    await super.pause();
    playingController.add(false);
  }

  @override
  Future<void> play() async {
    await super.play();
    playingController.add(true);
  }

  @override
  Future<void> setVolume(double volume) async {
    calls.add('volume:$volume');
    state = state.copyWith(volume: volume);
    volumeController.add(volume);
  }
}

Future<void> _sendQuestionShortcut(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.slash);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

void main() {
  late TestPlaylistPlayer nativePlayer;
  late ThrottlingPlayer player;
  late _FakeVideoController controller;

  setUp(() async {
    nativePlayer = _MutableMediaTestPlayer();
    player = ThrottlingPlayer(platformPlayer: nativePlayer);
    controller = _FakeVideoController(player);
    await player.open(
      Playlist([
        Media(
          'https://example.test/video.mp4',
          start: const Duration(seconds: 30),
        ),
      ]),
    );
    nativePlayer.reportDuration(const Duration(minutes: 10));
    nativePlayer.calls.clear();
  });

  tearDown(() async {
    controller.notifier.dispose();
    await player.dispose();
  });

  Widget buildVideo({
    Future<void> Function()? onEnterFullscreen,
    Future<void> Function()? onExitFullscreen,
  }) {
    return MaterialDesktopVideoControlsTheme(
      normal: const MaterialDesktopVideoControlsThemeData(
        visibleOnMount: false,
      ),
      fullscreen: const MaterialDesktopVideoControlsThemeData(
        visibleOnMount: false,
      ),
      child: Video(
        controller: controller,
        controls: (state) => SakuraDesktopVideoControls(state: state),
        onEnterFullscreen: onEnterFullscreen ?? () async {},
        onExitFullscreen: onExitFullscreen ?? () async {},
      ),
    );
  }

  testWidgets('J/L 快退快进 10 秒，I 不触发快进', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: buildVideo())));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    expect(nativePlayer.calls, <String>['seek:40']);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    expect(nativePlayer.calls, <String>['seek:40', 'seek:30']);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    await tester.pump();
    expect(nativePlayer.calls, <String>['seek:40', 'seek:30']);
  });

  testWidgets('存在 PlayerAppFullscreenScope 时按 F 切换应用内全屏而非原生全屏', (tester) async {
    var appFullscreenToggles = 0;
    var nativeFullscreenEntered = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayerAppFullscreenScope(
            isFullscreen: false,
            onToggle: () => appFullscreenToggles++,
            child: buildVideo(
              onEnterFullscreen: () async => nativeFullscreenEntered++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();

    expect(appFullscreenToggles, 1);
    expect(nativeFullscreenEntered, 0);
  });

  testWidgets('无 PlayerAppFullscreenScope 时按 F 回退 media_kit 原生全屏', (
    tester,
  ) async {
    var nativeFullscreenEntered = 0;
    var nativeFullscreenExited = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: buildVideo(
            onEnterFullscreen: () async => nativeFullscreenEntered++,
            onExitFullscreen: () async => nativeFullscreenExited++,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(nativeFullscreenEntered, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(nativeFullscreenExited, 1);
  });

  testWidgets(
    'SakuraDesktopVideoControlsExtraShortcutsScope 合并注入额外快捷键且保留默认快捷键',
    (tester) async {
      var addMomentCount = 0;
      var searchFrameCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SakuraDesktopVideoControlsExtraShortcutsScope(
              shortcuts: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.keyB): () =>
                    addMomentCount++,
                const SingleActivator(LogicalKeyboardKey.keyS): () =>
                    searchFrameCount++,
              },
              child: buildVideo(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pump();

      expect(addMomentCount, 1);
      expect(searchFrameCount, 1);
      expect(nativePlayer.calls, <String>['seek:40']);
    },
  );

  testWidgets('焦点在弹窗输入框中时按 B/S 不触发播放器快捷键', (tester) async {
    var addMomentCount = 0;
    var searchFrameCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Stack(
              children: [
                SakuraDesktopVideoControlsExtraShortcutsScope(
                  shortcuts: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.keyB): () =>
                        addMomentCount++,
                    const SingleActivator(LogicalKeyboardKey.keyS): () =>
                        searchFrameCount++,
                  },
                  child: buildVideo(),
                ),
                ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => const AlertDialog(
                        content: TextField(autofocus: true),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();

    expect(addMomentCount, 0);
    expect(searchFrameCount, 0);
  });

  testWidgets('桌面顶栏快捷键按钮与 ? 键可打开/关闭速查浮层，且按 Esc 优先关闭浮层不退出全屏', (tester) async {
    var isAppFullscreen = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildSakuraDesktopThemeData(),
        locale: const Locale('zh'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        home: Scaffold(
          body: PlayerAppFullscreenScope(
            isFullscreen: isAppFullscreen,
            onToggle: () => isAppFullscreen = !isAppFullscreen,
            child: MaterialDesktopVideoControlsTheme(
              normal: const MaterialDesktopVideoControlsThemeData(
                visibleOnMount: true,
                topButtonBar: <Widget>[Spacer(), MoviePlayerShortcutsButton()],
                bottomButtonBar: <Widget>[
                  SakuraDesktopPlayOrPauseButton(),
                  SakuraDesktopVolumeButton(),
                  Spacer(),
                  PlayerAppFullscreenButton(),
                ],
              ),
              fullscreen: const MaterialDesktopVideoControlsThemeData(),
              child: Video(
                controller: controller,
                controls: (state) => SakuraDesktopVideoControls(state: state),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('快捷键 (?)'), findsOneWidget);
    await tester.tap(find.byTooltip('快捷键 (?)'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('movie-player-shortcuts-dialog')),
      findsOneWidget,
    );
    expect(find.text('播放 / 暂停'), findsOneWidget);
    expect(find.text('快退 / 快进 2 秒'), findsOneWidget);
    expect(find.text('快退 / 快进 10 秒'), findsOneWidget);
    expect(find.text('减速 / 加速 0.25x'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-player-shortcuts-dialog')),
      findsNothing,
    );
    expect(isAppFullscreen, isTrue);

    await _sendQuestionShortcut(tester);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-player-shortcuts-dialog')),
      findsOneWidget,
    );

    await _sendQuestionShortcut(tester);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-player-shortcuts-dialog')),
      findsNothing,
    );
  });

  testWidgets('速查浮层按 extraKeyboardShortcuts 动态展示或隐藏 B/S 快捷键', (tester) async {
    Future<void> pumpWithExtra(Map<ShortcutActivator, VoidCallback>? extra) {
      final video = Video(
        controller: controller,
        controls: (state) => SakuraDesktopVideoControls(state: state),
      );
      return tester.pumpWidget(
        MaterialApp(
          theme: buildSakuraDesktopThemeData(),
          locale: const Locale('zh'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: MaterialDesktopVideoControlsTheme(
              normal: const MaterialDesktopVideoControlsThemeData(
                visibleOnMount: true,
                topButtonBar: <Widget>[Spacer(), MoviePlayerShortcutsButton()],
              ),
              fullscreen: const MaterialDesktopVideoControlsThemeData(),
              child: extra == null
                  ? video
                  : SakuraDesktopVideoControlsExtraShortcutsScope(
                      shortcuts: extra,
                      child: video,
                    ),
            ),
          ),
        ),
      );
    }

    await pumpWithExtra(null);
    await tester.pump();
    await tester.tap(find.byTooltip('快捷键 (?)'));
    await tester.pumpAndSettle();
    expect(find.text('添加时刻'), findsNothing);
    expect(find.text('搜索画面'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await pumpWithExtra(<ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyB): () {},
      const SingleActivator(LogicalKeyboardKey.keyS): () {},
    });
    await tester.pump();
    await tester.tap(find.byTooltip('快捷键 (?)'));
    await tester.pumpAndSettle();
    expect(find.text('添加时刻'), findsOneWidget);
    expect(find.text('搜索画面'), findsOneWidget);
  });

  testWidgets('移动端控制栏下 MoviePlayerShortcutsButton 自动隐去，且输入框聚焦时 ? 不弹窗', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildSakuraDesktopThemeData(),
        locale: const Locale('zh'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        home: const Scaffold(
          body: Row(
            children: <Widget>[
              MoviePlayerShortcutsButton(),
              Expanded(child: TextField(autofocus: true)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('快捷键 (?)'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildSakuraDesktopThemeData(),
        locale: const Locale('zh'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        home: Scaffold(
          body: Stack(
            children: <Widget>[buildVideo(), const TextField(autofocus: true)],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await _sendQuestionShortcut(tester);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('movie-player-shortcuts-dialog')),
      findsNothing,
    );
  });

  testWidgets('桌面播控按钮 Tooltip 随播放、静音和全屏状态实时更新', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildSakuraDesktopThemeData(),
        locale: const Locale('zh'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        home: Scaffold(
          body: PlayerAppFullscreenScope(
            isFullscreen: false,
            onToggle: () {},
            child: MaterialDesktopVideoControlsTheme(
              normal: const MaterialDesktopVideoControlsThemeData(
                visibleOnMount: true,
                bottomButtonBar: <Widget>[
                  SakuraDesktopPlayOrPauseButton(),
                  SakuraDesktopVolumeButton(),
                  Spacer(),
                  PlayerAppFullscreenButton(),
                ],
              ),
              fullscreen: const MaterialDesktopVideoControlsThemeData(),
              child: Video(
                controller: controller,
                controls: (state) => SakuraDesktopVideoControls(state: state),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('暂停 (Space)'), findsOneWidget);
    expect(find.byTooltip('静音 (M)'), findsOneWidget);
    expect(find.byTooltip('全屏 (F)'), findsOneWidget);

    await player.pause();
    await player.setVolume(0);
    await tester.pump();

    expect(find.byTooltip('播放 (Space)'), findsOneWidget);
    expect(find.byTooltip('取消静音 (M)'), findsOneWidget);
  });

  testWidgets('首次进入桌面播放器显示一次快捷键 Toast 提示，再次进入不再重复', (tester) async {
    var claimed = false;

    Widget buildHost(Key videoKey) {
      return OKToast(
        child: MaterialApp(
          theme: buildSakuraDesktopThemeData(),
          locale: const Locale('zh'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: SakuraDesktopShortcutHintScope(
              claimHint: () {
                if (claimed) return false;
                claimed = true;
                return true;
              },
              child: MaterialDesktopVideoControlsTheme(
                normal: const MaterialDesktopVideoControlsThemeData(
                  visibleOnMount: false,
                ),
                fullscreen: const MaterialDesktopVideoControlsThemeData(),
                child: Video(
                  key: videoKey,
                  controller: controller,
                  controls: (state) => SakuraDesktopVideoControls(state: state),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildHost(const ValueKey<String>('first-player')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(claimed, isTrue);
    expect(find.text('支持键盘快捷键，按 ? 查看'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.pumpWidget(buildHost(const ValueKey<String>('second-player')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('支持键盘快捷键，按 ? 查看'), findsNothing);
  });

  testWidgets('相对跳转快捷键在片头与片尾夹紧到 [0, duration]，不发出负时间', (tester) async {
    nativePlayer.select(0, const Duration(seconds: 5));
    nativePlayer.reportDuration(const Duration(seconds: 120));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: buildVideo())));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    expect(nativePlayer.calls, <String>['seek:0', 'seek:0']);

    nativePlayer.calls.clear();
    nativePlayer.select(0, const Duration(seconds: 115));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    expect(nativePlayer.calls, <String>['seek:120', 'seek:120']);
  });

  testWidgets('115 节流模式下连按 L/J 基于 pendingSeekBasePosition 连续累加并夹紧边界', (
    tester,
  ) async {
    await player.open(
      Playlist([
        Media(
          'http://127.0.0.1:1234/v?k=cloud115:shortcut-test',
          extras: playbackExtrasForProvider(cloud115PlaybackProviderKey),
          start: const Duration(seconds: 10),
        ),
      ]),
    );
    nativePlayer.reportDuration(const Duration(seconds: 120));
    nativePlayer.calls.clear();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: buildVideo())));
    await tester.pump();

    // 140ms 尾沿防抖窗内连按 3 次 L：10 -> 20 -> 30 -> 40（稳定后仅落一次 40）。
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pump();
    expect(
      nativePlayer.calls.where((call) => !call.startsWith('property:')),
      isEmpty,
    );
    expect(player.pendingSeekBasePosition, const Duration(seconds: 40));

    await tester.pump(const Duration(milliseconds: 200));
    expect(
      nativePlayer.calls.where((call) => !call.startsWith('property:')),
      <String>['seek:40'],
    );

    // 重新打开到片头 15s 后连按 3 次 J：15 -> 5 -> 0 -> 0（不负值，仅落一次 0）。
    await player.open(
      Playlist([
        Media(
          'http://127.0.0.1:1234/v?k=cloud115:shortcut-test',
          extras: playbackExtrasForProvider(cloud115PlaybackProviderKey),
          start: const Duration(seconds: 15),
        ),
      ]),
    );
    nativePlayer.reportDuration(const Duration(seconds: 120));
    nativePlayer.calls.clear();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pump();
    expect(
      nativePlayer.calls.where((call) => !call.startsWith('property:')),
      isEmpty,
    );
    expect(player.pendingSeekBasePosition, Duration.zero);

    await tester.pump(const Duration(milliseconds: 200));
    expect(
      nativePlayer.calls.where((call) => !call.startsWith('property:')),
      <String>['seek:0'],
    );
  });
}
