import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';

/// 交错异常分轨兼容与无音频降级状态协调器。
class MoviePlayerInterleaveCoordinator extends ChangeNotifier {
  PlaybackInterleaveSignal? _signal;
  bool _bannerDismissed = false;
  MoviePlayerInterleaveMode _mode = MoviePlayerInterleaveMode.normal;
  bool _splitAudioFailed = false;
  Tracks _tracks = const Tracks();

  PlaybackInterleaveSignal? get signal => _signal;
  MoviePlayerInterleaveMode get mode => _mode;
  bool get splitAudioFailed => _splitAudioFailed;

  bool get hasConfirmedNoAudioTrack {
    final hasVideoTrack = _tracks.video.any(
      (track) => track.id != 'auto' && track.id != 'no',
    );
    if (!hasVideoTrack) return false;
    return !_tracks.audio.any(
      (track) => track.id != 'auto' && track.id != 'no',
    );
  }

  bool shouldShowBanner({
    required bool hasPlaybackError,
    required bool overlaysOpen,
  }) {
    if (hasPlaybackError || _bannerDismissed || overlaysOpen) {
      return false;
    }
    return _mode != MoviePlayerInterleaveMode.normal || _signal != null;
  }

  void resetForNewMedia() {
    _signal = null;
    _bannerDismissed = false;
    _mode = MoviePlayerInterleaveMode.normal;
    _splitAudioFailed = false;
    _tracks = const Tracks();
  }

  void beginOpen({required bool preserveSignal}) {
    _signal = preserveSignal ? _signal : null;
    _tracks = const Tracks();
    _splitAudioFailed = false;
    if (!preserveSignal) {
      _bannerDismissed = false;
    }
    notifyListeners();
  }

  void prepareReload(MoviePlayerInterleaveMode mode) {
    _mode = mode;
    _splitAudioFailed = false;
    _bannerDismissed = false;
    notifyListeners();
  }

  void dismissBanner() {
    if (_bannerDismissed) return;
    _bannerDismissed = true;
    notifyListeners();
  }

  void onTracksChanged(Tracks tracks) {
    if (_tracks == tracks) return;
    _tracks = tracks;
    notifyListeners();
  }

  void acceptFirstSignal(PlaybackInterleaveSignal signal) {
    if (_signal != null) return;
    _signal = signal;
    if (_mode == MoviePlayerInterleaveMode.normal) {
      _bannerDismissed = false;
    }
    notifyListeners();
  }

  Future<void> configureAudioTrackBeforeOpen(ThrottlingPlayer player) async {
    try {
      // mpv 会跨文件保留 aid=no，且 media_kit 的 stop() 不会复位原生 aid；
      // 因此每次 open() 前必须显式声明目标音轨。
      await player.setAudioTrack(
        _mode == MoviePlayerInterleaveMode.normal
            ? AudioTrack.auto()
            : AudioTrack.no(),
      );
    } catch (_) {
      // 测试假播放器或特殊平台不支持切换音轨时，不阻断播放流程。
    }
  }

  Future<void> attachSplitAudioTrackIfNeeded(
    ThrottlingPlayer player, {
    required String resolvedUrl,
    required bool Function() shouldContinue,
  }) async {
    if (_mode != MoviePlayerInterleaveMode.splitAudio || !shouldContinue()) {
      return;
    }
    try {
      final audioUrl = player.resolveSplitAudioTrackUri(resolvedUrl);
      await player.setAudioTrack(
        AudioTrack.uri(audioUrl, title: 'external', language: 'auto'),
      );
    } catch (_) {
      // 外挂音轨加载失败时保留视频画面，并提示用户手动降级为无音频播放。
      if (shouldContinue()) {
        _splitAudioFailed = true;
        _bannerDismissed = false;
        notifyListeners();
      }
    }
  }
}
