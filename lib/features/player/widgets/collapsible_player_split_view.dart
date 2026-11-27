import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';

typedef PlayerSplitPanelBuilder = Widget Function(BuildContext context);

/// 播放页通用的左右分栏布局（自持 [MultiSplitViewController]，左 72% 播放器 / 右 28% 面板）。
class PlayerSplitLayout extends StatefulWidget {
  const PlayerSplitLayout({
    super.key,
    required this.left,
    required this.right,
    required this.handleKey,
    required this.leftPanelKey,
    required this.rightPanelKey,
    this.leftBackgroundColor,
    this.dividerHandleBuffer = 0,
    this.collapsible = true,
    this.panelAvailable = true,
    this.collapseWhenPortrait = false,
  });

  PlayerSplitLayout.collection({
    super.key,
    required String keyPrefix,
    required this.left,
    required this.right,
    this.dividerHandleBuffer = 0,
    this.collapsible = true,
    this.panelAvailable = true,
    this.collapseWhenPortrait = false,
  }) : handleKey = Key('$keyPrefix-panel-handle'),
       leftPanelKey = Key('$keyPrefix-play-left-panel'),
       rightPanelKey = Key('$keyPrefix-play-filmstrip-panel'),
       leftBackgroundColor = Colors.black;

  final Widget left;
  final Widget right;
  final Key handleKey;
  final Key leftPanelKey;
  final Key rightPanelKey;
  final Color? leftBackgroundColor;
  final double dividerHandleBuffer;
  final bool collapsible;
  final bool panelAvailable;
  final bool collapseWhenPortrait;

  @override
  State<PlayerSplitLayout> createState() => _PlayerSplitLayoutState();
}

class _PlayerSplitLayoutState extends State<PlayerSplitLayout> {
  late final MultiSplitViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MultiSplitViewController(
      areas: <Area>[Area(flex: 0.72), Area(flex: 0.28)],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CollapsiblePlayerSplitView(
      controller: _controller,
      dividerHandleBuffer: widget.dividerHandleBuffer,
      collapsible: widget.collapsible,
      panelAvailable: widget.panelAvailable,
      collapseWhenPortrait: widget.collapseWhenPortrait,
      handleKey: widget.handleKey,
      leftBuilder: (context) => ClipRRect(
        key: widget.leftPanelKey,
        borderRadius: context.appRadius.lgBorder,
        child: ColoredBox(
          color:
              widget.leftBackgroundColor ??
              context.appColors.movieDetailHeroBackgroundStart,
          child: widget.left,
        ),
      ),
      rightBuilder: (context) => Container(
        key: widget.rightPanelKey,
        decoration: BoxDecoration(
          color: context.appColors.surfaceCard,
          borderRadius: context.appRadius.xsBorder,
          border: Border.all(color: context.appColors.borderSubtle),
        ),
        child: widget.right,
      ),
    );
  }
}

/// 播放器左右分栏的共享壳：桌面与移动端默认都展开右面板；[collapsible] 时右上角
/// 常显一个纯图标开关（与顶栏返回/信息按钮同一行），点击收起/展开，展开后仍可用
/// 分隔条拖拽调节宽度。
class CollapsiblePlayerSplitView extends StatefulWidget {
  const CollapsiblePlayerSplitView({
    super.key,
    required this.controller,
    required this.leftBuilder,
    required this.rightBuilder,
    this.dividerHandleBuffer = 0,
    this.collapsible = false,
    this.panelAvailable = true,
    this.handleKey,
    this.defaultPanelFlex = 0.28,
    this.collapseWhenPortrait = false,
  });

  final MultiSplitViewController controller;
  final PlayerSplitPanelBuilder leftBuilder;
  final PlayerSplitPanelBuilder rightBuilder;
  final double dividerHandleBuffer;
  final bool collapsible;
  final bool panelAvailable;
  final Key? handleKey;
  final double defaultPanelFlex;
  final bool collapseWhenPortrait;

  @override
  State<CollapsiblePlayerSplitView> createState() =>
      _CollapsiblePlayerSplitViewState();
}

class _CollapsiblePlayerSplitViewState extends State<CollapsiblePlayerSplitView>
    with SingleTickerProviderStateMixin {
  static const Duration _animationDuration = Duration(milliseconds: 220);
  static const Curve _animationCurve = Curves.easeOutCubic;
  static const double _collapsedFlexThreshold = 0.0001;
  static const double _rememberedFlexFloor = 0.04;
  static const double _minPanelContentWidth = 48;

  late final AnimationController _animationController;
  double _animationBeginFlex = 0;
  double _animationEndFlex = 0;
  double _rememberedPanelFlex = 0.28;
  bool _expanded = true;
  bool? _lastPortraitViewport;

  MultiSplitViewController get _controller => widget.controller;
  double get _panelFlex => _controller.areas[1].flex ?? 0;

  @override
  void initState() {
    super.initState();
    _rememberedPanelFlex = widget.defaultPanelFlex;
    _animationController = AnimationController(
      vsync: this,
      duration: _animationDuration,
    )..addListener(_applyFlexAnimationTick);
    if (!widget.panelAvailable) {
      _controller.areas[1].flex = 0;
    } else if (_panelFlex >= _rememberedFlexFloor) {
      _rememberedPanelFlex = _panelFlex;
    }
    _expanded = _panelFlex > _collapsedFlexThreshold;
    _controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant CollapsiblePlayerSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.panelAvailable && _expanded) {
      _animatePanelFlexTo(0);
    }
    if (!widget.collapseWhenPortrait) {
      _lastPortraitViewport = null;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    _animationController.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    final flex = _panelFlex;
    if (!_animationController.isAnimating && flex >= _rememberedFlexFloor) {
      _rememberedPanelFlex = flex;
    }
    final expanded = flex > _collapsedFlexThreshold;
    if (expanded != _expanded) {
      _expanded = expanded;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _applyFlexAnimationTick() {
    final progress = _animationCurve.transform(_animationController.value);
    _controller.areas[1].flex =
        _animationBeginFlex +
        (_animationEndFlex - _animationBeginFlex) * progress;
  }

  void _animatePanelFlexTo(double target) {
    final from = _panelFlex;
    if ((from - target).abs() < _collapsedFlexThreshold) {
      _animationBeginFlex = target;
      _animationEndFlex = target;
      _controller.areas[1].flex = target;
      return;
    }
    _animationBeginFlex = from;
    _animationEndFlex = target;
    _animationController.forward(from: 0);
  }

  void _collapseImmediately() {
    if (!_expanded) {
      return;
    }
    _animationController.stop();
    _animationBeginFlex = 0;
    _animationEndFlex = 0;
    _controller.areas[1].flex = 0;
  }

  void _handleViewportConstraints(BoxConstraints constraints) {
    if (!widget.collapseWhenPortrait) {
      return;
    }
    final isPortrait = constraints.maxHeight > constraints.maxWidth;
    final wasPortrait = _lastPortraitViewport;
    _lastPortraitViewport = isPortrait;
    if (!isPortrait || wasPortrait != false) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.collapseWhenPortrait) {
        return;
      }
      _collapseImmediately();
    });
  }

  void _togglePanel() {
    if (_animationController.isAnimating) {
      _animatePanelFlexTo(
        _animationEndFlex > _collapsedFlexThreshold ? 0 : _rememberedPanelFlex,
      );
      return;
    }
    if (_panelFlex > _collapsedFlexThreshold) {
      if (_panelFlex >= _rememberedFlexFloor) {
        _rememberedPanelFlex = _panelFlex;
      }
      _animatePanelFlexTo(0);
      return;
    }
    _animatePanelFlexTo(_rememberedPanelFlex);
  }

  double _panelPixelWidth(double flex, double available) {
    final otherFlex = _controller.areas[0].flex ?? 1;
    final totalFlex = otherFlex + flex;
    if (totalFlex <= 0) {
      return 0;
    }
    return available * flex / totalFlex;
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final showToggle = widget.collapsible && widget.panelAvailable;
    return MultiSplitViewTheme(
      data: MultiSplitViewThemeData(
        dividerThickness: spacing.xs,
        dividerHandleBuffer: widget.dividerHandleBuffer,
        dividerPainter: DividerPainters.grooved1(
          color: context.appColors.borderSubtle,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          _handleViewportConstraints(constraints);
          final available = math.max(constraints.maxWidth - spacing.xs, 0.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              MultiSplitView(
                controller: widget.controller,
                axis: Axis.horizontal,
                builder: (context, area) => area.index == 0
                    ? widget.leftBuilder(context)
                    : _expanded
                    ? _buildClippedPanel(context, available)
                    : const SizedBox.shrink(),
              ),
              if (showToggle)
                Positioned.fill(child: _buildToggleOverlay(context, available)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildClippedPanel(BuildContext context, double available) {
    final contentWidth = math.max(
      _panelPixelWidth(
        _animationController.isAnimating ? _rememberedPanelFlex : _panelFlex,
        available,
      ),
      _minPanelContentWidth,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, contentWidth);
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: width,
            maxWidth: width,
            minHeight: constraints.minHeight,
            maxHeight: constraints.maxHeight,
            child: widget.rightBuilder(context),
          ),
        );
      },
    );
  }

  Widget _buildToggleOverlay(BuildContext context, double available) {
    final overlayTokens = context.appOverlayTokens;
    final button = AppIconButton(
      key: widget.handleKey,
      size: AppIconButtonSize.regular,
      iconColor: context.appTextPalette.onMedia,
      semanticLabel: _expanded
          ? AppLocalizations.of(context).widgetMediaThumbnailPanelCollapse
          : AppLocalizations.of(context).widgetMediaThumbnailPanelExpand,
      onPressed: _togglePanel,
      icon: Icon(
        _expanded ? Icons.chevron_right_rounded : Icons.grid_view_rounded,
        size: context.appComponentTokens.iconSizeSm,
        shadows: <Shadow>[
          Shadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 8),
        ],
      ),
    );
    return ListenableBuilder(
      listenable: widget.controller,
      child: button,
      builder: (context, child) {
        final spacing = context.appSpacing;
        final panelWidth = _panelPixelWidth(_panelFlex, available);
        return Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: EdgeInsets.only(
              top: overlayTokens.playerBackOverlayTop,
              right:
                  panelWidth +
                  spacing.xs +
                  overlayTokens.playerControlBarHorizontalInset,
            ),
            child: child,
          ),
        );
      },
    );
  }
}
