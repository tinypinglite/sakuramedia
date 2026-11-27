import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';

/// 倍速选择与播放器 rate 流同步协调器。
class MoviePlayerPlaybackRateCoordinator extends ChangeNotifier {
  MoviePlayerPlaybackRateCoordinator({
    required Future<void> Function(double rate) setRate,
    required double initialRate,
  }) : _setRate = setRate,
       _currentRate = initialRate,
       _mobileSpeedDisplay = ValueNotifier(
         MoviePlayerMobileSpeedDisplayState(
           rate: initialRate,
           hasExplicitSelection: false,
         ),
       );

  final Future<void> Function(double rate) _setRate;
  final ValueNotifier<MoviePlayerMobileSpeedDisplayState> _mobileSpeedDisplay;
  double _currentRate;
  bool _hasExplicitSelection = false;
  double? _pendingRate;

  double get currentRate => _currentRate;
  bool get hasExplicitSelection => _hasExplicitSelection;
  ValueListenable<MoviePlayerMobileSpeedDisplayState> get mobileSpeedDisplay =>
      _mobileSpeedDisplay;

  void onRateStreamEvent(double rate) {
    final pendingRate = _pendingRate;
    if (pendingRate != null && (pendingRate - rate).abs() >= 0.001) {
      return;
    }
    if (pendingRate != null) {
      _pendingRate = null;
    }
    final display = _mobileSpeedDisplay.value;
    if ((display.rate - rate).abs() >= 0.001) {
      _mobileSpeedDisplay.value = MoviePlayerMobileSpeedDisplayState(
        rate: rate,
        hasExplicitSelection: display.hasExplicitSelection,
      );
    }
    if ((_currentRate - rate).abs() < 0.001) {
      return;
    }
    _currentRate = rate;
    notifyListeners();
  }

  Future<void> select(double rate) async {
    final previousRate = _currentRate;
    final previousSelection = _hasExplicitSelection;
    _pendingRate = rate;
    _currentRate = rate;
    _hasExplicitSelection = true;
    notifyListeners();
    try {
      await _setRate(rate);
      _pendingRate = null;
    } catch (_) {
      _pendingRate = null;
      _currentRate = previousRate;
      _hasExplicitSelection = previousSelection;
      notifyListeners();
    }
  }

  Future<void> selectFromMobile(double rate) async {
    _mobileSpeedDisplay.value = MoviePlayerMobileSpeedDisplayState(
      rate: rate,
      hasExplicitSelection: true,
    );
    await select(rate);
    _mobileSpeedDisplay.value = MoviePlayerMobileSpeedDisplayState(
      rate: _currentRate,
      hasExplicitSelection: _hasExplicitSelection,
    );
  }

  void resetMobileDisplayForNewMedia(double newInitialRate) {
    _mobileSpeedDisplay.value = MoviePlayerMobileSpeedDisplayState(
      rate: newInitialRate,
      hasExplicitSelection: false,
    );
  }

  @override
  void dispose() {
    _mobileSpeedDisplay.dispose();
    super.dispose();
  }
}

/// 续播提示状态机：surface 就绪后询问是否回到历史位置，用户拖动进度条时自动收起。
class MoviePlayerResumePromptCoordinator extends ChangeNotifier {
  MoviePlayerResumePromptCoordinator({
    required Future<void> Function(Duration position) seek,
    required Future<void> Function() play,
    required Duration Function() currentPosition,
    required double Function() playbackRate,
    void Function()? onResolved,
    void Function()? onResumeCompleted,
  }) : _seek = seek,
       _play = play,
       _currentPosition = currentPosition,
       _playbackRate = playbackRate,
       _onResolved = onResolved,
       _onResumeCompleted = onResumeCompleted;

  final Future<void> Function(Duration position) _seek;
  final Future<void> Function() _play;
  final Duration Function() _currentPosition;
  final double Function() _playbackRate;
  final void Function()? _onResolved;
  final void Function()? _onResumeCompleted;

  bool _visible = false;
  bool _resolved = true;
  Duration? _lastPosition;
  DateTime? _lastPositionAt;

  bool get isVisible => _visible;
  bool get isResolved => _resolved;

  void beginSession({required bool hasResumePosition}) {
    _visible = false;
    _resolved = !hasResumePosition;
    _lastPosition = null;
    _lastPositionAt = null;
    notifyListeners();
  }

  void cancel() {
    _visible = false;
    _resolved = true;
    notifyListeners();
  }

  void rearm({required bool surfaceReady}) {
    _resolved = false;
    if (surfaceReady) {
      show();
    } else {
      notifyListeners();
    }
  }

  void show() {
    _lastPosition = _currentPosition();
    _lastPositionAt = DateTime.now();
    _visible = true;
    notifyListeners();
  }

  void onPosition(Duration position) {
    if (!_visible || _resolved) {
      return;
    }
    final previousPosition = _lastPosition;
    final previousAt = _lastPositionAt;
    final now = DateTime.now();
    _lastPosition = position;
    _lastPositionAt = now;
    if (previousPosition == null || previousAt == null) {
      return;
    }
    final elapsedMs = now.difference(previousAt).inMilliseconds;
    final expectedForwardMs = (elapsedMs * _playbackRate()).round() + 2000;
    final deltaMs = position.inMilliseconds - previousPosition.inMilliseconds;
    if (deltaMs < -2000 || deltaMs > expectedForwardMs) {
      resolve();
    }
  }

  void resolve() {
    if (_resolved) {
      return;
    }
    _resolved = true;
    _visible = false;
    notifyListeners();
    _onResolved?.call();
  }

  void resume(Duration? position) {
    if (position == null) {
      resolve();
      return;
    }
    _resolved = true;
    _visible = false;
    notifyListeners();
    unawaited(() async {
      try {
        await _seek(position);
        await _play();
      } finally {
        _onResumeCompleted?.call();
      }
    }());
  }
}

/// 起播 seek 重试状态机：远程直链初始 seek 被静默吞掉时在窗口内有限次补发。
class MoviePlayerStartupSeekCoordinator {
  MoviePlayerStartupSeekCoordinator({
    required Future<void> Function(Duration position) seek,
    required bool Function() isSurfaceReady,
    DateTime Function()? now,
  }) : _seek = seek,
       _isSurfaceReady = isSurfaceReady,
       _now = now ?? DateTime.now;

  static const int toleranceSeconds = 2;
  static const int retryDelayMs = 800;
  static const int maxWindowMs = 8000;
  static const int maxRetries = 2;
  static const int minNearSamples = 2;

  final Future<void> Function(Duration position) _seek;
  final bool Function() _isSurfaceReady;
  final DateTime Function() _now;

  Duration? _target;
  DateTime? _startedAt;
  bool _settled = true;
  int _retryCount = 0;
  int _nearTargetSamples = 0;

  Duration? get target => _target;

  void begin(Duration? initialPosition) {
    _target = initialPosition != null && initialPosition > Duration.zero
        ? initialPosition
        : null;
    _startedAt = _now();
    _retryCount = 0;
    _nearTargetSamples = 0;
    _settled = _target == null;
  }

  void onPosition(Duration currentPosition) {
    final target = _target;
    if (target == null || _settled || !_isSurfaceReady()) {
      return;
    }
    final startedAt = _startedAt;
    if (startedAt == null) {
      _settled = true;
      return;
    }
    final elapsedMs = _now().difference(startedAt).inMilliseconds;
    final isNearTarget =
        currentPosition.inSeconds >= target.inSeconds - toleranceSeconds;
    if (isNearTarget) {
      _nearTargetSamples++;
    } else {
      _nearTargetSamples = 0;
    }
    if (_nearTargetSamples >= minNearSamples || elapsedMs >= maxWindowMs) {
      _settled = true;
      return;
    }
    if (elapsedMs < retryDelayMs || _retryCount >= maxRetries) {
      return;
    }
    _retryCount++;
    unawaited(_seek(target));
  }
}
