import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_entrance.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

/// 弹出菜单的一项。
///
/// 桌面 popup 只渲染文字；[icon] 仍供移动端底部操作表使用。[subtitle]
/// 用于补充说明，[tone] 沿用应用文字色调，危险操作传 [AppTextTone.error]。
/// [showDividerBefore] 标记一个语义分组的起点，由菜单壳在组间绘制浅线；
/// 不要在每一项之间都打开它。
class AppMenuItem<T> {
  const AppMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.subtitle,
    this.tone = AppTextTone.primary,
    this.enabled = true,
    this.visible = true,
    this.showDividerBefore = false,
    this.key,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
  final AppTextTone tone;
  final bool enabled;
  final bool visible;
  final bool showDividerBefore;
  final Key? key;
}

/// 决定 [showAppActionMenu] 用哪种壳显示。
///
/// 形态由**触发方式**决定，不按平台：长按 / 右键这类上下文入口用 [popup]
/// （锚定在按压点，即移动端的「右键菜单」）；「更多」按钮触发的动作列表用
/// [bottomDrawer]（可选标题 + 动作项）。抽屉靠下拉、遮罩或系统返回关闭，
/// 不再额外渲染「取消」行。
enum AppMenuPresentation { popup, bottomDrawer }

/// 全应用唯一的右键 / 长按菜单壳。
///
/// 负责：过滤 [AppMenuItem.visible]、定位、统一表面样式与项渲染、底部操作表
/// （可选标题 + 动作项）、全屏图片下的抽屉宿主。
Future<T?> showAppActionMenu<T>({
  required BuildContext context,
  required List<AppMenuItem<T>> items,
  Offset? globalPosition,
  AppMenuPresentation presentation = AppMenuPresentation.popup,
  Key? drawerKey,
  String? title,
  String? titleSubtitle,
}) {
  final visibleItems = items.where((item) => item.visible).toList();
  if (visibleItems.isEmpty) {
    return Future<T?>.value(null);
  }

  if (presentation == AppMenuPresentation.bottomDrawer) {
    return _showDrawerMenu(
      context: context,
      items: visibleItems,
      drawerKey: drawerKey,
      title: title,
      titleSubtitle: titleSubtitle,
    );
  }
  return _showPopupMenu(
    context: context,
    items: visibleItems,
    globalPosition: globalPosition,
  );
}

const double _menuMaxWidth = 260;
const double _menuOuterPadding = 6;
const double _menuRowWithSubtitleHeight = 50;
const double _menuDividerHorizontalInset = 6;
const double _menuDividerVerticalInset = 5;

const double _drawerItemMinHeight = 52;
const double _drawerItemWithSubtitleHeight = 68;
const double _drawerTopSpacing = 20;
const double _drawerTitleHeight = 48;

class _AppContextMenuMetrics {
  const _AppContextMenuMetrics({
    required this.minWidth,
    required this.itemHorizontalPadding,
    required this.itemVerticalPadding,
    required this.rowHeight,
    required this.anchorGap,
    required this.radius,
    required this.itemRadius,
  });

  static const desktop = _AppContextMenuMetrics(
    minWidth: 176,
    itemHorizontalPadding: 10,
    itemVerticalPadding: 7,
    rowHeight: 34,
    anchorGap: 6,
    radius: 16,
    itemRadius: 6,
  );

  static const mobile = _AppContextMenuMetrics(
    minWidth: 180,
    itemHorizontalPadding: 12,
    itemVerticalPadding: 6,
    rowHeight: 38,
    anchorGap: 8,
    radius: 24,
    itemRadius: 14,
  );

  factory _AppContextMenuMetrics.of(BuildContext context) {
    return AppPlatformScope.maybeOf(context) == AppPlatform.mobile
        ? mobile
        : desktop;
  }

  final double minWidth;
  final double itemHorizontalPadding;
  final double itemVerticalPadding;
  final double rowHeight;
  final double anchorGap;
  final double radius;
  final double itemRadius;
}

Future<T?> _showPopupMenu<T>({
  required BuildContext context,
  required List<AppMenuItem<T>> items,
  required Offset? globalPosition,
}) {
  if (globalPosition == null) {
    return Future<T?>.value(null);
  }

  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay!.context.findRenderObject() as RenderBox;
  final metrics = _AppContextMenuMetrics.of(context);
  return navigator.push<T>(
    _AppContextMenuRoute<T>(
      anchor: overlay.globalToLocal(globalPosition),
      items: items,
      metrics: metrics,
      width: _resolveContextMenuWidth(context, items, metrics),
      barrierLabel: MaterialLocalizations.of(context).menuDismissLabel,
    ),
  );
}

double _resolveContextMenuWidth<T>(
  BuildContext context,
  List<AppMenuItem<T>> items,
  _AppContextMenuMetrics metrics,
) {
  final textScaler = MediaQuery.textScalerOf(context);
  final textDirection = Directionality.of(context);
  double measure(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textScaler: textScaler,
      textDirection: textDirection,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  var widestRow = 0.0;
  for (final item in items) {
    final titleWidth = measure(item.label, context.appText.body);
    final subtitleWidth = item.subtitle == null
        ? 0.0
        : measure(item.subtitle!, context.appText.captionMuted);
    final rowWidth =
        math.max(titleWidth, subtitleWidth) +
        metrics.itemHorizontalPadding * 2 +
        8;
    widestRow = math.max(widestRow, rowWidth);
  }
  return (widestRow + _menuOuterPadding * 2)
      .clamp(metrics.minWidth, _menuMaxWidth)
      .toDouble();
}

class _AppContextMenuRoute<T> extends PopupRoute<T> {
  _AppContextMenuRoute({
    required this.anchor,
    required this.items,
    required this.metrics,
    required this.width,
    required this.barrierLabel,
  }) : super(requestFocus: true);

  final Offset anchor;
  final List<AppMenuItem<T>> items;
  final _AppContextMenuMetrics metrics;
  final double width;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 100);

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  final String barrierLabel;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxMenuHeight = math.max(
          80.0,
          constraints.maxHeight - padding.vertical - 16,
        );
        return CustomSingleChildLayout(
          delegate: _AppContextMenuLayout(
            anchor: anchor,
            padding: padding,
            gap: metrics.anchorGap,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxMenuHeight),
            child: _AppContextMenuPanel<T>(
              items: items,
              metrics: metrics,
              width: width,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    final fadeWithEntrance = shouldUseGlassEntrance(context);

    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        final scaled = Transform.scale(scale: 0.96 + 0.04 * t, child: child!);
        return fadeWithEntrance
            ? AppGlassEntrance(progress: t, child: scaled)
            : Opacity(opacity: t, child: scaled);
      },
    );
  }
}

class _AppContextMenuPanel<T> extends StatefulWidget {
  const _AppContextMenuPanel({
    required this.items,
    required this.metrics,
    required this.width,
  });

  final List<AppMenuItem<T>> items;
  final _AppContextMenuMetrics metrics;
  final double width;

  @override
  State<_AppContextMenuPanel<T>> createState() =>
      _AppContextMenuPanelState<T>();
}

class _AppContextMenuPanelState<T> extends State<_AppContextMenuPanel<T>> {
  final FocusNode _menuFocusNode = FocusNode(debugLabel: 'AppActionMenu');
  int? _activeIndex;
  int? _pressedIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _menuFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _menuFocusNode.dispose();
    super.dispose();
  }

  void _setActive(int index) {
    if (!widget.items[index].enabled || _activeIndex == index) {
      return;
    }
    setState(() => _activeIndex = index);
  }

  void _setPressed(int? index) {
    if (_pressedIndex == index) {
      return;
    }
    setState(() => _pressedIndex = index);
  }

  void _moveActive(int direction) {
    var index = _activeIndex == null
        ? (direction > 0 ? 0 : widget.items.length - 1)
        : _activeIndex! + direction;
    while (index >= 0 && index < widget.items.length) {
      if (widget.items[index].enabled) {
        _setActive(index);
        return;
      }
      index += direction;
    }
  }

  KeyEventResult _handleMenuKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _moveActive(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _moveActive(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      final index = _activeIndex;
      if (index != null && widget.items[index].enabled) {
        Navigator.of(context).pop<T>(widget.items[index].value);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.metrics.radius);
    return Semantics(
      role: SemanticsRole.menu,
      container: true,
      explicitChildNodes: true,
      child: AppSurface(
        width: widget.width,
        borderRadius: radius,
        padding: EdgeInsets.zero,
        role: AppSurfaceRole.popover,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(
                color: context.appColors.borderStrong,
                width: 0.5,
              ),
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(_menuOuterPadding),
            child: Focus(
              focusNode: _menuFocusNode,
              onKeyEvent: _handleMenuKeyEvent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var index = 0; index < widget.items.length; index++) ...[
                    if (index > 0 && widget.items[index].showDividerBefore)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: _menuDividerHorizontalInset,
                          vertical: _menuDividerVerticalInset,
                        ),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: context.appColors.divider,
                        ),
                      ),
                    _buildRow(context, index),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final item = widget.items[index];
    final metrics = widget.metrics;
    final enabled = item.enabled;
    final active = index == _activeIndex;
    final pressed = index == _pressedIndex;
    final subtitle = item.subtitle;
    final highlightAlpha = !enabled
        ? 0.0
        : pressed
        ? 0.16
        : active
        ? 0.10
        : 0.0;
    final background = highlightAlpha == 0.0
        ? Colors.transparent
        : Color.alphaBlend(
            context.appTextPalette.primary.withValues(alpha: highlightAlpha),
            context.appColors.surfaceMuted,
          );
    final animationDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.fast;
    void select() => Navigator.of(context).pop<T>(item.value);

    return KeyedSubtree(
      key: item.key,
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: item.label,
        value: subtitle,
        onTap: enabled ? select : null,
        child: ExcludeSemantics(
          child: AbsorbPointer(
            absorbing: !enabled,
            child: MouseRegion(
              cursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onEnter: enabled ? (_) => _setActive(index) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: enabled ? (_) => _setPressed(index) : null,
                onTapUp: enabled ? (_) => _setPressed(null) : null,
                onTapCancel: enabled ? () => _setPressed(null) : null,
                onTap: enabled ? select : null,
                child: AnimatedContainer(
                  duration: animationDuration,
                  curve: Curves.easeOutCubic,
                  constraints: BoxConstraints(
                    minHeight: subtitle == null
                        ? metrics.rowHeight
                        : _menuRowWithSubtitleHeight,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.itemHorizontalPadding,
                    vertical: metrics.itemVerticalPadding,
                  ),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(metrics.itemRadius),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.body.copyWith(
                          fontWeight: active
                              ? FontWeight.w500
                              : FontWeight.w400,
                          color: context.appTextPalette.colorFor(
                            enabled ? item.tone : AppTextTone.muted,
                          ),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.captionMuted,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppContextMenuLayout extends SingleChildLayoutDelegate {
  const _AppContextMenuLayout({
    required this.anchor,
    required this.padding,
    required this.gap,
  });

  final Offset anchor;
  final EdgeInsets padding;
  final double gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints.loose(constraints.biggest);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final safeLeft = padding.left + 8;
    final safeRight = size.width - padding.right - 8;
    final safeTop = padding.top + 8;
    final safeBottom = size.height - padding.bottom - 8;
    final maxLeft = math.max(safeLeft, safeRight - childSize.width);
    final x = (anchor.dx - childSize.width / 2)
        .clamp(safeLeft, maxLeft)
        .toDouble();
    final maxTop = math.max(safeTop, safeBottom - childSize.height);
    final below = anchor.dy + gap;
    final above = anchor.dy - gap - childSize.height;
    final y = below + childSize.height <= safeBottom
        ? below
        : above >= safeTop
        ? above
        : (anchor.dy - childSize.height / 2).clamp(safeTop, maxTop).toDouble();
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_AppContextMenuLayout oldDelegate) {
    return anchor != oldDelegate.anchor ||
        padding != oldDelegate.padding ||
        gap != oldDelegate.gap;
  }
}

Future<T?> _showDrawerMenu<T>({
  required BuildContext context,
  required List<AppMenuItem<T>> items,
  required Key? drawerKey,
  required String? title,
  required String? titleSubtitle,
}) {
  final screenHeight = MediaQuery.sizeOf(context).height;
  final itemsHeight = items.fold<double>(
    0,
    (total, item) =>
        total +
        (item.subtitle == null
            ? _drawerItemMinHeight
            : _drawerItemWithSubtitleHeight),
  );
  final hasHeader = title != null || titleSubtitle != null;
  final headerHeight = hasHeader
      ? _drawerTitleHeight + (titleSubtitle == null ? 0 : 18)
      : 0;
  final drawerChrome =
      _drawerTopSpacing + 22 + MediaQuery.paddingOf(context).bottom;
  final heightFactor =
      ((drawerChrome + headerHeight + itemsHeight) / screenHeight).clamp(
        0.24,
        0.96,
      );

  Widget buildDrawer(ValueChanged<T?> onSelected) => _AppActionMenuDrawer<T>(
    items: items,
    title: title,
    titleSubtitle: titleSubtitle,
    onSelected: onSelected,
  );

  final inlineFullscreenDrawer = AppImageFullscreenHost.showBottomDrawer<T>(
    context: context,
    drawerKey: drawerKey,
    heightFactor: heightFactor,
    ignoreTopSafeArea: true,
    contentPadding: EdgeInsets.zero,
    builder: (drawerContext, close) => buildDrawer(close),
  );
  if (inlineFullscreenDrawer != null) {
    return inlineFullscreenDrawer;
  }

  return showAppBottomDrawer<T>(
    context: context,
    drawerKey: drawerKey,
    maxHeightFactor: heightFactor,
    ignoreTopSafeArea: true,
    contentPadding: EdgeInsets.zero,
    builder: (drawerContext) =>
        buildDrawer((value) => Navigator.of(drawerContext).pop(value)),
  );
}

class _AppActionMenuDrawer<T> extends StatelessWidget {
  const _AppActionMenuDrawer({
    required this.items,
    required this.title,
    required this.titleSubtitle,
    required this.onSelected,
  });

  final List<AppMenuItem<T>> items;
  final String? title;
  final String? titleSubtitle;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final iconSize = Theme.of(context).appComponentTokens.iconSizeSm;

    // 高度估算偏低或系统放大字体时，靠滚动兜底而不是溢出。
    return AppBottomDrawerScrollRegion(
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                spacing.lg,
                spacing.lg,
                spacing.lg,
                (title == null && titleSubtitle == null)
                    ? spacing.xs
                    : spacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    Text(title!, style: context.appText.subtitle),
                  if (titleSubtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      titleSubtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ],
              ),
            ),
            for (final item in items) _buildRow(context, item, iconSize),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, AppMenuItem<T> item, double iconSize) {
    final spacing = context.appSpacing;
    final resolvedTone = item.enabled ? item.tone : AppTextTone.muted;
    final isDanger = item.enabled && item.tone == AppTextTone.error;
    final icon = item.icon;
    return AppGlassMenuRow(
      key: item.key,
      leading: icon == null
          ? null
          : Icon(
              icon,
              size: iconSize,
              color: context.appTextPalette.colorFor(
                isDanger
                    ? AppTextTone.error
                    : (item.enabled
                          ? AppTextTone.secondary
                          : AppTextTone.muted),
              ),
            ),
      title: Text(item.label),
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      titleStyle: context.appText.caption.copyWith(
        color: context.appTextPalette.colorFor(resolvedTone),
      ),
      subtitleMaxLines: 2,
      enabled: item.enabled,
      focusRing: false,
      minHeight: _drawerItemMinHeight,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      onTap: () => onSelected(item.value),
    );
  }
}
