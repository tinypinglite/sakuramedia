import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface.dart';
import 'package:sakuramedia/theme.dart';

import '../../../../support/pump_with_providers.dart';

void main() {
  testWidgets('播放失败浮层点击重试触发回调', (tester) async {
    var retryCount = 0;

    await pumpWithProviders(
      tester,
      theme: buildSakuraMobileThemeData(),
      physicalSize: const Size(390, 844),
      home: MoviePlayerPlaybackErrorOverlay(onRetry: () => retryCount += 1),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('movie-player-playback-error-try-split')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('movie-player-playback-error-try-no-audio')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('movie-player-playback-error-restore-audio')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('movie-player-playback-error-retry')),
    );
    await tester.pump();

    expect(retryCount, 1);
  });

  testWidgets('交错异常失败浮层展示尝试分轨播放按钮并触发回调', (tester) async {
    var splitCount = 0;

    await pumpWithProviders(
      tester,
      theme: buildSakuraMobileThemeData(),
      physicalSize: const Size(390, 844),
      home: MoviePlayerPlaybackErrorOverlay(
        onRetry: () {},
        interleaveAbnormal: true,
        onRetrySplitAudio: () => splitCount += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('检测到音视频交错异常，可尝试分轨兼容播放'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('movie-player-playback-error-try-split')),
    );
    await tester.pump();

    expect(splitCount, 1);
  });

  testWidgets('分轨模式下失败浮层展示无音频与恢复普通播放按钮', (tester) async {
    var noAudioCount = 0;
    var normalCount = 0;

    await pumpWithProviders(
      tester,
      theme: buildSakuraMobileThemeData(),
      physicalSize: const Size(390, 844),
      home: MoviePlayerPlaybackErrorOverlay(
        onRetry: () {},
        interleaveAbnormal: true,
        interleaveMode: MoviePlayerInterleaveMode.splitAudio,
        onRetryWithoutAudio: () => noAudioCount += 1,
        onRetryNormal: () => normalCount += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('分轨兼容播放仍无法正常播放，可重试、尝试无音频播放或恢复普通播放'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('movie-player-playback-error-try-no-audio')),
    );
    await tester.tap(
      find.byKey(const Key('movie-player-playback-error-restore-normal')),
    );
    await tester.pump();

    expect(noAudioCount, 1);
    expect(normalCount, 1);
  });

  testWidgets('无音频模式下失败浮层展示恢复音频按钮并触发回调', (tester) async {
    var restoreCount = 0;

    await pumpWithProviders(
      tester,
      theme: buildSakuraMobileThemeData(),
      physicalSize: const Size(390, 844),
      home: MoviePlayerPlaybackErrorOverlay(
        onRetry: () {},
        interleaveAbnormal: true,
        interleaveMode: MoviePlayerInterleaveMode.audioDisabled,
        onRetryNormal: () => restoreCount += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已关闭音频仍无法播放，可重试或恢复音频重新播放'), findsOneWidget);
    expect(
      find.byKey(const Key('movie-player-playback-error-try-no-audio')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const Key('movie-player-playback-error-restore-audio')),
    );
    await tester.pump();

    expect(restoreCount, 1);
  });
}
