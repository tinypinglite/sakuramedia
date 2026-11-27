import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_range_proxy.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';

import '../../../../support/pump_with_providers.dart';
import '../../../../support/test_api_bundle.dart';
import '../../../../support/test_playlist_player.dart';

class _FakeVideoController extends Fake implements VideoController {
  _FakeVideoController(this.player, {Future<void>? firstFrame})
    : waitUntilFirstFrameRendered = firstFrame ?? Future<void>.value();

  @override
  final Player player;

  @override
  final ValueNotifier<PlatformVideoController?> notifier =
      ValueNotifier<PlatformVideoController?>(null);

  @override
  final Future<void> waitUntilFirstFrameRendered;
}

class _FakePlaybackRangeProxy implements PlaybackRangeProxy {
  final StreamController<PlaybackInterleaveSignal> _interleaveController =
      StreamController<PlaybackInterleaveSignal>.broadcast();
  String? lastCacheKey;

  @override
  Stream<PlaybackInterleaveSignal> get interleaveSignals =>
      _interleaveController.stream;

  @override
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  }) async {
    lastCacheKey = cacheKey;
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: 43210,
      path: '/v',
      queryParameters: <String, String>{'k': cacheKey},
    );
  }

  void emitInterleave({
    required PlaybackInterleaveSource source,
    int maxDistanceBytes = 3 * 1024 * 1024 * 1024,
    int spanBytes = 2 * 1024 * 1024 * 1024,
  }) {
    final key = lastCacheKey;
    if (key == null) {
      throw StateError('localUrlFor must be called before emitting interleave');
    }
    _interleaveController.add(
      PlaybackInterleaveSignal(
        cacheKey: key,
        source: source,
        maxDistanceBytes: maxDistanceBytes,
        spanBytes: spanBytes,
      ),
    );
  }

  @override
  void noteUserSeek() {}

  @override
  void release(String cacheKey) {}

  @override
  Future<void> dispose() async {
    await _interleaveController.close();
  }
}

class _TestNativePlayer extends TestPlaylistPlayer {
  bool throwOnUriAudioTrack = false;

  void emitPlaybackProgress(Duration delta) {
    final next = state.position + delta;
    state = state.copyWith(position: next);
    positionController.add(next);
  }

  void emitError(String message) {
    errorController.add(message);
  }

  void emitTracks(Tracks tracks) {
    state = state.copyWith(tracks: tracks);
    tracksController.add(tracks);
  }

  @override
  Future<void> setAudioTrack(AudioTrack track) async {
    if (track.uri && throwOnUriAudioTrack) {
      throw StateError('external audio track failed');
    }
    await super.setAudioTrack(track);
  }
}

void main() {
  void installVideoChannelMock() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const videoChannel = MethodChannel('com.alexmercerind/media_kit_video');
    messenger.setMockMethodCallHandler(videoChannel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(videoChannel, null));
  }

  Future<
    ({
      SessionStore session,
      TestApiBundle bundle,
      _TestNativePlayer native,
      _FakePlaybackRangeProxy proxy,
      MoviePlayerSurfaceController surfaceController,
    })
  >
  createHarness() async {
    installVideoChannelMock();
    final session = SessionStore.inMemory();
    await session.saveBaseUrl('https://api.example.com');
    final bundle = await createTestApiBundle(session);
    final native = _TestNativePlayer();
    final proxy = _FakePlaybackRangeProxy();
    final surfaceController = MoviePlayerSurfaceController();
    addTearDown(() async {
      surfaceController.dispose();
      await proxy.dispose();
      bundle.dispose();
      session.dispose();
    });
    return (
      session: session,
      bundle: bundle,
      native: native,
      proxy: proxy,
      surfaceController: surfaceController,
    );
  }

  Future<void> pumpPlaybackOpen(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 3));
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
  }

  group('MoviePlayerInterleaveBanner', () {
    testWidgets('告警态支持桌面单行与紧凑双行布局并触发尝试分轨与关闭回调', (tester) async {
      var trySplitCount = 0;
      var dismissCount = 0;

      await pumpWithProviders(
        tester,
        theme: buildSakuraMobileThemeData(),
        physicalSize: const Size(360, 800),
        home: Scaffold(
          body: MoviePlayerInterleaveBanner(
            interleaveMode: MoviePlayerInterleaveMode.normal,
            compact: true,
            onTrySplitAudio: () => trySplitCount += 1,
            onDismiss: () => dismissCount += 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('尝试分轨播放'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-try-split')),
      );
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-dismiss')),
      );
      await tester.pump();

      expect(trySplitCount, 1);
      expect(dismissCount, 1);
    });

    testWidgets('已开启分轨兼容态展示可关闭暗色状态条并触发恢复普通播放回调', (tester) async {
      var restoreCount = 0;
      var dismissCount = 0;

      await pumpWithProviders(
        tester,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(900, 600),
        home: Scaffold(
          body: MoviePlayerInterleaveBanner(
            interleaveMode: MoviePlayerInterleaveMode.splitAudio,
            compact: false,
            onRestoreNormal: () => restoreCount += 1,
            onDismiss: () => dismissCount += 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('当前已开启分轨兼容播放（因源交错异常）'), findsOneWidget);
      expect(
        find.byKey(const Key('movie-player-interleave-try-split')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-restore-normal')),
      );
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-dismiss')),
      );
      await tester.pump();

      expect(restoreCount, 1);
      expect(dismissCount, 1);
    });

    testWidgets('分轨失败态展示告警提示与尝试无音频播放按钮', (tester) async {
      var noAudioCount = 0;

      await pumpWithProviders(
        tester,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(900, 600),
        home: Scaffold(
          body: MoviePlayerInterleaveBanner(
            interleaveMode: MoviePlayerInterleaveMode.splitAudio,
            splitAudioFailed: true,
            compact: false,
            onTryWithoutAudio: () => noAudioCount += 1,
            onDismiss: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('分轨播放失败，可尝试无音频播放'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-try-no-audio')),
      );
      await tester.pump();

      expect(noAudioCount, 1);
    });

    testWidgets('已禁用音频态展示暗色状态条并触发恢复音频回调', (tester) async {
      var restoreCount = 0;

      await pumpWithProviders(
        tester,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(900, 600),
        home: Scaffold(
          body: MoviePlayerInterleaveBanner(
            interleaveMode: MoviePlayerInterleaveMode.audioDisabled,
            compact: false,
            onRestoreNormal: () => restoreCount += 1,
            onDismiss: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('当前已关闭音频尝试播放（因源交错异常）'), findsOneWidget);
      expect(
        find.byKey(const Key('movie-player-interleave-try-no-audio')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-restore-audio')),
      );
      await tester.pump();

      expect(restoreCount, 1);
    });
  });

  group('MoviePlayerSurface 分轨兼容与无音频降级流程', () {
    testWidgets('首帧尚未渲染时警告条仍浮在加载遮罩之上并可点击尝试分轨播放', (tester) async {
      final harness = await createHarness();
      final firstFrameCompleter = Completer<void>();

      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
            playerProviderKey: cloud115PlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(
                  player,
                  firstFrame: firstFrameCompleter.future,
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('movie-player-surface-ready-mask')),
        findsOneWidget,
      );

      harness.proxy.emitInterleave(source: PlaybackInterleaveSource.mp4Layout);
      await tester.pump();

      final buttonFinder = find.byKey(
        const Key('movie-player-interleave-try-split'),
      );
      expect(buttonFinder, findsOneWidget);

      harness.native.calls.clear();
      await tester.tap(buttonFinder);
      await tester.pump();
      await tester.pump();

      final audioNoIndex = harness.native.calls.indexOf('audio:no');
      final openIndex = harness.native.calls.indexOf('open');
      expect(audioNoIndex, greaterThanOrEqualTo(0));
      expect(openIndex, greaterThan(audioNoIndex));
      expect(find.text('当前已开启分轨兼容播放（因源交错异常）'), findsOneWidget);

      firstFrameCompleter.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(
        harness.native.calls.any(
          (call) => call.startsWith('audio:http://127.0.0.1:43210/v?') && call.contains('r=a'),
        ),
        isTrue,
      );
    });

    testWidgets('点击尝试分轨播放保留进度并挂载外挂同源音轨，且后续重发信号与切源不串台', (tester) async {
      final harness = await createHarness();

      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
            playerProviderKey: localPlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(player),
              );
            },
          ),
        ),
      );
      await pumpPlaybackOpen(tester);
      expect(
        find.byKey(const Key('movie-player-surface-ready-mask')),
        findsNothing,
      );

      harness.native.emitPlaybackProgress(const Duration(seconds: 120));
      harness.proxy.emitInterleave(
        source: PlaybackInterleaveSource.rangePattern,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      harness.native.calls.clear();
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-try-split')),
      );
      await pumpPlaybackOpen(tester);

      expect(
        find.byKey(const Key('movie-player-playback-error-overlay')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('movie-player-surface-ready-mask')),
        findsNothing,
      );
      expect(
        harness.native.calls,
        containsAllInOrder([
          'audio:no',
          'open',
          'play',
          'audio:http://127.0.0.1:43210/v?k=local%3Aapi.example.com%2Fmedia%2F1%2Fplay%2Fvideo.mp4&r=a',
          'seek:120',
        ]),
      );
      expect(find.text('当前已开启分轨兼容播放（因源交错异常）'), findsOneWidget);

      // 代理重新上报 mp4Layout 时不会把「尝试分轨播放」重新弹出来。
      harness.proxy.emitInterleave(source: PlaybackInterleaveSource.mp4Layout);
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const Key('movie-player-interleave-try-split')),
        findsNothing,
      );

      // 信息面板仍保留交错异常诊断和分轨兼容状态（先触发鼠标悬停唤醒桌面控制栏）。
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(MoviePlayerSurface)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('movie-player-info-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('movie-player-info-value-interleave')),
        findsOneWidget,
      );
      expect(find.textContaining('异常（分轨兼容）'), findsOneWidget);

      // 关闭信息侧栏后，点关闭提示条再发信号也不会复现。
      await tester.tap(
        find.byKey(const Key('movie-player-info-side-drawer-dismiss-area')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-dismiss')),
      );
      await tester.pump();
      harness.proxy.emitInterleave(source: PlaybackInterleaveSource.mp4Layout);
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const Key('movie-player-interleave-warning')),
        findsNothing,
      );

      // 切换到新媒体 URL 时，显式恢复 AudioTrack.auto() 且不残留分轨状态。
      harness.native.calls.clear();
      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/2/play/video.mp4',
            playerProviderKey: localPlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(player),
              );
            },
          ),
        ),
      );
      await pumpPlaybackOpen(tester);

      expect(harness.native.calls, containsAllInOrder(['audio:auto', 'open']));
      expect(find.text('当前已开启分轨兼容播放（因源交错异常）'), findsNothing);
    });

    testWidgets('外挂分轨音频挂载失败时提示并支持手动点击切换无音频播放', (tester) async {
      final harness = await createHarness();
      harness.native.throwOnUriAudioTrack = true;

      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
            playerProviderKey: guangyapanPlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(player),
              );
            },
          ),
        ),
      );
      await pumpPlaybackOpen(tester);

      harness.native.emitPlaybackProgress(const Duration(seconds: 90));
      harness.proxy.emitInterleave(source: PlaybackInterleaveSource.mp4Layout);
      await tester.pump();
      await tester.pump();

      await tester.tap(
        find.byKey(const Key('movie-player-interleave-try-split')),
      );
      await pumpPlaybackOpen(tester);

      expect(find.text('分轨播放失败，可尝试无音频播放'), findsOneWidget);
      expect(
        find.byKey(const Key('movie-player-interleave-try-no-audio')),
        findsOneWidget,
      );

      harness.native.calls.clear();
      await tester.tap(
        find.byKey(const Key('movie-player-interleave-try-no-audio')),
      );
      await pumpPlaybackOpen(tester);

      expect(
        harness.native.calls,
        containsAllInOrder(['audio:no', 'open', 'play', 'seek:90']),
      );
      expect(find.text('当前已关闭音频尝试播放（因源交错异常）'), findsOneWidget);
    });

    testWidgets('播放失败浮层支持分轨重播、降级无音频重播与恢复普通播放闭环', (tester) async {
      final harness = await createHarness();

      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
            playerProviderKey: cloud115PlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(player),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      harness.proxy.emitInterleave(source: PlaybackInterleaveSource.mp4Layout);
      harness.native.emitError('tcp: connection reset');
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('movie-player-playback-error-try-split')),
        findsOneWidget,
      );

      harness.native.calls.clear();
      await tester.tap(
        find.byKey(const Key('movie-player-playback-error-try-split')),
      );
      await pumpPlaybackOpen(tester);

      expect(
        harness.native.calls,
        containsAllInOrder([
          'audio:no',
          'open',
          'play',
          'audio:http://127.0.0.1:43210/v?k=cloud115%3Aapi.example.com%2Fmedia%2F1%2Fplay%2Fvideo.mp4&r=a',
        ]),
      );

      harness.native.emitError('tcp: split failed');
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('movie-player-playback-error-try-no-audio')),
        findsOneWidget,
      );

      harness.native.calls.clear();
      await tester.tap(
        find.byKey(const Key('movie-player-playback-error-try-no-audio')),
      );
      await pumpPlaybackOpen(tester);

      expect(harness.native.calls, containsAllInOrder(['audio:no', 'open']));

      harness.native.emitError('tcp: still failed');
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('movie-player-playback-error-restore-audio')),
        findsOneWidget,
      );

      harness.native.calls.clear();
      await tester.tap(
        find.byKey(const Key('movie-player-playback-error-restore-audio')),
      );
      await pumpPlaybackOpen(tester);

      expect(harness.native.calls, containsAllInOrder(['audio:auto', 'open']));
      expect(find.text('尝试分轨播放'), findsOneWidget);
    });

    testWidgets('确认纯视频无音轨时不显示尝试分轨播放按钮', (tester) async {
      final harness = await createHarness();

      await pumpWithProviders(
        tester,
        bundle: harness.bundle,
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 720),
        home: Scaffold(
          body: MoviePlayerSurface(
            movieNumber: 'ABC-001',
            resolvedUrl: 'https://api.example.com/media/1/play/video.mp4',
            playerProviderKey: cloud115PlaybackProviderKey,
            surfaceController: harness.surfaceController,
            compactControls: false,
            playbackFactory: () {
              final player = ThrottlingPlayer(
                platformPlayer: harness.native,
                playbackProxy: harness.proxy,
              );
              return (
                player: player,
                videoController: _FakeVideoController(player),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      harness.native.emitTracks(
        Tracks(
          video: [
            VideoTrack.auto(),
            VideoTrack.no(),
            const VideoTrack('1', null, null),
          ],
          audio: [AudioTrack.auto(), AudioTrack.no()],
        ),
      );
      harness.proxy.emitInterleave(
        source: PlaybackInterleaveSource.rangePattern,
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('movie-player-interleave-warning')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('movie-player-interleave-try-split')),
        findsNothing,
      );
    });
  });
}
