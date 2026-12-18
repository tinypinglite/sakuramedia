import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';

const String moviePlayerUserAgent = defaultPlaybackUserAgent;

Media buildMoviePlayerMedia(
  String resolvedUrl, {
  Duration? startPosition,
  String userAgent = moviePlayerUserAgent,
  String? providerKey,
}) => Media(
  resolvedUrl,
  start: startPosition,
  extras: playbackExtrasForProvider(providerKey),
  httpHeaders: <String, String>{'User-Agent': userAgent},
);

/// 所有平台统一使用 media_kit 的 Flutter 字幕渲染层。
PlayerConfiguration buildMoviePlayerConfiguration() =>
    const PlayerConfiguration();

class MoviePlayerSurfaceController {
  final _seekController = StreamController<Duration>.broadcast();
  final _playController = StreamController<void>.broadcast();

  Stream<Duration> get seekStream => _seekController.stream;
  Stream<void> get playStream => _playController.stream;

  void seekTo(Duration position) {
    if (!_seekController.isClosed) _seekController.add(position);
  }

  void play() {
    if (!_playController.isClosed) _playController.add(null);
  }

  void dispose() {
    _seekController.close();
    _playController.close();
  }
}

typedef MoviePlayerSurfaceOpen =
    Future<void> Function(
      String resolvedUrl, {
      required Duration? startPosition,
      required bool play,
    });

typedef MoviePlayerPlaybackFactory =
    ({ThrottlingPlayer player, VideoController videoController}) Function();

Future<int?> applyMoviePlayerSubtitleSelection({
  required Future<void> Function(SubtitleTrack track) setSubtitleTrack,
  required MoviePlayerSubtitleOption? selectedOption,
  required Future<String> Function(MoviePlayerSubtitleOption option)
  loadSubtitleText,
  required VoidCallback onError,
}) async {
  try {
    if (selectedOption == null) {
      await setSubtitleTrack(SubtitleTrack.no());
      return null;
    }
    final subtitleText = await loadSubtitleText(selectedOption);
    await setSubtitleTrack(
      SubtitleTrack.data(subtitleText, title: selectedOption.title),
    );
    return selectedOption.subtitleId;
  } catch (_) {
    try {
      await setSubtitleTrack(SubtitleTrack.no());
    } catch (_) {
      // Keep the original failure as the user-visible signal.
    }
    onError();
    return null;
  }
}

Future<void> openMoviePlayerSurface({
  required MoviePlayerSurfaceOpen open,
  required Future<void> Function() play,
  required Future<void> Function(Duration position) seek,
  required Future<void> Function() waitUntilFirstFrameRendered,
  required String resolvedUrl,
  required Duration? initialPosition,
  required bool Function() shouldContinue,
  required VoidCallback markReady,
  Future<void> Function()? waitUntilSeekReady,
  Future<void> Function()? onBeforeStartupSeek,
}) async {
  final startupPosition =
      initialPosition != null && initialPosition > Duration.zero
      ? initialPosition
      : null;
  await open(
    resolvedUrl,
    startPosition: waitUntilSeekReady == null ? startupPosition : null,
    play: false,
  );
  if (!shouldContinue()) return;
  await play();
  if (!shouldContinue()) return;
  await waitUntilFirstFrameRendered();
  if (!shouldContinue()) return;
  if (waitUntilSeekReady != null) {
    await waitUntilSeekReady();
    if (!shouldContinue()) return;
  }
  if (onBeforeStartupSeek != null) {
    await onBeforeStartupSeek();
    if (!shouldContinue()) return;
  }
  if (startupPosition != null) {
    await seek(startupPosition);
    if (!shouldContinue()) return;
  }
  markReady();
}

/// 识别浏览器自动播放策略拦截错误，避免误弹全屏播放失败遮罩。
bool isWebAutoplayBlockedError(String error) {
  final normalized = error.toLowerCase();
  return normalized.contains('notallowederror') ||
      normalized.contains("didn't interact") ||
      normalized.contains('user agent or the current platform') ||
      normalized.contains('autoplay');
}

/// 查询 `/media/playback-attempts/{attemptId}` 确认播放模式（直连 / 后端代理）。
///
/// 超过 [maxAttempts] 仍未确定或请求异常时返回 `null`；若 [shouldContinue] 变为 `false` 立即中止。
Future<String?> resolvePlaybackAttemptModeLabel({
  required ApiClient apiClient,
  required String attemptId,
  required AppLocalizations l10n,
  required bool Function() shouldContinue,
  int maxAttempts = 1,
  Duration retryDelay = Duration.zero,
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (retryDelay > Duration.zero) {
      await Future<void>.delayed(retryDelay);
      if (!shouldContinue()) return null;
    }
    try {
      final response = await apiClient.get(
        '/media/playback-attempts/$attemptId',
        receiveTimeout: const Duration(seconds: 5),
      );
      if (!shouldContinue()) return null;
      final label = switch (response['mode']) {
        'direct' => l10n.widgetMoviePlayerModeDirect,
        'proxy' => l10n.widgetMoviePlayerModeProxy,
        _ => null,
      };
      if (label != null) return label;
    } catch (_) {
      return null;
    }
  }
  return null;
}
