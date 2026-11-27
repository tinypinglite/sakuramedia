import 'package:flutter/widgets.dart';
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
      Widget body = AppInteractiveSurface(
        enabled: enabled,
        onTap: enabled ? onTap : null,
        focusRing: false,
        child: SizedBox(
          width: width,
          height: height,
          child: Center(child: child),
        ),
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
      if (!enabled) {
        body = Opacity(opacity: 0.5, child: body);
      }
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: body,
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

class AppSurfaceGroup extends StatelessWidget {
  const AppSurfaceGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return child;
    }
    return buildLiquidGlassBackdropGroup(child: child);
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

Widget buildAppGlassIconButton(
  BuildContext context, {
  required Widget icon,
  required VoidCallback onTap,
  required String label,
  required bool enabled,
  required double size,
  required double iconSize,
  required Color iconColor,
  required bool prominent,
  required Color glowColor,
}) {
  return buildLiquidGlassIconButton(
    context,
    icon: icon,
    onTap: onTap,
    label: label,
    enabled: enabled,
    size: size,
    iconSize: iconSize,
    iconColor: iconColor,
    prominent: prominent,
    glowColor: glowColor,
  );
}

Widget buildAppGlassToolbarCircle(
  BuildContext context, {
  required double size,
}) {
  return buildLiquidGlassToolbarCircle(context, size: size);
}

Widget buildAppGlassTabBar(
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

Widget buildAppGlassPopover(
  BuildContext context, {
  required Widget Function(BuildContext context, VoidCallback toggle)
  triggerBuilder,
  required Widget Function(BuildContext context, VoidCallback close)
  contentBuilder,
  required double popoverWidth,
  required double popoverBorderRadius,
  required EdgeInsets screenPadding,
  VoidCallback? onOpen,
}) {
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
