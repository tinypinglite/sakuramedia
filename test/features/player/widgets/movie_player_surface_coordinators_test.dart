import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface.dart';

void main() {
  group('openMoviePlayerSurface', () {
    test(
      'opens paused with requested start position, then starts playback',
      () async {
        final fake = _FakePlaybackFunctions();
        var markedReady = false;

        await openMoviePlayerSurface(
          open: fake.open,
          play: fake.play,
          seek: fake.seek,
          waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
          resolvedUrl: 'https://example.com/video.mp4',
          initialPosition: const Duration(seconds: 61),
          shouldContinue: () => true,
          markReady: () => markedReady = true,
        );

        expect(fake.operations, <String>[
          'open:https://example.com/video.mp4:start=0:01:01.000000:play=false',
          'play',
          'waitUntilFirstFrameRendered',
          'seek:0:01:01.000000',
        ]);
        expect(markedReady, isTrue);
      },
    );

    test(
      'starts playback without seek when no initial position is provided',
      () async {
        final fake = _FakePlaybackFunctions();

        await openMoviePlayerSurface(
          open: fake.open,
          play: fake.play,
          seek: fake.seek,
          waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
          resolvedUrl: 'https://example.com/video.mp4',
          initialPosition: null,
          shouldContinue: () => true,
          markReady: () {},
        );

        expect(fake.operations, <String>[
          'open:https://example.com/video.mp4:start=null:play=false',
          'play',
          'waitUntilFirstFrameRendered',
        ]);
      },
    );

    test('waits for initial seek readiness before exposing controls', () async {
      final fake = _FakePlaybackFunctions();
      var markedReady = false;

      await openMoviePlayerSurface(
        open: fake.open,
        play: fake.play,
        seek: fake.seek,
        waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
        resolvedUrl: 'https://example.com/video.mp4',
        initialPosition: null,
        shouldContinue: () => true,
        waitUntilSeekReady: () async {
          fake.operations.add('waitUntilSeekReady');
        },
        markReady: () => markedReady = true,
      );

      expect(fake.operations, <String>[
        'open:https://example.com/video.mp4:start=null:play=false',
        'play',
        'waitUntilFirstFrameRendered',
        'waitUntilSeekReady',
      ]);
      expect(markedReady, isTrue);
    });

    test('defers requested seek until remote media is seek-ready', () async {
      final fake = _FakePlaybackFunctions();

      await openMoviePlayerSurface(
        open: fake.open,
        play: fake.play,
        seek: fake.seek,
        waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
        resolvedUrl: 'https://example.com/video.mp4',
        initialPosition: const Duration(seconds: 61),
        shouldContinue: () => true,
        waitUntilSeekReady: () async {
          fake.operations.add('waitUntilSeekReady');
        },
        markReady: () {},
      );

      expect(fake.operations, <String>[
        'open:https://example.com/video.mp4:start=null:play=false',
        'play',
        'waitUntilFirstFrameRendered',
        'waitUntilSeekReady',
        'seek:0:01:01.000000',
      ]);
    });

    test(
      'stops before follow-up actions when request is no longer current',
      () async {
        final fake = _FakePlaybackFunctions();
        var shouldContinue = true;
        var markedReady = false;
        fake.onAfterOpen = () {
          shouldContinue = false;
        };

        await openMoviePlayerSurface(
          open: fake.open,
          play: fake.play,
          seek: fake.seek,
          waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
          resolvedUrl: 'https://example.com/video.mp4',
          initialPosition: const Duration(seconds: 12),
          shouldContinue: () => shouldContinue,
          markReady: () => markedReady = true,
        );

        expect(fake.operations, <String>[
          'open:https://example.com/video.mp4:start=0:00:12.000000:play=false',
        ]);
        expect(markedReady, isFalse);
      },
    );

    test(
      'stops before readiness when request becomes stale after first frame',
      () async {
        final fake = _FakePlaybackFunctions();
        var shouldContinue = true;
        var markedReady = false;
        fake.onAfterWaitUntilFirstFrameRendered = () {
          shouldContinue = false;
        };

        await openMoviePlayerSurface(
          open: fake.open,
          play: fake.play,
          seek: fake.seek,
          waitUntilFirstFrameRendered: fake.waitUntilFirstFrameRendered,
          resolvedUrl: 'https://example.com/video.mp4',
          initialPosition: const Duration(seconds: 12),
          shouldContinue: () => shouldContinue,
          markReady: () => markedReady = true,
        );

        expect(fake.operations, <String>[
          'open:https://example.com/video.mp4:start=0:00:12.000000:play=false',
          'play',
          'waitUntilFirstFrameRendered',
        ]);
        expect(markedReady, isFalse);
      },
    );
  });

  group('applyMoviePlayerSubtitleSelection', () {
    test('applies external subtitle data and returns the selected id', () async {
      final fake = _FakePlaybackFunctions();
      const subtitleText = '1\n00:00:01,000 --> 00:00:02,000\nhello\n';

      final result = await applyMoviePlayerSubtitleSelection(
        setSubtitleTrack: fake.setSubtitleTrack,
        selectedOption: const MoviePlayerSubtitleOption(
          subtitleId: 501,
          label: 'ABC-001.zh.srt',
          resolvedUrl: 'https://example.com/subtitles/501.srt',
          title: 'ABC-001.zh.srt',
        ),
        loadSubtitleText: (_) async => subtitleText,
        onError: () {},
      );

      expect(result, 501);
      expect(
        fake.operations,
        contains(
          'subtitle:$subtitleText:title=ABC-001.zh.srt:language=null:uri=false:data=true',
        ),
      );
    });

    test('disables subtitles when null is selected', () async {
      final fake = _FakePlaybackFunctions();

      final result = await applyMoviePlayerSubtitleSelection(
        setSubtitleTrack: fake.setSubtitleTrack,
        selectedOption: null,
        loadSubtitleText: (_) async => throw UnimplementedError(),
        onError: () {},
      );

      expect(result, isNull);
      expect(fake.operations, <String>[
        'subtitle:no:title=null:language=null:uri=false:data=false',
      ]);
    });

    test(
      'falls back to no subtitle and emits error when subtitle load fails',
      () async {
        final fake = _FakePlaybackFunctions()..failNextSubtitleSelection = true;
        var didError = false;

        final result = await applyMoviePlayerSubtitleSelection(
          setSubtitleTrack: fake.setSubtitleTrack,
          selectedOption: const MoviePlayerSubtitleOption(
            subtitleId: 501,
            label: 'ABC-001.zh.srt',
            resolvedUrl: 'https://example.com/subtitles/501.srt',
          ),
          loadSubtitleText: (_) async =>
              '1\n00:00:01,000 --> 00:00:02,000\nhello\n',
          onError: () => didError = true,
        );

        expect(result, isNull);
        expect(didError, isTrue);
        expect(fake.operations, <String>[
          'subtitle:1\n00:00:01,000 --> 00:00:02,000\nhello\n:title=null:language=null:uri=false:data=true',
          'subtitle:no:title=null:language=null:uri=false:data=false',
        ]);
      },
    );

    test(
      'falls back to no subtitle and emits error when subtitle text load fails',
      () async {
        final fake = _FakePlaybackFunctions();
        var didError = false;

        final result = await applyMoviePlayerSubtitleSelection(
          setSubtitleTrack: fake.setSubtitleTrack,
          selectedOption: const MoviePlayerSubtitleOption(
            subtitleId: 501,
            label: 'ABC-001.zh.srt',
            resolvedUrl: 'https://example.com/subtitles/501.srt',
          ),
          loadSubtitleText: (_) async => throw const FormatException('bad'),
          onError: () => didError = true,
        );

        expect(result, isNull);
        expect(didError, isTrue);
        expect(fake.operations, <String>[
          'subtitle:no:title=null:language=null:uri=false:data=false',
        ]);
      },
    );
  });

  group('MoviePlayerSubtitleCoordinator', () {
    test(
      'does not touch notifiers or callback if disposed mid-apply',
      () async {
        final fake = _FakePlaybackFunctions();
        final completer = Completer<String>();
        var appliedCalled = false;
        const option = MoviePlayerSubtitleOption(
          subtitleId: 501,
          label: 'ABC-001.zh.srt',
          resolvedUrl: 'https://example.com/subtitles/501.srt',
        );
        final coordinator = MoviePlayerSubtitleCoordinator(
          initialState: const MoviePlayerSubtitleState(
            options: <MoviePlayerSubtitleOption>[option],
            selectedSubtitleId: null,
            isLoading: false,
            fetchStatus: 'ready',
            errorMessage: null,
          ),
          setSubtitleTrack: fake.setSubtitleTrack,
          loadSubtitleText: (_) => completer.future,
          onError: () {},
          onApplied: (_) => appliedCalled = true,
        );

        final pending = coordinator.select(501);
        expect(coordinator.isApplyingListenable.value, isTrue);

        coordinator.dispose();
        completer.complete('1\n00:00:01,000 --> 00:00:02,000\nhello\n');
        await pending;

        expect(appliedCalled, isFalse);
      },
    );

    test('偏移取整与下发：同轨重载保留，换轨或换媒体时归零，失败回滚且连点乱序不丢步', () async {
      final fake = _FakePlaybackFunctions();
      final delays = <double>[];
      var nativeOk = true;
      MoviePlayerSubtitleState stateWith(List<int> ids, int? selectedId) =>
          MoviePlayerSubtitleState(
            options: [
              for (final id in ids)
                MoviePlayerSubtitleOption(
                  subtitleId: id,
                  label: '$id',
                  resolvedUrl: 'https://example.com/$id.srt',
                ),
            ],
            selectedSubtitleId: selectedId,
            isLoading: false,
            fetchStatus: 'ready',
            errorMessage: null,
          );
      final coordinator = MoviePlayerSubtitleCoordinator(
        initialState: stateWith([501, -1], 501),
        setSubtitleTrack: fake.setSubtitleTrack,
        loadSubtitleText: (_) async => '1\n00:00:01,000 --> 00:00:02,000\nhi\n',
        setSubtitleDelay: (value) async {
          delays.add(value);
          return nativeOk;
        },
        onError: () {},
        onApplied: (_) {},
        enabled: true,
      );
      addTearDown(coordinator.dispose);

      await coordinator.select(501);
      await coordinator.setOffsetSeconds(-10.54);
      expect(coordinator.currentOffsetSeconds, -10.5);

      // 原生下发失败时回滚到上次确认值。
      nativeOk = false;
      await coordinator.setOffsetSeconds(3);
      expect(coordinator.currentOffsetSeconds, -10.5);
      nativeOk = true;

      coordinator.resetApplied();
      coordinator.maybeApplySelected(isSurfaceReady: true);
      await Future<void>.delayed(Duration.zero);
      expect((coordinator.currentOffsetSeconds, delays.last), (-10.5, -10.5));

      await coordinator.select(-1);
      expect(coordinator.currentOffsetSeconds, 0);

      await coordinator.setOffsetSeconds(2);
      await coordinator.resetForNewMedia();
      expect(coordinator.currentOffsetSeconds, 0);
      expect(delays.last, 0);

      // 连点累加：前一次原生 IPC 尚未完成且乱序返回时，显示值不丢步也不回退。
      final pending = <Completer<bool>>[];
      final raceCoordinator = MoviePlayerSubtitleCoordinator(
        initialState: stateWith([501], 501),
        setSubtitleTrack: fake.setSubtitleTrack,
        loadSubtitleText: (_) async => '1\n00:00:01,000 --> 00:00:02,000\nhi\n',
        setSubtitleDelay: (_) {
          final completer = Completer<bool>();
          pending.add(completer);
          return completer.future;
        },
        onError: () {},
        onApplied: (_) {},
        enabled: true,
      );
      addTearDown(raceCoordinator.dispose);

      final first = raceCoordinator.adjustOffsetSeconds(0.5);
      final second = raceCoordinator.adjustOffsetSeconds(0.5);
      expect(raceCoordinator.currentOffsetSeconds, 1.0);
      expect(pending, hasLength(2));

      pending[1].complete(true);
      await second;
      expect(raceCoordinator.currentOffsetSeconds, 1.0);

      pending[0].complete(false);
      await first;
      expect(raceCoordinator.currentOffsetSeconds, 1.0);

      final failed = raceCoordinator.adjustOffsetSeconds(10);
      expect(raceCoordinator.currentOffsetSeconds, 11.0);
      pending[2].complete(false);
      await failed;
      expect(raceCoordinator.currentOffsetSeconds, 1.0);
    });
  });
}

class _FakePlaybackFunctions {
  final List<String> operations = <String>[];
  VoidCallback? onAfterOpen;
  VoidCallback? onAfterWaitUntilFirstFrameRendered;
  bool failNextSubtitleSelection = false;

  Future<void> open(
    String resolvedUrl, {
    required Duration? startPosition,
    required bool play,
  }) async {
    operations.add('open:$resolvedUrl:start=$startPosition:play=$play');
    onAfterOpen?.call();
  }

  Future<void> play() async {
    operations.add('play');
  }

  Future<void> seek(Duration position) async {
    operations.add('seek:$position');
  }

  Future<void> waitUntilFirstFrameRendered() async {
    operations.add('waitUntilFirstFrameRendered');
    onAfterWaitUntilFirstFrameRendered?.call();
  }

  Future<void> setSubtitleTrack(SubtitleTrack track) async {
    operations.add(
      'subtitle:${track.id}:title=${track.title}:language=${track.language}:uri=${track.uri}:data=${track.data}',
    );
    if (failNextSubtitleSelection && (track.uri || track.data)) {
      failNextSubtitleSelection = false;
      throw StateError('subtitle failure');
    }
  }
}
