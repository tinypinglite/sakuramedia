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

/// 字幕状态、时间轴偏移与外部字幕加载应用协调器。
class MoviePlayerSubtitleCoordinator {
  MoviePlayerSubtitleCoordinator({
    required MoviePlayerSubtitleState initialState,
    required Future<void> Function(SubtitleTrack track) setSubtitleTrack,
    required Future<String> Function(MoviePlayerSubtitleOption option)
    loadSubtitleText,
    required VoidCallback onError,
    required void Function(int? subtitleId) onApplied,
    Future<bool> Function(double offsetSeconds)? setSubtitleDelay,
    this.onSearchOnlineSubtitles,
    this.enabled = !kIsWeb,
  }) : _stateNotifier = ValueNotifier<MoviePlayerSubtitleState>(initialState),
       _setSubtitleTrack = setSubtitleTrack,
       _loadSubtitleText = loadSubtitleText,
       _onError = onError,
       _onApplied = onApplied,
       _setSubtitleDelay = setSubtitleDelay;

  static const double _maxOffsetSeconds = 600;

  final bool enabled;

  final ValueNotifier<MoviePlayerSubtitleState> _stateNotifier;
  final ValueNotifier<bool> _isApplyingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<double> _offsetSecondsNotifier = ValueNotifier<double>(0);
  final Future<void> Function(SubtitleTrack track) _setSubtitleTrack;
  final Future<String> Function(MoviePlayerSubtitleOption option)
  _loadSubtitleText;
  final VoidCallback _onError;
  final void Function(int? subtitleId) _onApplied;
  final Future<bool> Function(double offsetSeconds)? _setSubtitleDelay;
  VoidCallback? onSearchOnlineSubtitles;
  int? _appliedSubtitleId;
  double _confirmedOffsetSeconds = 0;
  int _offsetVersion = 0;
  bool _disposed = false;

  ValueListenable<MoviePlayerSubtitleState> get stateListenable =>
      _stateNotifier;
  ValueListenable<bool> get isApplyingListenable => _isApplyingNotifier;
  ValueListenable<double> get offsetSecondsListenable => _offsetSecondsNotifier;
  MoviePlayerSubtitleState get currentState => _stateNotifier.value;
  double get currentOffsetSeconds => _offsetSecondsNotifier.value;

  void resetApplied() => _appliedSubtitleId = null;

  Future<void> resetForNewMedia() async {
    _appliedSubtitleId = null;
    _confirmedOffsetSeconds = 0;
    await setOffsetSeconds(0);
  }

  /// 基于当前显示值做相对偏移调整，避免连点时读取旧值丢步。
  Future<void> adjustOffsetSeconds(double delta) =>
      setOffsetSeconds(_offsetSecondsNotifier.value + delta);

  /// 按 0.1s 取整并限制在 ±10 分钟；乐观更新显示值，原生下发失败时回滚到上次确认值。
  Future<void> setOffsetSeconds(double value) async {
    if (!enabled || _disposed) return;
    final next =
        (value.clamp(-_maxOffsetSeconds, _maxOffsetSeconds) * 10).round() / 10;
    final version = ++_offsetVersion;
    _offsetSecondsNotifier.value = next;
    final applied = await (_setSubtitleDelay?.call(next) ?? Future.value(true));
    if (_disposed || version != _offsetVersion) return;
    if (applied || next == 0) {
      _confirmedOffsetSeconds = next;
    } else {
      _offsetSecondsNotifier.value = _confirmedOffsetSeconds;
    }
  }

  void updateState(
    MoviePlayerSubtitleState nextState, {
    required bool isSurfaceReady,
  }) {
    if (_disposed || identical(_stateNotifier.value, nextState)) return;
    _stateNotifier.value = nextState;
    maybeApplySelected(isSurfaceReady: isSurfaceReady);
  }

  void maybeApplySelected({required bool isSurfaceReady}) {
    if (!enabled || _disposed || !isSurfaceReady || _isApplyingNotifier.value) {
      return;
    }
    final selectedId = _stateNotifier.value.selectedSubtitleId;
    if (selectedId == null || selectedId == _appliedSubtitleId) return;
    if (_stateNotifier.value.options.any((o) => o.subtitleId == selectedId)) {
      select(selectedId, resetOffset: false);
    }
  }

  Future<void> select(int? subtitleId, {bool resetOffset = true}) async {
    if (!enabled || _disposed || _isApplyingNotifier.value) return;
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
    // 换轨时偏移归零；同轨重载（重试、重开流）沿用并重新下发当前偏移。
    final offset = resetOffset && subtitleId != _appliedSubtitleId
        ? 0.0
        : currentOffsetSeconds;
    _isApplyingNotifier.value = true;
    try {
      final nextSubtitleId = await applyMoviePlayerSubtitleSelection(
        setSubtitleTrack: _setSubtitleTrack,
        selectedOption: selectedOption,
        loadSubtitleText: _loadSubtitleText,
        onError: _onError,
      );
      if (_disposed) return;
      if (offset != 0 || currentOffsetSeconds != 0) {
        await setOffsetSeconds(offset);
        if (_disposed) return;
      }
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
    _offsetSecondsNotifier.dispose();
  }
}
