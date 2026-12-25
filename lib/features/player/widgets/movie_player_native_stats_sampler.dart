import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

typedef MoviePlayerNativePropertyReader =
    Future<String?> Function(String property);

MoviePlayerNativePropertyReader createMediaKitNativePropertyReader(
  Player player,
) {
  return (String property) async {
    final platformPlayer = player.platform;
    if (platformPlayer == null) {
      return null;
    }
    final dynamic nativePlayer = platformPlayer;
    try {
      final raw = await nativePlayer.getProperty(property);
      if (raw is! String) {
        return null;
      }
      final normalized = raw.trim();
      return normalized.isEmpty ? null : normalized;
    } catch (_) {
      return null;
    }
  };
}

/// 从 libmpv `demuxer-cache-state` 的字符串输出里提取 `fw-bytes`。
int? parseDemuxerForwardBytes(String? raw) {
  if (raw == null || raw.isEmpty) {
    return null;
  }
  final match = RegExp(
    r'''["']?fw-bytes["']?\s*[:=]\s*(\d+)''',
  ).firstMatch(raw);
  final parsed = int.tryParse(match?.group(1) ?? '');
  return (parsed == null || parsed < 0) ? null : parsed;
}

class _CounterMetric {
  double? count;
  double? perSecond;
  double? _previous;

  void update(double? value, double? elapsedSeconds) {
    count = value;
    perSecond = _deltaPerSecond(value, _previous, elapsedSeconds);
    _previous = value;
  }

  void reset() {
    count = null;
    perSecond = null;
    _previous = null;
  }

  static double? _deltaPerSecond(
    double? current,
    double? previous,
    double? elapsedSeconds,
  ) {
    if (current == null ||
        previous == null ||
        elapsedSeconds == null ||
        elapsedSeconds <= 0) {
      return null;
    }
    final delta = current - previous;
    if (!delta.isFinite || delta < 0) {
      return null;
    }
    final rate = delta / elapsedSeconds;
    return (rate.isFinite && rate >= 0) ? rate : null;
  }
}

/// 播放信息采样机：聚合流式轨道信息与 mpv 原生属性轮询产出快照。
class MoviePlayerNativeStatsSampler {
  MoviePlayerNativeStatsSampler({
    required MoviePlayerNativePropertyReader readNativeProperty,
    required String originalUrl,
    AppLocalizations? l10n,
  }) : _readNativeProperty = readNativeProperty,
       _originalUrl = originalUrl,
       _l10n = l10n ?? AppLocalizationsZh() {
    _playbackModeLabel = _l10n.widgetMoviePlayerModePending;
  }

  final MoviePlayerNativePropertyReader _readNativeProperty;
  AppLocalizations _l10n;
  String _originalUrl;

  final ValueNotifier<MoviePlayerPlaybackInfoSnapshot> _snapshotNotifier =
      ValueNotifier<MoviePlayerPlaybackInfoSnapshot>(
        moviePlayerPlaybackInfoSnapshotEmpty,
      );

  ValueListenable<MoviePlayerPlaybackInfoSnapshot> get snapshot =>
      _snapshotNotifier;

  set l10n(AppLocalizations value) {
    if (identical(_l10n, value)) {
      return;
    }
    final wasPending = _playbackModeLabel == _l10n.widgetMoviePlayerModePending;
    _l10n = value;
    if (wasPending) {
      _playbackModeLabel = value.widgetMoviePlayerModePending;
    }
    _refreshSnapshot();
  }

  Timer? _timer;
  bool _isRefreshing = false;
  bool _isDisposed = false;
  int _generation = 0;

  Track _track = const Track();
  VideoParams _videoParams = const VideoParams();
  AudioParams _audioParams = const AudioParams();
  double? _audioBitrate;
  double? _videoBitrate;
  double? _estimatedVfFps;
  String? _hwdecCurrent;
  final _frameDrop = _CounterMetric();
  final _decoderFrameDrop = _CounterMetric();
  final _voDelayedFrame = _CounterMetric();
  final _mistimedFrame = _CounterMetric();
  DateTime? _previousCounterSampleAt;
  String? _fileFormat;
  double? _demuxerCacheDurationSeconds;
  int? _demuxerForwardBytes;
  double? _downloadRateBytesPerSecond;
  int? _previousDemuxerForwardBytes;
  DateTime? _previousDemuxerBytesSampleAt;
  PlaybackInterleaveSignal? _interleaveSignal;
  MoviePlayerInterleaveMode _interleaveMode = MoviePlayerInterleaveMode.normal;
  late String _playbackModeLabel;

  void start() {
    _refreshSnapshot();
    _timer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => refreshNative(),
    );
    refreshNative();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void updateTrack(Track track) {
    _track = track;
    _refreshSnapshot();
  }

  void updateVideoParams(VideoParams params) {
    _videoParams = params;
    _refreshSnapshot();
  }

  void updateAudioParams(AudioParams params) {
    _audioParams = params;
    _refreshSnapshot();
  }

  void updateAudioBitrate(double? bitrate) {
    _audioBitrate = bitrate;
    _refreshSnapshot();
  }

  void updatePlaybackModeLabel(String label) {
    if (_playbackModeLabel == label) {
      return;
    }
    _playbackModeLabel = label;
    _refreshSnapshot();
  }

  void updateInterleaveSignal(PlaybackInterleaveSignal? signal) {
    if (identical(_interleaveSignal, signal)) {
      return;
    }
    _interleaveSignal = signal;
    _refreshSnapshot();
  }

  void updateInterleaveMode(MoviePlayerInterleaveMode mode) {
    if (_interleaveMode == mode) {
      return;
    }
    _interleaveMode = mode;
    _refreshSnapshot();
  }

  void updateContext({required String originalUrl}) {
    _originalUrl = originalUrl;
    _refreshSnapshot();
  }

  void reset() {
    _generation++;
    _videoBitrate = null;
    _estimatedVfFps = null;
    _hwdecCurrent = null;
    _frameDrop.reset();
    _decoderFrameDrop.reset();
    _voDelayedFrame.reset();
    _mistimedFrame.reset();
    _previousCounterSampleAt = null;
    _fileFormat = null;
    _demuxerCacheDurationSeconds = null;
    _demuxerForwardBytes = null;
    _downloadRateBytesPerSecond = null;
    _previousDemuxerForwardBytes = null;
    _previousDemuxerBytesSampleAt = null;
    _playbackModeLabel = _l10n.widgetMoviePlayerModePending;
    _interleaveSignal = null;
    _interleaveMode = MoviePlayerInterleaveMode.normal;
    _refreshSnapshot();
  }

  Future<void> refreshNative() async {
    if (_isRefreshing || _isDisposed) {
      return;
    }
    _isRefreshing = true;
    final generation = _generation;
    try {
      final results = await Future.wait<String?>([
        _readNativeProperty('hwdec-current'),
        _readNativeProperty('video-bitrate'),
        _readNativeProperty('estimated-vf-fps'),
        _readNativeProperty('frame-drop-count'),
        _readNativeProperty('decoder-frame-drop-count'),
        _readNativeProperty('vo-delayed-frame-count'),
        _readNativeProperty('mistimed-frame-count'),
        _readNativeProperty('file-format'),
        _readNativeProperty('demuxer-cache-duration'),
        _readNativeProperty('demuxer-cache-state'),
      ]);
      if (_isDisposed || generation != _generation) {
        return;
      }
      final now = DateTime.now();
      final elapsedSeconds = _previousCounterSampleAt == null
          ? null
          : now.difference(_previousCounterSampleAt!).inMilliseconds / 1000;
      final forwardBytes = parseDemuxerForwardBytes(results[9]);

      _hwdecCurrent = results[0];
      _videoBitrate = _parseNativeDouble(results[1], allowZero: false);
      _estimatedVfFps = _parseNativeDouble(results[2], allowZero: false);
      _frameDrop.update(_parseNativeDouble(results[3]), elapsedSeconds);
      _decoderFrameDrop.update(_parseNativeDouble(results[4]), elapsedSeconds);
      _voDelayedFrame.update(_parseNativeDouble(results[5]), elapsedSeconds);
      _mistimedFrame.update(_parseNativeDouble(results[6]), elapsedSeconds);
      _fileFormat = results[7];
      _demuxerCacheDurationSeconds = _parseNativeDouble(
        results[8],
        allowZero: false,
      );
      _demuxerForwardBytes = forwardBytes;
      _downloadRateBytesPerSecond = _computeDownloadRatePerSecond(
        currentBytes: forwardBytes,
        now: now,
      );
      _previousCounterSampleAt = now;
      if (forwardBytes != null) {
        _previousDemuxerForwardBytes = forwardBytes;
        _previousDemuxerBytesSampleAt = now;
      }
      _refreshSnapshot();
    } finally {
      _isRefreshing = false;
    }
  }

  void _refreshSnapshot() {
    if (_isDisposed) {
      return;
    }
    final snapshot = buildMoviePlayerPlaybackInfoSnapshot(
      track: _track,
      videoParams: _videoParams,
      audioParams: _audioParams,
      audioBitrate: _audioBitrate,
      videoBitrate: _videoBitrate,
      estimatedVfFps: _estimatedVfFps,
      hwdecCurrent: _hwdecCurrent,
      renderDropFrameCount: _frameDrop.count,
      decoderDropFrameCount: _decoderFrameDrop.count,
      delayedFrameCount: _voDelayedFrame.count,
      mistimedFrameCount: _mistimedFrame.count,
      renderDropFramePerSecond: _frameDrop.perSecond,
      decoderDropFramePerSecond: _decoderFrameDrop.perSecond,
      delayedFramePerSecond: _voDelayedFrame.perSecond,
      mistimedFramePerSecond: _mistimedFrame.perSecond,
      l10n: _l10n,
      originalUrl: _originalUrl,
      playbackModeLabel: _playbackModeLabel,
      fileFormat: _fileFormat,
      bufferCacheDurationSeconds: _demuxerCacheDurationSeconds,
      bufferForwardBytes: _demuxerForwardBytes,
      downloadRateBytesPerSecond: _downloadRateBytesPerSecond,
      interleaveStatusLabel: _interleaveSignal == null
          ? null
          : _l10n.widgetMoviePlayerInterleaveAbnormal,
      interleaveDetailLabel: _buildInterleaveDetailLabel(_interleaveSignal),
      interleaveMode: _interleaveMode,
    );
    if (_snapshotNotifier.value != snapshot) {
      _snapshotNotifier.value = snapshot;
    }
  }

  String? _buildInterleaveDetailLabel(PlaybackInterleaveSignal? signal) {
    if (signal == null) {
      return null;
    }
    final size = formatFileSize(signal.effectiveDistanceBytes);
    return switch (signal.source) {
      PlaybackInterleaveSource.mp4Layout =>
        _l10n.widgetMoviePlayerInterleaveMaxDistance(size),
      PlaybackInterleaveSource.rangePattern =>
        _l10n.widgetMoviePlayerInterleaveRangePattern(size),
    };
  }

  double? _computeDownloadRatePerSecond({
    required int? currentBytes,
    required DateTime now,
  }) {
    final previousBytes = _previousDemuxerForwardBytes;
    final previousSampleAt = _previousDemuxerBytesSampleAt;
    if (currentBytes == null ||
        previousBytes == null ||
        previousSampleAt == null) {
      return null;
    }
    final elapsedSeconds =
        now.difference(previousSampleAt).inMilliseconds / 1000;
    final delta = currentBytes - previousBytes;
    if (elapsedSeconds <= 0 || delta <= 0) {
      return null;
    }
    final rate = delta / elapsedSeconds;
    return (rate.isFinite && rate > 0) ? rate : null;
  }

  double? _parseNativeDouble(String? value, {bool allowZero = true}) {
    if (value == null || value.isEmpty) {
      return null;
    }
    final parsed = double.tryParse(value);
    if (parsed == null || !parsed.isFinite) {
      return null;
    }
    if (allowZero ? parsed < 0 : parsed <= 0) {
      return null;
    }
    return parsed;
  }

  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _timer = null;
    _snapshotNotifier.dispose();
  }
}
