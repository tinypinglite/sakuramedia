import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' as fm show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart' show NativePlayer;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';

/// 桌面播放器浮层可暂缓控制条自动隐藏。
///
/// 字幕等弹层挂在根 Overlay 上，鼠标进入弹层后视频控件收不到 hover 事件；
/// 若仍按原计时器卸载控制条，弹层会随触发器一起消失并造成点击穿透。
class SakuraDesktopVideoControlsOverlayLockScope extends InheritedWidget {
  const SakuraDesktopVideoControlsOverlayLockScope({
    super.key,
    required this.acquire,
    required this.release,
    required super.child,
  });

  final VoidCallback acquire;
  final VoidCallback release;

  static SakuraDesktopVideoControlsOverlayLockScope? maybeOf(
    BuildContext context,
  ) {
    return context
        .dependOnInheritedWidgetOfExactType<
          SakuraDesktopVideoControlsOverlayLockScope
        >();
  }

  @override
  bool updateShouldNotify(
    SakuraDesktopVideoControlsOverlayLockScope oldWidget,
  ) {
    return acquire != oldWidget.acquire || release != oldWidget.release;
  }
}

/// 播放页外壳提供的路由级桌面快捷键挂载点。
///
/// 由外层播放页（如 `PlayerPageShell`）挂在整页根部 `Focus.onKeyEvent` 上，
/// 使右侧缩略图面板等位于 `Video` 外部的按钮聚焦时按 `Space` 也能在
/// `WidgetsApp` 将其映射为 `ActivateIntent` 之前被播放器优先消费。
class SakuraDesktopVideoControlsShortcutHostScope extends InheritedWidget {
  const SakuraDesktopVideoControlsShortcutHostScope({
    super.key,
    required this.registerHandler,
    required super.child,
  });

  final VoidCallback Function(bool Function(KeyEvent event) handler)
  registerHandler;

  static SakuraDesktopVideoControlsShortcutHostScope? maybeRead(
    BuildContext context,
  ) {
    return context
        .getInheritedWidgetOfExactType<
          SakuraDesktopVideoControlsShortcutHostScope
        >();
  }

  @override
  bool updateShouldNotify(
    SakuraDesktopVideoControlsShortcutHostScope oldWidget,
  ) {
    return registerHandler != oldWidget.registerHandler;
  }
}

/// 业务播放页向桌面播放器合并注入额外快捷键，不覆盖默认播控快捷键。
class SakuraDesktopVideoControlsExtraShortcutsScope extends InheritedWidget {
  const SakuraDesktopVideoControlsExtraShortcutsScope({
    super.key,
    required this.shortcuts,
    required super.child,
  });

  final Map<ShortcutActivator, VoidCallback> shortcuts;

  static Map<ShortcutActivator, VoidCallback>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<
          SakuraDesktopVideoControlsExtraShortcutsScope
        >()
        ?.shortcuts;
  }

  @override
  bool updateShouldNotify(
    SakuraDesktopVideoControlsExtraShortcutsScope oldWidget,
  ) {
    return shortcuts != oldWidget.shortcuts;
  }
}

/// Desktop controls with seek-aware auto-hide handling.
///
/// media_kit_video 2.0.1 only cancels its auto-hide timer for the seek bar it
/// creates itself. This player uses a theme-provided seek bar, so the parent
/// controls can unmount it while the pointer is still down. Keep the controls
/// visible for the whole pointer interaction and cancel the timer during
/// teardown.
class SakuraDesktopVideoControls extends StatefulWidget {
  const SakuraDesktopVideoControls({super.key, required this.state});

  final VideoState state;

  @override
  State<SakuraDesktopVideoControls> createState() =>
      _SakuraDesktopVideoControlsState();
}

class _SakuraDesktopVideoControlsState
    extends State<SakuraDesktopVideoControls> {
  late bool mount;
  late bool visible;

  late MaterialDesktopVideoControlsThemeData _theme;
  Map<ShortcutActivator, VoidCallback>? _extraShortcuts;
  VoidCallback? _unregisterHostShortcut;
  KeyEvent? _lastHandledKeyEvent;
  Timer? _timer;
  StreamSubscription<bool>? _bufferingSubscription;
  final Set<int> _activePointers = <int>{};
  int _overlayLockCount = 0;
  bool _seekActive = false;
  bool _initialized = false;
  bool _buffering = false;
  bool _hasMountedControlsOnce = false;
  bool _subtitleShifted = false;
  bool _isShortcutHelpOpen = false;
  DateTime _lastTap = DateTime.fromMillisecondsSinceEpoch(0);
  double? _volumeBeforeMute;
  late final Map<ShortcutActivator, VoidCallback> _defaultShortcuts =
      <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.mediaPlay): () =>
            _controller.player.play(),
        const SingleActivator(LogicalKeyboardKey.mediaPause): () =>
            _controller.player.pause(),
        const SingleActivator(LogicalKeyboardKey.mediaPlayPause): () =>
            _controller.player.playOrPause(),
        const SingleActivator(LogicalKeyboardKey.mediaTrackNext): () =>
            _controller.player.next(),
        const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): () =>
            _controller.player.previous(),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            _controller.player.playOrPause(),
        const SingleActivator(LogicalKeyboardKey.select): () =>
            _controller.player.playOrPause(),
        const SingleActivator(LogicalKeyboardKey.keyJ): () =>
            _seekRelative(const Duration(seconds: -10)),
        const SingleActivator(LogicalKeyboardKey.keyL): () =>
            _seekRelative(const Duration(seconds: 10)),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _seekRelative(const Duration(seconds: -2)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _seekRelative(const Duration(seconds: 2)),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          final volume = _controller.player.state.volume + 5.0;
          _controller.player.setVolume(volume.clamp(0.0, 100.0));
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          final volume = _controller.player.state.volume - 5.0;
          _controller.player.setVolume(volume.clamp(0.0, 100.0));
        },
        // 0–9 跳到 0%–90%；M 静音；[ ] 调速；, . 逐帧。
        for (var digit = 0; digit < _digitKeys.length; digit++)
          SingleActivator(_digitKeys[digit]): () => _seekToFraction(digit / 10),
        const SingleActivator(LogicalKeyboardKey.keyM): _toggleMute,
        const SingleActivator(LogicalKeyboardKey.bracketLeft): () =>
            _changeRate(-0.25),
        const SingleActivator(LogicalKeyboardKey.bracketRight): () =>
            _changeRate(0.25),
        const SingleActivator(LogicalKeyboardKey.comma): () =>
            _stepFrame(forward: false),
        const SingleActivator(LogicalKeyboardKey.period): () =>
            _stepFrame(forward: true),
        const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
        for (final activator in kDesktopShortcutHelpActivators)
          activator: _openShortcutHelp,
      };

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleShortcutKey);
  }

  static const List<LogicalKeyboardKey> _digitKeys = <LogicalKeyboardKey>[
    LogicalKeyboardKey.digit0,
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];

  VideoController get _controller => widget.state.widget.controller;

  bool get _isInteracting =>
      _seekActive || _activePointers.isNotEmpty || _overlayLockCount > 0;

  bool get _isFullscreen => FullscreenInheritedWidget.maybeOf(context) != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inheritedTheme = MaterialDesktopVideoControlsTheme.maybeOf(context);
    _theme = _isFullscreen
        ? inheritedTheme?.fullscreen ??
              kDefaultMaterialDesktopVideoControlsThemeDataFullscreen
        : inheritedTheme?.normal ??
              kDefaultMaterialDesktopVideoControlsThemeData;
    _extraShortcuts = SakuraDesktopVideoControlsExtraShortcutsScope.maybeOf(
      context,
    );
    _unregisterHostShortcut?.call();
    _unregisterHostShortcut =
        SakuraDesktopVideoControlsShortcutHostScope.maybeRead(
          context,
        )?.registerHandler(_handleShortcutKey);

    if (!_initialized) {
      _initialized = true;
      mount = _theme.visibleOnMount;
      visible = _theme.visibleOnMount;
      if (mount) {
        _hasMountedControlsOnce = true;
      }
      _buffering = _controller.player.state.buffering;
      _bufferingSubscription = _controller.player.stream.buffering.listen((
        buffering,
      ) {
        if (mounted) {
          setState(() => _buffering = buffering);
        }
      });
      if (visible) {
        _subtitleShifted = true;
        _scheduleHide();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && visible) {
          _shiftSubtitle();
        }
        _maybeShowShortcutHintToast();
      });
    } else if (visible) {
      _scheduleHide();
    }
  }

  @override
  void activate() {
    super.activate();
    if (visible) {
      _scheduleHide();
    }
  }

  @override
  void deactivate() {
    _timer?.cancel();
    _activePointers.clear();
    _seekActive = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _unregisterHostShortcut?.call();
    _unregisterHostShortcut = null;
    HardwareKeyboard.instance.removeHandler(_handleShortcutKey);
    _timer?.cancel();
    _bufferingSubscription?.cancel();
    super.dispose();
  }

  /// 路由级桌面快捷键分发：点右侧缩略图面板后焦点移出 Video 仍可用，且点底栏
  /// 按钮后按 Space 优先播放/暂停而不是重新激活按钮；存在上层弹窗、锚定菜单或
  /// 文本输入焦点时主动让出。
  bool _handleShortcutKey(KeyEvent event) {
    if (identical(event, _lastHandledKeyEvent)) {
      return true;
    }
    if (!mounted || !_initialized || _overlayLockCount > 0) {
      return false;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    if (hasActiveTextInputOrAnchoredMenuFocus()) {
      return false;
    }
    if (_isFullscreen &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _lastHandledKeyEvent = event;
      exitFullscreen(context);
      return true;
    }
    final bindings = <ShortcutActivator, VoidCallback>{
      ...(_theme.keyboardShortcuts ?? _defaultShortcuts),
      ...?_extraShortcuts,
    };
    for (final entry in bindings.entries) {
      if (entry.key.accepts(event, HardwareKeyboard.instance)) {
        _lastHandledKeyEvent = event;
        entry.value();
        return true;
      }
    }
    return false;
  }

  void _scheduleHide() {
    _timer?.cancel();
    if (!mounted || !visible || _isInteracting) {
      return;
    }
    _timer = Timer(_theme.controlsHoverDuration, _hideControls);
  }

  void _showControls() {
    if (!mounted) {
      return;
    }
    if (!mount || !visible) {
      setState(() {
        _hasMountedControlsOnce = true;
        mount = true;
        visible = true;
      });
    }
    if (!_subtitleShifted) {
      _subtitleShifted = true;
      _shiftSubtitle();
    }
    _scheduleHide();
  }

  void _hideControls() {
    if (!mounted || _isInteracting) {
      return;
    }
    if (visible) {
      setState(() => visible = false);
    }
    if (_subtitleShifted) {
      _subtitleShifted = false;
      _unshiftSubtitle();
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    _timer?.cancel();
    if (mount) {
      _showControls();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      _seekActive = false;
      _scheduleHide();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      _seekActive = false;
      _scheduleHide();
    }
  }

  void _handleSeekStart() {
    _seekActive = true;
    _timer?.cancel();
  }

  void _handleSeekEnd() {
    _seekActive = false;
    _scheduleHide();
  }

  void _acquireOverlayLock() {
    _overlayLockCount++;
    _timer?.cancel();
    _showControls();
  }

  void _releaseOverlayLock() {
    if (_overlayLockCount == 0) {
      return;
    }
    _overlayLockCount--;
    if (_overlayLockCount == 0) {
      _scheduleHide();
      // 锚定菜单会把自己的 FocusNode 设为 primary focus；关闭后把焦点还给
      // 播放器控件，否则空格/方向键等快捷键会失效。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _overlayLockCount > 0) {
          return;
        }
        VideoStateInheritedWidget.of(
          context,
        ).videoViewParametersNotifier.value.focusNode?.requestFocus();
      });
    }
  }

  void _shiftSubtitle() {
    if (!_theme.shiftSubtitlesOnControlsVisibilityChange) {
      return;
    }
    final verticalOffset =
        (_theme.padding?.bottom ?? 0.0) +
        _theme.bottomButtonBarMargin.vertical +
        (_theme.bottomButtonBar.isNotEmpty ? _theme.buttonBarHeight : 0.0);
    widget.state.setSubtitleViewPadding(
      widget.state.widget.subtitleViewConfiguration.padding +
          EdgeInsets.fromLTRB(0.0, 0.0, 0.0, verticalOffset),
    );
  }

  void _unshiftSubtitle() {
    if (!_theme.shiftSubtitlesOnControlsVisibilityChange) {
      return;
    }
    widget.state.setSubtitleViewPadding(
      widget.state.widget.subtitleViewConfiguration.padding,
    );
  }

  void _seekRelative(Duration delta) {
    final player = _controller.player;
    final base =
        (player is ThrottlingPlayer ? player.pendingSeekBasePosition : null) ??
        player.state.position;
    final rawTarget = base + delta;
    final duration = player.state.duration;
    final target = rawTarget < Duration.zero
        ? Duration.zero
        : (duration > Duration.zero && rawTarget > duration
              ? duration
              : rawTarget);
    player.seek(target);
  }

  void _seekToFraction(double fraction) {
    final duration = _controller.player.state.duration;
    if (duration <= Duration.zero) return;
    unawaited(_controller.player.seek(duration * fraction));
  }

  void _toggleMute() {
    final player = _controller.player;
    final volume = player.state.volume;
    if (volume > 0) {
      _volumeBeforeMute = volume;
      unawaited(player.setVolume(0));
    } else {
      unawaited(player.setVolume(_volumeBeforeMute ?? 100));
    }
  }

  void _changeRate(double delta) {
    final rate = (_controller.player.state.rate + delta)
        .clamp(0.25, 4.0)
        .toDouble();
    unawaited(_controller.player.setRate(rate));
  }

  void _stepFrame({required bool forward}) {
    if (kIsWeb) {
      final player = _controller.player;
      final duration = player.state.duration;
      if (duration <= Duration.zero) return;
      const step = Duration(milliseconds: 42);
      final target = player.state.position + (forward ? step : -step);
      final clamped = target < Duration.zero
          ? Duration.zero
          : (target > duration ? duration : target);
      unawaited(player.pause());
      unawaited(player.seek(clamped));
      return;
    }
    final platform = _controller.player.platform;
    if (platform is! NativePlayer) return;
    final dynamic nativePlayer = platform;
    unawaited(
      (nativePlayer.command(<String>[
                forward ? 'frame-step' : 'frame-back-step',
              ])
              as Future<dynamic>)
          .catchError((Object _) {}),
    );
  }

  void _toggleFullscreen() {
    final appFullscreen = PlayerAppFullscreenScope.maybeRead(context);
    if (appFullscreen != null) {
      appFullscreen.onToggle();
      return;
    }
    toggleFullscreen(context);
  }

  void _maybeShowShortcutHintToast() {
    if (!mounted || !_initialized) {
      return;
    }
    final hintScope = SakuraDesktopShortcutHintScope.maybeRead(context);
    if (hintScope == null || !hintScope.claimHint()) {
      return;
    }
    showToast(
      appL10n(context).widgetMoviePlayerShortcutsToastTip,
      context: context,
      tone: AppToastTone.info,
    );
  }

  bool _hasExtraShortcut(LogicalKeyboardKey key) {
    final shortcuts = _extraShortcuts;
    if (shortcuts == null || shortcuts.isEmpty) {
      return false;
    }
    return shortcuts.keys.any(
      (activator) => activator.triggers?.contains(key) ?? false,
    );
  }

  void _openShortcutHelp() {
    unawaited(_showShortcutHelpDialog());
  }

  Future<void> _showShortcutHelpDialog() async {
    if (!mounted || _isShortcutHelpOpen) {
      return;
    }
    _isShortcutHelpOpen = true;
    _acquireOverlayLock();
    try {
      await showSakuraDesktopShortcutHelpDialog(
        context,
        canAddMoment: _hasExtraShortcut(LogicalKeyboardKey.keyB),
        canSearchFrame: _hasExtraShortcut(LogicalKeyboardKey.keyS),
        canScrollVolume: _theme.modifyVolumeOnScroll,
      );
    } finally {
      _isShortcutHelpOpen = false;
      _releaseOverlayLock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = _theme;
    final fullscreen = _isFullscreen;
    final overlayPadding =
        theme.padding ??
        (fullscreen ? MediaQuery.paddingOf(context) : EdgeInsets.zero);

    return Theme(
      data: Theme.of(context).copyWith(
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SakuraDesktopShortcutHelpScope(
          openHelp: _openShortcutHelp,
          child: Focus(
            focusNode: VideoStateInheritedWidget.of(
              context,
            ).videoViewParametersNotifier.value.focusNode,
            autofocus: true,
            onKeyEvent: (_, event) => _handleShortcutKey(event)
                ? KeyEventResult.handled
                : KeyEventResult.ignored,
            child: fm.Material(
              type: fm.MaterialType.transparency,
              elevation: 0.0,
              borderOnForeground: false,
              animationDuration: Duration.zero,
              shadowColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _handlePointerDown,
                onPointerUp: _handlePointerUp,
                onPointerCancel: _handlePointerCancel,
                onPointerSignal: theme.modifyVolumeOnScroll
                    ? _handlePointerSignal
                    : null,
                child: GestureDetector(
                  onTapDown: !theme.playAndPauseOnTap ? null : _handleTapDown,
                  onTapUp: !theme.toggleFullscreenOnDoublePress
                      ? null
                      : _handleTapUp,
                  onPanUpdate: theme.modifyVolumeOnScroll
                      ? _handlePanUpdate
                      : null,
                  child: MouseRegion(
                    cursor: theme.hideMouseOnControlsRemoval && !mount
                        ? SystemMouseCursors.none
                        : SystemMouseCursors.basic,
                    onHover: (_) => _showControls(),
                    onEnter: (_) => _showControls(),
                    onExit: (_) {
                      if (!_isInteracting) {
                        _hideControls();
                      }
                    },
                    child: Stack(
                      children: <Widget>[
                        IgnorePointer(
                          ignoring: !visible,
                          child: RepaintBoundary(
                            child: AnimatedOpacity(
                              curve: Curves.easeInOut,
                              opacity: visible ? 1.0 : 0.0,
                              duration: theme.controlsTransitionDuration,
                              onEnd: () {
                                if (!visible && mounted && mount) {
                                  setState(() => mount = false);
                                }
                              },
                              child: Offstage(
                                offstage: !mount,
                                child: TickerMode(
                                  enabled: mount,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.bottomCenter,
                                    children: <Widget>[
                                      if (theme.topButtonBar.isNotEmpty)
                                        Align(
                                          alignment: Alignment.topCenter,
                                          child: FractionallySizedBox(
                                            widthFactor: 1,
                                            heightFactor: 0.2,
                                            child: IgnorePointer(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: <Color>[
                                                      Colors.black.withValues(
                                                        alpha: 0.38,
                                                      ),
                                                      Colors.transparent,
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (theme.bottomButtonBar.isNotEmpty)
                                        Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            widthFactor: 1,
                                            heightFactor: 0.5,
                                            child: IgnorePointer(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: <Color>[
                                                      Colors.transparent,
                                                      Colors.black.withValues(
                                                        alpha: 0.38,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (_hasMountedControlsOnce)
                                        Padding(
                                          padding: overlayPadding,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: <Widget>[
                                              Container(
                                                height: theme.buttonBarHeight,
                                                margin:
                                                    theme.topButtonBarMargin,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.max,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.start,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  children: theme.topButtonBar,
                                                ),
                                              ),
                                              if (theme
                                                  .primaryButtonBar
                                                  .isEmpty)
                                                const Spacer()
                                              else
                                                Expanded(
                                                  child: AnimatedOpacity(
                                                    curve: Curves.easeInOut,
                                                    opacity: _buffering
                                                        ? 0.0
                                                        : 1.0,
                                                    duration: theme
                                                        .controlsTransitionDuration,
                                                    child: Center(
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .center,
                                                        children: theme
                                                            .primaryButtonBar,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              if (theme.displaySeekBar)
                                                Transform.translate(
                                                  offset:
                                                      theme
                                                          .bottomButtonBar
                                                          .isNotEmpty
                                                      ? const Offset(0.0, 16.0)
                                                      : Offset.zero,
                                                  child: MaterialDesktopSeekBar(
                                                    onSeekStart:
                                                        _handleSeekStart,
                                                    onSeekEnd: _handleSeekEnd,
                                                  ),
                                                ),
                                              if (theme
                                                  .bottomButtonBar
                                                  .isNotEmpty)
                                                Container(
                                                  height: theme.buttonBarHeight,
                                                  margin: theme
                                                      .bottomButtonBarMargin,
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.max,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.start,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .center,
                                                    children: [
                                                      for (final control
                                                          in theme
                                                              .bottomButtonBar)
                                                        SakuraDesktopVideoControlsOverlayLockScope(
                                                          acquire:
                                                              _acquireOverlayLock,
                                                          release:
                                                              _releaseOverlayLock,
                                                          child: control,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: Padding(
                            padding: overlayPadding,
                            child: Column(
                              children: <Widget>[
                                Container(
                                  height: theme.buttonBarHeight,
                                  margin: theme.topButtonBarMargin,
                                ),
                                Expanded(
                                  child: Center(
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                        begin: 0.0,
                                        end: _buffering ? 1.0 : 0.0,
                                      ),
                                      duration:
                                          theme.controlsTransitionDuration,
                                      builder: (context, value, child) {
                                        if (value <= 0.0) {
                                          return const SizedBox.shrink();
                                        }
                                        return Opacity(
                                          opacity: value,
                                          child:
                                              theme.bufferingIndicatorBuilder
                                                  ?.call(context) ??
                                              child!,
                                        );
                                      },
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: theme.buttonBarHeight,
                                  margin: theme.bottomButtonBarMargin,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_theme.modifyVolumeOnScroll) {
      return;
    }
    if (event.scrollDelta.dy == 0) {
      return;
    }
    final delta = event.scrollDelta.dy > 0 ? -5.0 : 5.0;
    final volume = _controller.player.state.volume + delta;
    _controller.player.setVolume(volume.clamp(0.0, 100.0));
  }

  void _handleTapDown(TapDownDetails details) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) {
      return;
    }
    final localPosition = renderObject.globalToLocal(details.globalPosition);
    const tapPadding = 10.0;
    final bottomControlsOffset =
        (_theme.padding?.bottom ?? 0.0) +
        _theme.bottomButtonBarMargin.vertical +
        (_theme.bottomButtonBar.isNotEmpty ? _theme.buttonBarHeight : 0.0);
    if (!mount ||
        localPosition.dy <
            renderObject.size.height - bottomControlsOffset - tapPadding) {
      _controller.player.playOrPause();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    final now = DateTime.now();
    if (now.difference(_lastTap) < const Duration(milliseconds: 400)) {
      _toggleFullscreen();
    }
    _lastTap = now;
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_theme.modifyVolumeOnScroll || details.delta.dy == 0) {
      return;
    }
    final delta = details.delta.dy > 0 ? -5.0 : 5.0;
    final volume = _controller.player.state.volume + delta;
    _controller.player.setVolume(volume.clamp(0.0, 100.0));
  }
}
