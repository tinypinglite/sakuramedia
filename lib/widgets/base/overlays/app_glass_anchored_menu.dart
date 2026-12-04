import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

typedef AppGlassAnchoredMenuTriggerBuilder =
    Widget Function(BuildContext context, bool isOpen, VoidCallback toggle);
typedef AppGlassAnchoredMenuContentBuilder =
    Widget Function(BuildContext context, VoidCallback close);

/// 控制已插入的锚定菜单；用于侧栏收起等外部场景强制关闭。
class AppGlassAnchoredMenuController {
  _AppGlassAnchoredMenuState? _state;

  bool get isOpen => _state?._isOpen ?? false;

  void close() => _state?._removeOverlay();
}

/// 紧凑的锚定下拉菜单。
///
/// 触发器由调用方提供；面板统一使用 [AppSurface]，行项目建议使用
/// [AppGlassMenuRow]。菜单宽度跟随触发器，空间不足时自动向上展开，内容超过
/// 可用高度时在面板内滚动。
class AppGlassAnchoredMenu extends StatefulWidget {
  const AppGlassAnchoredMenu({
    super.key,
    required this.triggerBuilder,
    required this.contentBuilder,
    this.controller,
    this.panelKey,
    this.width,
    this.minWidth = 160,
    this.maxWidth = 320,
    this.estimatedHeight = 240,
    this.maxHeight,
    this.borderRadius,
    this.surfaceStyle,
    this.gap = 4,
    this.wrapInScrollView = true,
    this.openOnHover = false,
    this.onOpen,
    this.onClose,
  });

  final AppGlassAnchoredMenuTriggerBuilder triggerBuilder;
  final AppGlassAnchoredMenuContentBuilder contentBuilder;
  final AppGlassAnchoredMenuController? controller;
  final Key? panelKey;
  final double? width;
  final double minWidth;
  final double maxWidth;
  final double estimatedHeight;
  final double? maxHeight;
  final BorderRadius? borderRadius;
  final AppSurfaceStyle? surfaceStyle;
  final double gap;
  final bool wrapInScrollView;

  /// 鼠标进入触发器时直接打开，移出触发器和面板后延迟关闭。
  ///
  /// 仅用于播放器等明确的桌面 hover 菜单；普通操作菜单仍保持点击打开。
  final bool openOnHover;

  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  State<AppGlassAnchoredMenu> createState() => _AppGlassAnchoredMenuState();
}

class _AppGlassAnchoredMenuState extends State<AppGlassAnchoredMenu> {
  static const double _screenInset = 16;
  static const Duration _hoverCloseDelay = Duration(milliseconds: 80);

  final LayerLink _layerLink = LayerLink();
  final GlobalKey _triggerKey = GlobalKey();
  final GlobalKey _panelKey = GlobalKey();
  final OverlayPortalController _overlayController = OverlayPortalController();
  final FocusScopeNode _menuFocusScopeNode = FocusScopeNode(
    debugLabel: 'AppGlassAnchoredMenu',
  );

  Timer? _hoverCloseTimer;
  Offset? _lastHoverPosition;
  bool _isOpen = false;
  bool _opensUpward = false;
  double _menuWidth = 0;
  double _menuMaxHeight = 0;
  double _horizontalOffset = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant AppGlassAnchoredMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._state = null;
      widget.controller?._state = this;
    }
    if (oldWidget.openOnHover && !widget.openOnHover) {
      _hoverCloseTimer?.cancel();
      _lastHoverPosition = null;
    }
  }

  @override
  void dispose() {
    _hoverCloseTimer?.cancel();
    if (widget.controller?._state == this) {
      widget.controller?._state = null;
    }
    _isOpen = false;
    _menuFocusScopeNode.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_overlayController.isShowing) {
      _removeOverlay();
      return;
    }
    _showOverlay();
  }

  void _showOverlay({bool requestFocus = true}) {
    if (!mounted || _overlayController.isShowing) {
      return;
    }
    final triggerRect = _globalRectOf(_triggerKey);
    if (triggerRect == null) {
      return;
    }

    final viewport = MediaQuery.sizeOf(context);
    final availableWidth = math.max(80.0, viewport.width - _screenInset * 2);
    final resolvedMaxWidth = math.min(widget.maxWidth, availableWidth);
    final resolvedMinWidth = math.min(widget.minWidth, resolvedMaxWidth);
    _menuWidth = (widget.width ?? triggerRect.width)
        .clamp(resolvedMinWidth, resolvedMaxWidth)
        .toDouble();
    final maxLeft = math.max(
      _screenInset,
      viewport.width - _screenInset - _menuWidth,
    );
    _horizontalOffset =
        triggerRect.left.clamp(_screenInset, maxLeft).toDouble() -
        triggerRect.left;

    final maxAllowedHeight =
        widget.maxHeight ??
        (widget.wrapInScrollView ? viewport.height * 0.65 : viewport.height);
    final desiredHeight = math.min(widget.estimatedHeight, maxAllowedHeight);
    final spaceBelow = viewport.height - triggerRect.bottom - _screenInset;
    final spaceAbove = triggerRect.top - _screenInset;
    _opensUpward =
        spaceBelow < desiredHeight + widget.gap && spaceAbove > spaceBelow;
    final availableHeight = math.max(
      80.0,
      (_opensUpward ? spaceAbove : spaceBelow) - widget.gap,
    );
    _menuMaxHeight = math.min(maxAllowedHeight, availableHeight);

    _overlayController.show();
    setState(() => _isOpen = true);
    if (requestFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _overlayController.isShowing) {
          _menuFocusScopeNode.requestFocus();
        }
      });
    }
    widget.onOpen?.call();
  }

  void _keepHoverOpen(PointerEvent event) {
    _lastHoverPosition = event.position;
    _hoverCloseTimer?.cancel();
  }

  void _handleHoverExit(PointerExitEvent event) {
    _lastHoverPosition = event.position;
    _scheduleHoverClose();
  }

  void _handleOverlayHover(PointerHoverEvent event) {
    _lastHoverPosition = event.position;
    if (_isHoverPositionInsideMenu()) {
      _hoverCloseTimer?.cancel();
    } else {
      _scheduleHoverClose();
    }
  }

  void _scheduleHoverClose() {
    if (!widget.openOnHover || !_overlayController.isShowing) {
      return;
    }
    if (_hoverCloseTimer?.isActive ?? false) {
      return;
    }
    _hoverCloseTimer = Timer(_hoverCloseDelay, () {
      _hoverCloseTimer = null;
      if (!mounted ||
          !_overlayController.isShowing ||
          _isHoverPositionInsideMenu()) {
        return;
      }
      _removeOverlay();
    });
  }

  Rect? _globalRectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      return null;
    }
    return box.localToGlobal(Offset.zero) & box.size;
  }

  bool _isHoverPositionInsideMenu() {
    final position = _lastHoverPosition;
    if (position == null) {
      return false;
    }
    final triggerRect = _globalRectOf(_triggerKey);
    final panelRect = _globalRectOf(_panelKey);
    if (triggerRect != null && triggerRect.inflate(1).contains(position)) {
      return true;
    }
    if (panelRect != null && panelRect.inflate(1).contains(position)) {
      return true;
    }
    final bridgeRect = _hoverBridgeRect(triggerRect, panelRect);
    return bridgeRect?.inflate(1).contains(position) ?? false;
  }

  Rect? _hoverBridgeRect(Rect? triggerRect, Rect? panelRect) {
    if (triggerRect == null || panelRect == null) {
      return null;
    }
    final overlapLeft = math.max(triggerRect.left, panelRect.left);
    final overlapRight = math.min(triggerRect.right, panelRect.right);
    if (overlapRight <= overlapLeft) {
      return null;
    }
    if (panelRect.bottom <= triggerRect.top) {
      return Rect.fromLTRB(
        overlapLeft,
        panelRect.bottom,
        overlapRight,
        triggerRect.top,
      );
    }
    if (panelRect.top >= triggerRect.bottom) {
      return Rect.fromLTRB(
        overlapLeft,
        triggerRect.bottom,
        overlapRight,
        panelRect.top,
      );
    }
    return null;
  }

  Widget _buildOverlay(BuildContext context) {
    final body = widget.contentBuilder(context, _removeOverlay);
    final panel = FocusScope(
      node: _menuFocusScopeNode,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _removeOverlay();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        type: MaterialType.transparency,
        child: AppSurface(
          key: widget.panelKey,
          width: _menuWidth,
          borderRadius: widget.borderRadius ?? context.appRadius.mdBorder,
          role: AppSurfaceRole.popover,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: _menuMaxHeight),
            child: widget.wrapInScrollView
                ? SingleChildScrollView(primary: false, child: body)
                : body,
          ),
        ),
      ),
    );
    final styledPanel = widget.surfaceStyle == null
        ? panel
        : AppSurfaceStyleScope(style: widget.surfaceStyle!, child: panel);

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: _BarrierExcludeRect(
            excludeRectResolver: () => _globalRectOf(_triggerKey),
            child: MouseRegion(
              opaque: false,
              onHover: widget.openOnHover ? _handleOverlayHover : null,
              onExit: widget.openOnHover ? _handleHoverExit : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _removeOverlay,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          targetAnchor: _opensUpward ? Alignment.topLeft : Alignment.bottomLeft,
          followerAnchor: _opensUpward
              ? Alignment.bottomLeft
              : Alignment.topLeft,
          offset: Offset(
            _horizontalOffset,
            _opensUpward ? -widget.gap : widget.gap,
          ),
          child: MouseRegion(
            key: _panelKey,
            onEnter: widget.openOnHover ? _keepHoverOpen : null,
            onExit: widget.openOnHover ? _handleHoverExit : null,
            child: styledPanel,
          ),
        ),
      ],
    );
  }

  void _removeOverlay({bool notify = true, bool callOnClose = true}) {
    if (!mounted || !_overlayController.isShowing) {
      return;
    }
    _overlayController.hide();
    _hoverCloseTimer?.cancel();
    _lastHoverPosition = null;
    _menuFocusScopeNode.unfocus();
    if (notify) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
    if (callOnClose) {
      widget.onClose?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _overlayController,
      overlayChildBuilder: _buildOverlay,
      child: CompositedTransformTarget(
        link: _layerLink,
        child: MouseRegion(
          onEnter: widget.openOnHover
              ? (event) {
                  _keepHoverOpen(event);
                  _showOverlay(requestFocus: false);
                }
              : null,
          onExit: widget.openOnHover ? _handleHoverExit : null,
          onHover: widget.openOnHover ? _keepHoverOpen : null,
          child: KeyedSubtree(
            key: _triggerKey,
            child: widget.triggerBuilder(context, _isOpen, _toggle),
          ),
        ),
      ),
    );
  }
}

/// 遮罩层排除触发器区域，让二次点击触发器直接透传并走 toggle 收起。
class _BarrierExcludeRect extends SingleChildRenderObjectWidget {
  const _BarrierExcludeRect({
    required this.excludeRectResolver,
    required super.child,
  });

  final Rect? Function() excludeRectResolver;

  @override
  _RenderBarrierExcludeRect createRenderObject(BuildContext context) {
    return _RenderBarrierExcludeRect(excludeRectResolver);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBarrierExcludeRect renderObject,
  ) {
    renderObject.excludeRectResolver = excludeRectResolver;
  }
}

class _RenderBarrierExcludeRect extends RenderProxyBox {
  _RenderBarrierExcludeRect(this.excludeRectResolver);

  Rect? Function() excludeRectResolver;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final excludeRect = excludeRectResolver();
    if (excludeRect != null && excludeRect.contains(localToGlobal(position))) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}

/// 玻璃锚定菜单与底部操作表共用的标准行。
///
/// 行本身不画 hover；按压反馈由 [AppInteractiveSurface] 统一处理。
class AppGlassMenuRow extends StatelessWidget {
  const AppGlassMenuRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.selected = false,
    this.showCheckmark = false,
    this.enabled = true,
    this.onTap,
    this.minHeight = 36,
    this.padding,
    this.titleStyle,
    this.subtitleMaxLines = 1,
    this.focusRing = true,
    this.backgroundColor,
    this.borderRadius,
    this.backgroundAnimationDuration,
    this.onHoverChanged,
    this.onPressedChanged,
    this.pressedOpacity = 0.7,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool showCheckmark;
  final bool enabled;
  final VoidCallback? onTap;
  final double minHeight;
  final EdgeInsetsGeometry? padding;
  final TextStyle? titleStyle;
  final int subtitleMaxLines;
  final bool focusRing;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final Duration? backgroundAnimationDuration;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onPressedChanged;
  final double pressedOpacity;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final resolvedTitleStyle =
        titleStyle ??
        context.appText.body.copyWith(
          fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
          color: context.appTextPalette.colorFor(
            !enabled
                ? AppTextTone.muted
                : selected
                ? AppTextTone.accent
                : AppTextTone.primary,
          ),
        );

    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding:
            padding ??
            EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
        child: Row(
          children: <Widget>[
            if (leading != null) ...[leading!, SizedBox(width: spacing.sm)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DefaultTextStyle.merge(
                    style: resolvedTitleStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: context.appText.captionMuted,
                      maxLines: subtitleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[SizedBox(width: spacing.sm), trailing!],
            if (showCheckmark && selected)
              Padding(
                padding: EdgeInsets.only(left: spacing.xs),
                child: Icon(
                  Icons.check_rounded,
                  size: context.appComponentTokens.iconSizeSm,
                  color: colors.selectionBorder,
                ),
              ),
          ],
        ),
      ),
    );

    return Semantics(
      button: enabled && onTap != null,
      enabled: enabled,
      selected: showCheckmark ? selected : null,
      child: AppInteractiveSurface(
        enabled: enabled,
        onTap: enabled ? onTap : null,
        onHoverChanged: onHoverChanged,
        onPressedChanged: onPressedChanged,
        pressedOpacity: pressedOpacity,
        focusRing: focusRing,
        focusRingRadius: borderRadius ?? context.appRadius.smBorder,
        child: AnimatedContainer(
          duration: backgroundAnimationDuration ?? Duration.zero,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color:
                backgroundColor ??
                (selected ? colors.surfaceMuted : Colors.transparent),
            borderRadius: borderRadius ?? context.appRadius.smBorder,
          ),
          child: row,
        ),
      ),
    );
  }
}
