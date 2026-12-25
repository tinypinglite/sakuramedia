import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart'
    show appCompactIconButtonSize;
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

/// 封面卡片的桌面悬停披露层：收起态只显示封面，指针悬停时底部渐显压暗层、
/// 信息自下而上淡入。
///
/// 与 `MovieSummaryCard` 的悬停范式一致：180ms ease-out；压暗渐变（黑 0.44 →
/// 0.72 + 1px 顶部高光）保证白字在任意封面上可读；系统开启「减弱动态效果」时
/// 退化为瞬时切换。触摸端没有 hover，收起态面板不进树、不参与命中测试，不挡
/// 整卡点击；选择模式等场景由 [enabled] 关闭展开。
class AppCoverHoverInfo extends StatefulWidget {
  const AppCoverHoverInfo({
    super.key,
    required this.cover,
    required this.infoBuilder,
    this.collapsedOverlay,
    this.overlaysBuilder,
    this.enabled = true,
  });

  /// 收起态内容（封面）。悬停时整体轻微放大。
  final Widget cover;

  /// 悬停展开的底部信息面板内容。
  final WidgetBuilder infoBuilder;

  /// 收起态前景层（如影片番号、女优名字）：不随封面缩放，悬停展开时淡出并
  /// 从树上移除，避免与底部信息面板的文字重复。
  final Widget? collapsedOverlay;

  /// 常驻前景角标/操作层：不随封面缩放、也不随悬停淡出，且留在同一 [MouseRegion]
  /// 内，避免鼠标移到角标按钮上时触发卡片悬停退出。
  final List<Widget> Function(BuildContext context, BoxConstraints constraints)?
  overlaysBuilder;

  /// 是否允许悬停展开（选择模式下传 `false`）。
  final bool enabled;

  /// 悬停时封面推近的幅度。网格 gutter ≥ 16，1.03 不会压到相邻卡片。
  static const double _coverScale = 1.03;

  /// 展开/收起的过渡时长：短到不打断扫视，长得足以看清内容。
  static const Duration _duration = Duration(milliseconds: 180);

  @override
  State<AppCoverHoverInfo> createState() => _AppCoverHoverInfoState();
}

final Expando<_CoverScrollFrameFlag> _coverScrollFlags =
    Expando<_CoverScrollFrameFlag>('AppCoverHoverScrollFlag');

class _CoverScrollFrameFlag {
  _CoverScrollFrameFlag(ScrollPosition position) {
    position.addListener(() {
      if (scrolledThisFrame) return;
      scrolledThisFrame = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        scheduleMicrotask(() => scrolledThisFrame = false);
      });
    });
  }

  bool scrolledThisFrame = false;
}

class _AppCoverHoverInfoState extends State<AppCoverHoverInfo>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  AnimationController? _controller;
  Widget? _cachedHoverPanel;

  bool get _expanded => _hovered && widget.enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != null) {
      _coverScrollFlags[position] ??= _CoverScrollFrameFlag(position);
    }
  }

  @override
  void didUpdateWidget(covariant AppCoverHoverInfo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _hovered = false;
      _controller?.reset();
      _cachedHoverPanel = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  bool _isScrollSuppressingHover({required bool fromEnter}) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) return false;
    if (position.isScrollingNotifier.value) return true;
    final flag = _coverScrollFlags[position] ??= _CoverScrollFrameFlag(
      position,
    );
    if (fromEnter &&
        flag.scrolledThisFrame &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.postFrameCallbacks) {
      return true;
    }
    return Scrollable.recommendDeferredLoadingForContext(context);
  }

  AnimationController _ensureController() {
    return _controller ??=
        AnimationController(vsync: this, duration: AppCoverHoverInfo._duration)
          ..addListener(() {
            if (mounted) setState(() {});
          })
          ..addStatusListener((status) {
            if (status == AnimationStatus.dismissed && !_expanded) {
              _cachedHoverPanel = null;
              if (mounted) setState(() {});
            }
          });
  }

  void _setHovered(bool value, {bool fromEnter = false}) {
    if (_hovered == value) {
      return;
    }
    // 桌面滚动（含滚轮单步位移与触控板拖拽）掠过静止指针时不触发悬停展开，避免滚动帧内密集重绘动画。
    if (value &&
        (!widget.enabled || _isScrollSuppressingHover(fromEnter: fromEnter))) {
      return;
    }
    _hovered = value;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller?.value = value ? 1 : 0;
      if (!value) _cachedHoverPanel = null;
      setState(() {});
      return;
    }
    if (value) {
      _ensureController().forward();
    } else {
      _controller?.reverse();
    }
    setState(() {});
  }

  Widget _buildWithOverlays({
    required List<Widget> Function(
      BuildContext context,
      BoxConstraints constraints,
    )?
    overlaysBuilder,
    required Widget Function(List<Widget> overlays) builder,
  }) {
    if (overlaysBuilder == null) {
      return builder(const <Widget>[]);
    }
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(overlaysBuilder(context, constraints)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final collapsed = widget.collapsedOverlay;
    final overlaysBuilder = widget.overlaysBuilder;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    if (isMobile || !widget.enabled) {
      if (collapsed == null && overlaysBuilder == null) {
        return widget.cover;
      }
      return _buildWithOverlays(
        overlaysBuilder: overlaysBuilder,
        builder: (overlays) => Stack(
          fit: StackFit.expand,
          children: <Widget>[
            widget.cover,
            if (collapsed != null) Positioned.fill(child: collapsed),
            ...overlays,
          ],
        ),
      );
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final expanded = _expanded;
    final rawT = reduceMotion
        ? (expanded ? 1.0 : 0.0)
        : (_controller?.value ?? 0.0);
    final t = reduceMotion ? rawT : Curves.easeOutCubic.transform(rawT);

    Widget? hoverPanel;
    if (expanded) {
      hoverPanel = _CoverHoverPanel(child: widget.infoBuilder(context));
      _cachedHoverPanel = hoverPanel;
    } else if (t > 0) {
      hoverPanel = _cachedHoverPanel;
    }

    return MouseRegion(
      onEnter: (_) => _setHovered(true, fromEnter: true),
      onHover: (_) {
        if (!_hovered) {
          _setHovered(true);
        }
      },
      onExit: (_) => _setHovered(false),
      child: _buildWithOverlays(
        overlaysBuilder: overlaysBuilder,
        builder: (overlays) => Stack(
          fit: StackFit.expand,
          children: [
            Transform.scale(
              scale: 1 + (AppCoverHoverInfo._coverScale - 1) * t,
              child: widget.cover,
            ),
            if (collapsed != null && t < 1)
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: expanded,
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: collapsed,
                  ),
                ),
              ),
            if (hoverPanel != null && t > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: !expanded,
                  child: Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: FractionalTranslation(
                      translation: Offset(0, 0.12 * (1 - t)),
                      child: hoverPanel,
                    ),
                  ),
                ),
              ),
            ...overlays,
          ],
        ),
      ),
    );
  }
}

/// 悬停信息面板：底部压暗渐变 + 1px 顶部高光。
///
/// 不用 [BackdropFilter]：卡片本身带 `clipBehavior` 与阴影（saveLayer），模糊会
/// 溢出面板范围；压暗渐变在浅色与深色封面上都能保证白字可读。
class _CoverHoverPanel extends StatelessWidget {
  const _CoverHoverPanel({required this.child});

  final Widget child;

  static const double _dimTopAlpha = 0.44;
  static const double _dimBottomAlpha = 0.72;
  static const double _hairlineAlpha = 0.12;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    // Positioned(left/right) 给的是宽松约束：显式撑满宽度，避免面板按内容收缩。
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: _dimTopAlpha),
              Colors.black.withValues(alpha: _dimBottomAlpha),
            ],
          ),
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: _hairlineAlpha),
              width: 1,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 悬停面板的信息行：「主标签 + 副信息」单行。
///
/// 主标签先用 [Flexible] 截断，副信息保持常显——卡片宽度有限时先牺牲标题，
/// 不牺牲番号 / 时长等识别信息。动作按钮不放在这里，统一由
/// [AppCoverHoverActionBar] 在信息行下方铺满一整行。
class AppCoverHoverInfoRow extends StatelessWidget {
  const AppCoverHoverInfoRow({super.key, required this.label, this.meta});

  /// 主标签（切片标题 / 时刻番号）。
  final String label;

  /// 副信息（番号 · 时长 · 大小 / 类型 · 位置等），为空时省略。
  final String? meta;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final metaText = meta?.trim();
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: resolveCoverOverlayTextStyle(
                  context,
                  base: context.appText.captionStrong,
                ),
              ),
            ),
            if (metaText != null && metaText.isNotEmpty) ...[
              SizedBox(width: spacing.sm),
              ConstrainedBox(
                // 副信息最多占信息行的 8 成：保证番号 / 时长尽量常显，
                // 大字体或宽字形时先截副信息，剩余空间留给主标签。
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.8,
                ),
                child: Text(
                  metaText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: resolveCoverOverlayTextStyle(
                    context,
                    base: context.appText.micro,
                    opacity: 0.72,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 悬停面板的动作行：信息行下方一整行圆形图标按钮，全站卡片统一。
///
/// 调用方按当前上下文把可用动作依次传入；行动作按 [Wrap] 排列，窄卡片自动
/// 折行。动作调用方负责为每个按钮提供稳定的测试 Key。
class AppCoverHoverActionBar extends StatelessWidget {
  const AppCoverHoverActionBar({super.key, required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      // 间距取 xs/2：窄卡片（约 180 逻辑宽）也能让 5 个动作保持一行。
      spacing: context.appSpacing.xs / 2,
      runSpacing: context.appSpacing.xs / 2,
      children: actions,
    );
  }
}

/// 封面卡悬停面板：信息行 + 可选补充资料 + 一整行动作按钮。
///
/// 统一各封面卡重复的 `Column(InfoRow + gap + ActionBar)` 结构；动作内容仍由
/// 各卡片按可用回调构造。
class AppCoverHoverPanel extends StatelessWidget {
  const AppCoverHoverPanel({
    super.key,
    required this.info,
    this.details,
    this.actions = const [],
  });

  final Widget info;
  final Widget? details;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: context.appSpacing.sm,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        info,
        ?details,
        if (actions.isNotEmpty) AppCoverHoverActionBar(actions: actions),
      ],
    );
  }
}

/// 悬停动作按钮直径：与 [appCompactIconButtonSize] 同档（28）。
///
/// `buttonHeightXs` 在 mobile 那套是 32，与桌面顶栏动作槽对不齐，所以这里
/// 统一引用全局紧凑图标按钮尺寸常量。
const double _hoverActionDiameter = appCompactIconButtonSize;

/// 悬停面板动作行里的圆形图标按钮（直径 28，与顶栏动作槽同档）。
///
/// 图标用 `iconSizeSm`（18）：32→28 后沿用原先 20/32 的图文比例。
/// [primary] 为播放等主操作：白底实心圆 + 品牌色图标；其余动作为半透明白底 +
/// 白图标，保证在压暗渐变上可读。按下反馈走 [AppInteractiveSurface]（整体变淡
/// 0.7，与全站可点元素一致）；`onTap` 为 `null` 时只作占位（不响应点击）。
class AppCoverHoverActionButton extends StatelessWidget {
  const AppCoverHoverActionButton({
    super.key,
    required this.icon,
    this.onTap,
    this.primary = false,
    this.iconColor,
    this.backgroundColor,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// 主操作用白底实心（当前只有播放），次操作用半透明白底。
  final bool primary;
  final Color? iconColor;
  final Color? backgroundColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.appComponentTokens;
    final tooltipText = tooltip;
    // 白底实心主操作按钮上的图标使用深色品牌色：浅色取 primary，深色取
    // inversePrimary（深色模式下配浅底的品牌色），避免 appTextPalette.primary
    // 在深色主题翻成近白色导致白底白图标。
    final primaryIconColor = theme.brightness == Brightness.dark
        ? theme.colorScheme.inversePrimary
        : theme.colorScheme.primary;
    final button = AppInteractiveSurface(
      enabled: onTap != null,
      onTap: onTap,
      child: Container(
        width: _hoverActionDiameter,
        height: _hoverActionDiameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              backgroundColor ??
              (primary ? Colors.white : Colors.white.withValues(alpha: 0.16)),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: tokens.iconSizeSm,
          color:
              iconColor ??
              (primary ? primaryIconColor : context.appTextPalette.onMedia),
        ),
      ),
    );
    if (tooltipText == null || tooltipText.isEmpty) {
      return button;
    }
    return Tooltip(message: tooltipText, child: button);
  }
}

/// 封面悬停面板上的白字样式：onMedia 色 + macOS 行高/字距（与影片卡一致）。
TextStyle resolveCoverOverlayTextStyle(
  BuildContext context, {
  required TextStyle base,
  double opacity = 1,
}) {
  // 10pt / 12pt 的封面遮罩字有专门的 macOS 行高与字距。
  final (height, letterSpacing) = switch (base.fontSize) {
    10 => (13 / 10, 0.12),
    12 => (16 / 13, -0.08),
    _ => (null, null),
  };
  final style = base.copyWith(
    color: context.appTextPalette.onMedia,
    height: height,
    letterSpacing: letterSpacing,
  );
  if (opacity >= 1) {
    return style;
  }
  return style.copyWith(color: style.color?.withValues(alpha: opacity));
}
