import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';

/// 播放页通用的左右分栏布局（默认左 72% 播放器 / 右 28% 面板）。
///
/// [collapsible] 时右上角常显收起/展开开关；展开后可用分隔条拖拽调节宽度，
/// 并支持 [collapseWhenPortrait] 在竖屏时自动收起面板。
class PlayerSplitLayout extends StatefulWidget {
  const PlayerSplitLayout({
    super.key,
    required this.left,
    required this.right,
    this.controller,
    this.leftBackgroundColor,
    this.dividerHandleBuffer = 0,
    this.collapsible = true,
    this.panelAvailable = true,
    this.collapseWhenPortrait = false,
  });

  final Widget left;
  final Widget right;
  final MultiSplitViewController? controller;
  final Color? leftBackgroundColor;
  final double dividerHandleBuffer;
  final bool collapsible;
  final bool panelAvailable;
  final bool collapseWhenPortrait;

  @override
  State<PlayerSplitLayout> createState() => _PlayerSplitLayoutState();
}

class _PlayerSplitLayoutState extends State<PlayerSplitLayout>
    with SingleTickerProviderStateMixin {
  static const Duration _animationDuration = Duration(milliseconds: 220);
  static const Curve _animationCurve = Curves.easeOutCubic;
  static const double _collapsedFlexThreshold = 0.0001;
  static const double _rememberedFlexFloor = 0.04;
  static const double _minPanelContentWidth = 48;
  static const double _defaultPanelFlex = 0.28;

  late final MultiSplitViewController _controller;
  late final bool _ownsController;
  late final AnimationController _animationController;
  double _animationBeginFlex = 0;
  double _animationEndFlex = 0;
  double _rememberedPanelFlex = _defaultPanelFlex;
  bool _expanded = true;
  bool? _lastPortraitViewport;

  double get _panelFlex => _controller.areas[1].flex ?? 0;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        MultiSplitViewController(
          areas: <Area>[
            Area(flex: 1 - _defaultPanelFlex),
            Area(flex: _defaultPanelFlex),
          ],
        );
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
  void didUpdateWidget(covariant PlayerSplitLayout oldWidget) {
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
    if (_ownsController) {
      _controller.dispose();
    }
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
                controller: _controller,
                axis: Axis.horizontal,
                builder: (context, area) => area.index == 0
                    ? ClipRRect(
                        borderRadius: context.appRadius.lgBorder,
                        child: ColoredBox(
                          color:
                              widget.leftBackgroundColor ??
                              context.appColors.movieDetailHeroBackgroundStart,
                          child: widget.left,
                        ),
                      )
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
            child: Container(
              decoration: BoxDecoration(
                color: context.appColors.surfaceCard,
                borderRadius: context.appRadius.xsBorder,
                border: Border.all(color: context.appColors.borderSubtle),
              ),
              child: widget.right,
            ),
          ),
        );
      },
    );
  }

  Widget _buildToggleOverlay(BuildContext context, double available) {
    final overlayTokens = context.appOverlayTokens;
    final button = AppIconButton(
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
      listenable: _controller,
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
