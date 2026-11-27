import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_backend.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_style.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_types.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

export 'package:sakuramedia/widgets/base/layout/glass/app_glass_types.dart';

class AppGlassCustomButtonBackend extends StatelessWidget {
  const AppGlassCustomButtonBackend({
    super.key,
    required this.child,
    required this.onTap,
    this.label = '',
    this.enabled = true,
    this.width,
    this.height,
    this.borderRadius = 16,
    this.style = AppGlassButtonStyle.filled,
    this.stretch = 0.5,
    this.useOwnLayer = false,
    this.role = AppGlassRole.control,
  });

  final Widget child;
  final VoidCallback onTap;
  final String label;
  final bool enabled;
  final double? width;
  final double? height;
  final double borderRadius;
  final AppGlassButtonStyle style;
  final double stretch;
  final bool useOwnLayer;
  final AppGlassRole role;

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
      if (style != AppGlassButtonStyle.transparent) {
        body = AppGlassFlatSurface(
          width: width,
          height: height,
          borderRadius: BorderRadius.circular(borderRadius),
          role: AppGlassStyle.flatRoleFor(role),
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

    return GlassButton.custom(
      onTap: onTap,
      label: label,
      enabled: enabled,
      width: width,
      height: height,
      shape: LiquidRoundedRectangle(borderRadius: borderRadius),
      useOwnLayer: useOwnLayer,
      style: switch (style) {
        AppGlassButtonStyle.filled => GlassButtonStyle.filled,
        AppGlassButtonStyle.prominent => GlassButtonStyle.prominent,
        AppGlassButtonStyle.transparent => GlassButtonStyle.transparent,
      },
      settings: AppGlassStyle.settingsFor(context, role),
      quality: AppGlassStyle.qualityFor(role),
      stretch: stretch,
      child: child,
    );
  }
}

class AppGlassButtonGroupBackend extends StatelessWidget {
  const AppGlassButtonGroupBackend({
    super.key,
    required this.children,
    required this.borderRadius,
    this.showDividers = false,
    this.role = AppGlassRole.control,
  });

  final List<Widget> children;
  final double borderRadius;
  final bool showDividers;
  final AppGlassRole role;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      if (children.isEmpty) {
        return const SizedBox.shrink();
      }
      return AppGlassFlatSurface(
        borderRadius: BorderRadius.circular(borderRadius),
        role: AppGlassStyle.flatRoleFor(role),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            for (var index = 0; index < children.length; index++) ...<Widget>[
              if (showDividers && index > 0)
                SizedBox(
                  width: 1,
                  height: 16,
                  child: ColoredBox(color: context.appColors.borderSubtle),
                ),
              children[index],
            ],
          ],
        ),
      );
    }

    return GlassButtonGroup(
      borderRadius: borderRadius,
      useOwnLayer: true,
      showDividers: showDividers,
      settings: AppGlassStyle.settingsFor(context, role),
      quality: AppGlassStyle.qualityFor(role),
      children: children,
    );
  }
}

class AppGlassPopoverBackend extends StatelessWidget {
  const AppGlassPopoverBackend({
    super.key,
    required this.triggerBuilder,
    required this.contentBuilder,
    required this.popoverWidth,
    required this.popoverBorderRadius,
    this.autoAdjustToScreen = true,
    this.screenPadding = const EdgeInsets.all(16),
    this.onOpen,
    this.role = AppGlassRole.popover,
  });

  final Widget Function(BuildContext context, VoidCallback toggle)
  triggerBuilder;
  final Widget Function(BuildContext context, VoidCallback close)
  contentBuilder;
  final double popoverWidth;
  final double popoverBorderRadius;
  final bool autoAdjustToScreen;
  final EdgeInsets screenPadding;
  final VoidCallback? onOpen;
  final AppGlassRole role;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return AppGlassFlatPopoverBackend(
        triggerBuilder: triggerBuilder,
        contentBuilder: contentBuilder,
        popoverWidth: popoverWidth,
        popoverBorderRadius: popoverBorderRadius,
        onOpen: onOpen,
        role: AppGlassStyle.flatRoleFor(role),
      );
    }
    return GlassPopover(
      popoverWidth: popoverWidth,
      popoverBorderRadius: popoverBorderRadius,
      autoAdjustToScreen: autoAdjustToScreen,
      screenPadding: screenPadding,
      settings: AppGlassStyle.settingsFor(context, role),
      quality: AppGlassStyle.qualityFor(role),
      triggerBuilder: triggerBuilder,
      onOpen: onOpen,
      contentBuilder: contentBuilder,
    );
  }
}

class AppGlassBackdropGroupBackend extends StatelessWidget {
  const AppGlassBackdropGroupBackend({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return child;
    }
    return GlassBackdropGroup(child: child);
  }
}

const _tabBarIndicatorSettings = LiquidGlassSettings(
  lightIntensity: 0,
  ambientRim: 0.02,
  fresnelStrength: 0,
  glowIntensity: 0,
);

Widget buildLiquidGlassIconButton(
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
  return GlassButton(
    icon: icon,
    onTap: onTap,
    label: label,
    enabled: enabled,
    width: size,
    height: size,
    iconSize: iconSize,
    iconColor: iconColor,
    shape: const LiquidOval(),
    useOwnLayer: true,
    style: prominent ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
    settings: AppGlassStyle.settingsFor(context, AppGlassRole.control),
    quality: AppGlassStyle.qualityFor(AppGlassRole.control),
    stretch: 0.15,
    glowColor: glowColor,
  );
}

Widget buildLiquidGlassToolbarCircle(
  BuildContext context, {
  required double size,
}) {
  return GlassContainer(
    width: size,
    height: size,
    shape: const LiquidOval(),
    settings: AppGlassStyle.settingsFor(context, AppGlassRole.toolbarControl),
    quality: AppGlassStyle.qualityFor(AppGlassRole.toolbarControl),
    useOwnLayer: true,
    clipBehavior: Clip.antiAlias,
    child: const SizedBox.expand(),
  );
}

Widget buildLiquidGlassTabBar(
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
  return GlassTabBar.bottom(
    tabs: <GlassTab>[
      for (final tab in tabs)
        GlassTab(
          icon: tab.icon,
          activeIcon: tab.activeIcon ?? tab.icon,
          label: tab.label,
          semanticLabel: tab.label,
        ),
    ],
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
    settings: AppGlassStyle.settingsFor(context, AppGlassRole.bar),
    indicatorSettings: _tabBarIndicatorSettings,
    quality: AppGlassStyle.qualityFor(AppGlassRole.bar),
  );
}
