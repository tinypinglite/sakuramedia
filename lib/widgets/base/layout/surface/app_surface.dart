import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_backend.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_flat_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

export 'package:sakuramedia/widgets/base/layout/surface/app_glass_entrance.dart';
export 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding,
    this.width,
    this.height,
    this.role = AppSurfaceRole.surface,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final AppSurfaceRole role;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return AppFlatSurface(
        borderRadius: borderRadius,
        padding: padding,
        width: width,
        height: height,
        role: role,
        child: child,
      );
    }
    return AppGlassSurface(
      borderRadius: borderRadius,
      padding: padding,
      width: width,
      height: height,
      role: role,
      child: child,
    );
  }
}

class AppSurfaceButton extends StatelessWidget {
  const AppSurfaceButton({
    super.key,
    required this.child,
    required this.onTap,
    this.label = '',
    this.enabled = true,
    this.width,
    this.height,
    this.borderRadius = 16,
    this.filled = true,
    this.stretch = 0.5,
    this.role = AppSurfaceRole.control,
  });

  final Widget child;
  final VoidCallback onTap;
  final String label;
  final bool enabled;
  final double? width;
  final double? height;
  final double borderRadius;
  final bool filled;
  final double stretch;
  final AppSurfaceRole role;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: _buildFlatInteractiveSurface(
          width: width,
          height: height,
          borderRadius: borderRadius,
          role: role,
          filled: filled,
          enabled: enabled,
          onTap: onTap,
          child: Center(child: child),
        ),
      );
    }

    return buildLiquidGlassCustomButton(
      context,
      onTap: onTap,
      label: label,
      enabled: enabled,
      width: width,
      height: height,
      borderRadius: borderRadius,
      filled: filled,
      stretch: stretch,
      role: role,
      child: child,
    );
  }
}

Widget _buildFlatInteractiveSurface({
  required Widget child,
  required VoidCallback? onTap,
  required bool enabled,
  required double borderRadius,
  required AppSurfaceRole role,
  double? width,
  double? height,
  bool filled = true,
  bool excludeFromSemantics = false,
}) {
  Widget body = AppInteractiveSurface(
    enabled: enabled,
    onTap: enabled ? onTap : null,
    focusRing: false,
    excludeFromSemantics: excludeFromSemantics,
    child: SizedBox(width: width, height: height, child: child),
  );
  if (filled) {
    body = AppFlatSurface(
      width: width,
      height: height,
      borderRadius: BorderRadius.circular(borderRadius),
      role: role,
      child: body,
    );
  }
  return enabled ? body : Opacity(opacity: 0.5, child: body);
}

class AppSurfaceButtonGroup extends StatelessWidget {
  const AppSurfaceButtonGroup({
    super.key,
    required this.children,
    required this.borderRadius,
    this.role = AppSurfaceRole.control,
  });

  final List<Widget> children;
  final double borderRadius;
  final AppSurfaceRole role;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return AppFlatSurface(
        borderRadius: BorderRadius.circular(borderRadius),
        role: role,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
      );
    }
    return buildLiquidGlassButtonGroup(
      context,
      borderRadius: borderRadius,
      role: role,
      children: children,
    );
  }
}

abstract final class AppSurfaceRuntime {
  static Future<void>? _initialization;

  static Future<void> initialize() =>
      ensureInitialized(style: AppSurfaceStyle.liquid);

  /// 液体玻璃才需要 shader 预热；flat 启动直接跳过。
  static Future<void> ensureInitialized({required AppSurfaceStyle style}) {
    if (style == AppSurfaceStyle.flat) {
      return Future<void>.value();
    }
    return _initialization ??= initializeLiquidGlassRuntime();
  }

  static Widget wrap({
    required Widget child,
    Brightness? Function(BuildContext)? brightnessResolver,
  }) {
    return wrapLiquidGlassRuntime(
      child: child,
      brightnessResolver: brightnessResolver,
    );
  }
}

Widget buildAppSurfaceCircle(
  BuildContext context, {
  required double size,
  AppSurfaceRole role = AppSurfaceRole.toolbarControl,
}) {
  if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
    return AppFlatSurface(
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size / 2),
      role: role,
      child: const SizedBox.expand(),
    );
  }
  return buildLiquidGlassToolbarCircle(context, size: size, role: role);
}

Widget buildAppSurfaceIconButton(
  BuildContext context, {
  required Widget icon,
  required VoidCallback? onTap,
  required String label,
  required bool enabled,
  required double size,
  required double iconSize,
  required Color iconColor,
  required bool prominent,
  required Color glowColor,
}) {
  if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
    return _buildFlatInteractiveSurface(
      width: size,
      height: size,
      borderRadius: size / 2,
      role: prominent ? AppSurfaceRole.prominentControl : AppSurfaceRole.control,
      enabled: enabled,
      onTap: onTap,
      excludeFromSemantics: true,
      child: Center(
        child: IconTheme(
          data: IconThemeData(size: iconSize, color: iconColor),
          child: icon,
        ),
      ),
    );
  }
  return buildLiquidGlassIconButton(
    context,
    icon: icon,
    onTap: onTap ?? () {},
    label: label,
    enabled: enabled,
    size: size,
    iconSize: iconSize,
    iconColor: iconColor,
    prominent: prominent,
    glowColor: glowColor,
  );
}

Widget buildAppSurfaceTabBar(
  BuildContext context, {
  required List<({Widget icon, Widget? activeIcon, String label})> tabs,
  required int selectedIndex,
  required ValueChanged<int> onTabSelected,
  required double barHeight,
  required double verticalPadding,
  required double horizontalPadding,
  required double barBorderRadius,
  required double iconSize,
  required Color selectedIconColor,
  required Color unselectedIconColor,
  required Color selectedLabelColor,
  required Color unselectedLabelColor,
  required TextStyle selectedLabelStyle,
  required TextStyle unselectedLabelStyle,
}) {
  if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
    return AppFlatSurface(
      height: barHeight,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      borderRadius: BorderRadius.circular(barBorderRadius),
      role: AppSurfaceRole.bar,
      child: Row(
        children: <Widget>[
          for (var index = 0; index < tabs.length; index++)
            Expanded(
              child: _buildFlatTabItem(
                tab: tabs[index],
                selected: index == selectedIndex,
                onTap: () => onTabSelected(index),
                barBorderRadius: barBorderRadius,
                iconSize: iconSize,
                selectedIconColor: selectedIconColor,
                unselectedIconColor: unselectedIconColor,
                selectedLabelColor: selectedLabelColor,
                unselectedLabelColor: unselectedLabelColor,
                selectedLabelStyle: selectedLabelStyle,
                unselectedLabelStyle: unselectedLabelStyle,
              ),
            ),
        ],
      ),
    );
  }
  return buildLiquidGlassTabBar(
    context,
    tabs: tabs,
    selectedIndex: selectedIndex,
    onTabSelected: onTabSelected,
    barHeight: barHeight,
    verticalPadding: verticalPadding,
    horizontalPadding: horizontalPadding,
    barBorderRadius: barBorderRadius,
    iconSize: iconSize,
    selectedIconColor: selectedIconColor,
    unselectedIconColor: unselectedIconColor,
    selectedLabelColor: selectedLabelColor,
    unselectedLabelColor: unselectedLabelColor,
    selectedLabelStyle: selectedLabelStyle,
    unselectedLabelStyle: unselectedLabelStyle,
  );
}

Widget _buildFlatTabItem({
  required ({Widget icon, Widget? activeIcon, String label}) tab,
  required bool selected,
  required VoidCallback onTap,
  required double barBorderRadius,
  required double iconSize,
  required Color selectedIconColor,
  required Color unselectedIconColor,
  required Color selectedLabelColor,
  required Color unselectedLabelColor,
  required TextStyle selectedLabelStyle,
  required TextStyle unselectedLabelStyle,
}) {
  final iconColor = selected ? selectedIconColor : unselectedIconColor;
  final labelColor = selected ? selectedLabelColor : unselectedLabelColor;
  final labelStyle = (selected ? selectedLabelStyle : unselectedLabelStyle)
      .copyWith(color: labelColor);

  return Semantics(
    button: true,
    selected: selected,
    label: tab.label,
    child: AppInteractiveSurface(
      onTap: onTap,
      focusRing: false,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected
              ? selectedLabelColor.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(barBorderRadius - 4),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconTheme(
                data: IconThemeData(size: iconSize, color: iconColor),
                child: selected ? (tab.activeIcon ?? tab.icon) : tab.icon,
              ),
              const SizedBox(height: 2),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget buildAppSurfacePopover(
  BuildContext context, {
  required WidgetBuilder flatBuilder,
  required Widget Function(BuildContext context, VoidCallback toggle)
  triggerBuilder,
  required Widget Function(BuildContext context, VoidCallback close)
  contentBuilder,
  required double popoverWidth,
  required double popoverBorderRadius,
  required EdgeInsets screenPadding,
  VoidCallback? onOpen,
}) {
  final useFlatShell =
      AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat ||
      (MediaQuery.maybeHighContrastOf(context) ?? false);
  if (useFlatShell) {
    return flatBuilder(context);
  }
  return buildLiquidGlassPopover(
    context,
    triggerBuilder: triggerBuilder,
    contentBuilder: contentBuilder,
    popoverWidth: popoverWidth,
    popoverBorderRadius: popoverBorderRadius,
    screenPadding: screenPadding,
    onOpen: onOpen,
  );
}
