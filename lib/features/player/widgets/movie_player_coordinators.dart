import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface_support.dart';

/// 倍速选择与播放器 rate 流同步协调器（单一状态源）。
class MoviePlayerPlaybackRateCoordinator
    extends ValueNotifier<MoviePlayerMobileSpeedDisplayState> {
  MoviePlayerPlaybackRateCoordinator({
    required Future<void> Function(double rate) setRate,
    required double initialRate,
  }) : _setRate = setRate,
       super((rate: initialRate, hasExplicitSelection: false));

  final Future<void> Function(double rate) _setRate;
  double? _pendingRate;

  double get currentRate => value.rate;
  bool get hasExplicitSelection => value.hasExplicitSelection;

  void onRateStreamEvent(double rate) {
    final pendingRate = _pendingRate;
    if (pendingRate != null && (pendingRate - rate).abs() >= 0.001) return;
    _pendingRate = null;
    if ((value.rate - rate).abs() < 0.001) return;
    value = (rate: rate, hasExplicitSelection: value.hasExplicitSelection);
  }

  Future<void> select(double rate) async {
    final previous = value;
    _pendingRate = rate;
    value = (rate: rate, hasExplicitSelection: true);
    try {
      await _setRate(rate);
    } catch (_) {
      value = previous;
    } finally {
      _pendingRate = null;
    }
  }

  void resetForNewMedia(double newInitialRate) {
    _pendingRate = null;
    value = (rate: newInitialRate, hasExplicitSelection: false);
  }
}

/// 续播提示状态机：surface 就绪后询问是否回到历史位置，用户拖动进度条时自动收起。
class MoviePlayerResumePromptCoordinator extends ChangeNotifier {
  MoviePlayerResumePromptCoordinator({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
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

  void rearm({required bool surfaceReady, required Duration currentPosition}) {
    _resolved = false;
    if (surfaceReady) {
      show(currentPosition);
    } else {
      notifyListeners();
    }
  }

  void show(Duration currentPosition) {
    _lastPosition = currentPosition;
    _lastPositionAt = _now();
    _visible = true;
    notifyListeners();
  }

  /// 位置推进超容差时自动收起并返回 `true`。
  bool onPosition(Duration position, {double playbackRate = 1.0}) {
    if (!_visible || _resolved) return false;
    final previousPosition = _lastPosition;
    final previousAt = _lastPositionAt;
    final now = _now();
    _lastPosition = position;
    _lastPositionAt = now;
    if (previousPosition == null || previousAt == null) return false;
    final elapsedMs = now.difference(previousAt).inMilliseconds;
    final expectedForwardMs = (elapsedMs * playbackRate).round() + 2000;
    final deltaMs = position.inMilliseconds - previousPosition.inMilliseconds;
    if (deltaMs < -2000 || deltaMs > expectedForwardMs) {
      return resolve();
    }
    return false;
  }

  bool resolve() {
    if (_resolved) return false;
    _resolved = true;
    _visible = false;
    notifyListeners();
    return true;
  }

  void markResumed() {
    _resolved = true;
    _visible = false;
    notifyListeners();
  }
}

/// 起播 seek 重试状态机：远程直链初始 seek 被静默吞掉时在窗口内有限次补发。
class MoviePlayerStartupSeekCoordinator {
  MoviePlayerStartupSeekCoordinator({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const int toleranceSeconds = 2;
  static const int retryDelayMs = 800;
  static const int maxWindowMs = 8000;
  static const int maxRetries = 2;
  static const int minNearSamples = 2;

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

  /// 冷却期过后位置仍远离目标时返回需要补发的 target，否则返回 `null`。
  Duration? onPosition(
    Duration currentPosition, {
    required bool isSurfaceReady,
  }) {
    final target = _target;
    if (target == null || _settled || !isSurfaceReady) return null;
    final startedAt = _startedAt;
    if (startedAt == null) {
      _settled = true;
      return null;
    }
    final elapsedMs = _now().difference(startedAt).inMilliseconds;
    final isNearTarget =
        currentPosition.inSeconds >= target.inSeconds - toleranceSeconds;
    _nearTargetSamples = isNearTarget ? _nearTargetSamples + 1 : 0;
    if (_nearTargetSamples >= minNearSamples || elapsedMs >= maxWindowMs) {
      _settled = true;
      return null;
    }
    if (elapsedMs < retryDelayMs || _retryCount >= maxRetries) return null;
    _retryCount++;
    return target;
  }
}

/// 字幕状态与外部字幕加载应用协调器。
class MoviePlayerSubtitleCoordinator {
  MoviePlayerSubtitleCoordinator({
    required MoviePlayerSubtitleState initialState,
    required Future<void> Function(SubtitleTrack track) setSubtitleTrack,
    required Future<String> Function(MoviePlayerSubtitleOption option)
    loadSubtitleText,
    required VoidCallback onError,
    required void Function(int? subtitleId) onApplied,
  }) : _stateNotifier = ValueNotifier<MoviePlayerSubtitleState>(initialState),
       _setSubtitleTrack = setSubtitleTrack,
       _loadSubtitleText = loadSubtitleText,
       _onError = onError,
       _onApplied = onApplied;

  final ValueNotifier<MoviePlayerSubtitleState> _stateNotifier;
  final ValueNotifier<bool> _isApplyingNotifier = ValueNotifier<bool>(false);
  final Future<void> Function(SubtitleTrack track) _setSubtitleTrack;
  final Future<String> Function(MoviePlayerSubtitleOption option)
  _loadSubtitleText;
  final VoidCallback _onError;
  final void Function(int? subtitleId) _onApplied;
  int? _appliedSubtitleId;
  bool _disposed = false;

  ValueListenable<MoviePlayerSubtitleState> get stateListenable =>
      _stateNotifier;
  ValueListenable<bool> get isApplyingListenable => _isApplyingNotifier;
  MoviePlayerSubtitleState get currentState => _stateNotifier.value;

  void resetApplied() => _appliedSubtitleId = null;

  void updateState(
    MoviePlayerSubtitleState nextState, {
    required bool isSurfaceReady,
  }) {
    if (_disposed || identical(_stateNotifier.value, nextState)) return;
    _stateNotifier.value = nextState;
    maybeApplySelected(isSurfaceReady: isSurfaceReady);
  }

  void maybeApplySelected({required bool isSurfaceReady}) {
    if (_disposed || !isSurfaceReady || _isApplyingNotifier.value) return;
    final selectedId = _stateNotifier.value.selectedSubtitleId;
    if (selectedId == null || selectedId == _appliedSubtitleId) return;
    if (_stateNotifier.value.options.any((o) => o.subtitleId == selectedId)) {
      select(selectedId);
    }
  }

  Future<void> select(int? subtitleId) async {
    if (_disposed || _isApplyingNotifier.value) return;
    MoviePlayerSubtitleOption? selectedOption;
    if (subtitleId != null) {
      for (final option in _stateNotifier.value.options) {
        if (option.subtitleId == subtitleId) {
          selectedOption = option;
          break;
        }
      }
      if (selectedOption == null) return;
    }
    _isApplyingNotifier.value = true;
    try {
      final nextSubtitleId = await applyMoviePlayerSubtitleSelection(
        setSubtitleTrack: _setSubtitleTrack,
        selectedOption: selectedOption,
        loadSubtitleText: _loadSubtitleText,
        onError: _onError,
      );
      if (_disposed) return;
      _appliedSubtitleId = nextSubtitleId;
      _onApplied(nextSubtitleId);
    } finally {
      if (!_disposed) _isApplyingNotifier.value = false;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stateNotifier.dispose();
    _isApplyingNotifier.dispose();
  }
}
