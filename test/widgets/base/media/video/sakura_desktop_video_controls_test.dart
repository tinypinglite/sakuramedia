import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';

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

void main() {
  late TestPlaylistPlayer nativePlayer;
  late ThrottlingPlayer player;
  late _FakeVideoController controller;

  setUp(() async {
    nativePlayer = TestPlaylistPlayer();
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
}
