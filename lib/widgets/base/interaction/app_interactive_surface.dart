import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_focus_ring.dart';

/// 全项目统一的**交互态表面**：所有可点元素都应经过它，不要各自写 `InkWell`。
///
/// 三条设计约束，改之前先读：
///
/// 1. **不用 Material 涟漪。** 国内主流按下反馈不是水波纹；`material_ui` 在
///    `useMaterial3` 下默认会画 InkRipple / InkSparkle，这里统一用
///    [NoSplash.splashFactory] 关掉。
/// 2. **默认没有 hover / 按下底色。** 桌面 hover 默认不做任何视觉变化——
///    移动端没有 hover，两端保持一致，可点性提示默认只有鼠标手型和 tooltip；
///    需要可见 hover 的调用方通过 [onHoverChanged] 自行绘制背景，不要打开
///    InkWell 自带的高亮。按下也不叠 "底下一块灰"，叠底色在浅色背景上会像
///    "选中态"而不是"按下"。
/// 3. **按下 = 整体变淡。** 走 [pressedOpacity] 的整体透明度（默认 0.7，
///    同国内移动端主流与微信默认按压值）。调用方画在 child 上的选中态底色
///    会跟着一起变淡，不会被盖掉。
class AppInteractiveSurface extends StatefulWidget {
  const AppInteractiveSurface({
    super.key,
    required this.child,
    this.onTap,
    this.onTapDown,
    this.onLongPress,
    this.onSecondaryTap,
    this.onHoverChanged,
    this.onFocusChanged,
    this.onPressedChanged,
    this.enabled = true,
    this.pressedOpacity = 0.7,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.focusRing = true,
    this.focusRingRadius,
    this.focusRingColor,
    this.focusNode,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;

  /// 鼠标进入/离开时回调；默认不绘制 hover 底色，需要可见 hover 的调用方
  /// 自行根据状态绘制背景。
  final ValueChanged<bool>? onHoverChanged;

  /// 键盘焦点变化；需要 hover/focus 同款浮层的调用方使用。
  final ValueChanged<bool>? onFocusChanged;

  /// 按下态变化；需要自行绘制按下动画的调用方使用。
  final ValueChanged<bool>? onPressedChanged;

  /// false 时不可点、无反馈；"视觉禁用"（降透明度、换前景色）由调用方决定。
  final bool enabled;

  /// 按下时整体透明度。默认 0.7：能看出"整个元素一起变淡"，又明显轻于
  /// 禁用态（0.56）。数值越小按下越重。
  final double pressedOpacity;

  final String? semanticLabel;
  final bool excludeFromSemantics;

  /// 键盘聚焦时是否绘制 2px 焦点环。默认开启。
  final bool focusRing;

  /// 焦点环圆角；不传时使用主题的小圆角。
  final BorderRadius? focusRingRadius;
  final Color? focusRingColor;

  /// 可选外部焦点节点；不传时由 InkWell 自持。
  final FocusNode? focusNode;

  /// 是否在首帧自动获取焦点；电视端进入页面时给首个可点元素使用。
  final bool autofocus;

  @override
  State<AppInteractiveSurface> createState() => _AppInteractiveSurfaceState();
}

class _AppInteractiveSurfaceState extends State<AppInteractiveSurface> {
  bool _pressed = false;
  bool _focused = false;

  void _handleFocusChange(bool focused) {
    if (_focused == focused) {
      return;
    }
    setState(() => _focused = focused);
    widget.onFocusChanged?.call(focused);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final interactive =
        widget.enabled &&
        (widget.onTap != null ||
            widget.onLongPress != null ||
            widget.onSecondaryTap != null);
    if (!interactive ||
        widget.onTap == null ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.space)) {
      return KeyEventResult.ignored;
    }
    widget.onTap!();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final interactive =
        widget.enabled &&
        (widget.onTap != null ||
            widget.onLongPress != null ||
            widget.onSecondaryTap != null);

    Widget surface = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: interactive ? widget.onTap : null,
          onTapDown: interactive ? widget.onTapDown : null,
          // 长按统一补一次轻触感（移动端长按进多选/弹菜单的高频入口）。
          onLongPress: interactive && widget.onLongPress != null
              ? () {
                  triggerSelectionHaptic();
                  widget.onLongPress!();
                }
              : null,
          onSecondaryTap: interactive ? widget.onSecondaryTap : null,
          onHover: interactive ? widget.onHoverChanged : null,
          onHighlightChanged: interactive
              ? (highlighted) {
                  if (_pressed != highlighted) {
                    setState(() => _pressed = highlighted);
                    widget.onPressedChanged?.call(highlighted);
                  }
                }
              : null,
          mouseCursor: interactive
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          // InkWell 自带的 ink 反馈全部关掉，按下视觉统一由 Opacity 表达。
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          hoverDuration: Duration.zero,
          focusColor: Colors.transparent,
          canRequestFocus: interactive && widget.onTap != null,
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          onFocusChange: interactive ? _handleFocusChange : null,
          excludeFromSemantics: widget.excludeFromSemantics,
          child: AppPressOpacity(
            pressed: _pressed,
            pressedOpacity: widget.pressedOpacity,
            child: widget.child,
          ),
        ),
      ),
    );

    final resolvedLabel = widget.semanticLabel;
    if (resolvedLabel != null && resolvedLabel.isNotEmpty) {
      surface = Semantics(button: true, label: resolvedLabel, child: surface);
    }
    return AppFocusRing(
      focused: interactive && widget.focusRing && _focused,
      borderRadius: widget.focusRingRadius ?? context.appRadius.smBorder,
      color: widget.focusRingColor,
      child: surface,
    );
  }
}

/// 惰性按压透明度包装：静息态（`opacity == 1.0`）走 [RenderOpacity] 零离屏合成路径，
/// 不分配 [AnimationController] 也不推入常驻 `OpacityLayer`；仅在真实按下期间驱动 80ms 过渡。
class AppPressOpacity extends StatefulWidget {
  const AppPressOpacity({
    super.key,
    required this.pressed,
    required this.child,
    this.pressedOpacity = 0.7,
  });

  final bool pressed;
  final double pressedOpacity;
  final Widget child;

  @override
  State<AppPressOpacity> createState() => _AppPressOpacityState();
}

class _AppPressOpacityState extends State<AppPressOpacity>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 80);

  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.pressed && widget.pressedOpacity < 1) {
      _ensureController().value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant AppPressOpacity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressed == widget.pressed) {
      return;
    }
    if (widget.pressed) {
      if (widget.pressedOpacity < 1) {
        _ensureController().forward();
      }
    } else {
      _controller?.reverse();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  AnimationController _ensureController() {
    return _controller ??= AnimationController(vsync: this, duration: _duration)
      ..addListener(_handleTick);
  }

  void _handleTick() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final double opacity;
    if (controller == null || controller.value <= 0) {
      opacity = 1;
    } else {
      final t = Curves.easeOut.transform(controller.value);
      opacity = 1 - (1 - widget.pressedOpacity) * t;
    }
    return Opacity(opacity: opacity, child: widget.child);
  }
}
