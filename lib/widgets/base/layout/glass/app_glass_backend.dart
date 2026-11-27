import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_style.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

Future<void> initializeLiquidGlassRuntime() => LiquidGlassWidgets.initialize();

Widget wrapLiquidGlassRuntime({
  required Widget child,
  Brightness? Function(BuildContext)? brightnessResolver,
}) {
  return LiquidGlassWidgets.wrap(
    brightnessResolver: brightnessResolver,
    child: child,
  );
}

Widget buildLiquidGlassBackdropGroup({required Widget child}) {
  return GlassBackdropGroup(child: child);
}

Widget buildLiquidGlassCustomButton(
  BuildContext context, {
  required Widget child,
  required VoidCallback onTap,
  String label = '',
  bool enabled = true,
  double? width,
  double? height,
  double borderRadius = 16,
  bool filled = true,
  double stretch = 0.5,
  AppSurfaceRole role = AppSurfaceRole.control,
}) {
  return GlassButton.custom(
    onTap: onTap,
    label: label,
    enabled: enabled,
    width: width,
    height: height,
    shape: LiquidRoundedRectangle(borderRadius: borderRadius),
    useOwnLayer: false,
    style: filled ? GlassButtonStyle.filled : GlassButtonStyle.transparent,
    settings: AppGlassStyle.settingsFor(context, role),
    quality: AppGlassStyle.qualityFor(role),
    stretch: stretch,
    child: child,
  );
}

Widget buildLiquidGlassButtonGroup(
  BuildContext context, {
  required List<Widget> children,
  required double borderRadius,
  AppSurfaceRole role = AppSurfaceRole.control,
}) {
  return GlassButtonGroup(
    borderRadius: borderRadius,
    useOwnLayer: true,
    showDividers: false,
    settings: AppGlassStyle.settingsFor(context, role),
    quality: AppGlassStyle.qualityFor(role),
    children: children,
  );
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
    settings: AppGlassStyle.settingsFor(context, AppSurfaceRole.control),
    quality: AppGlassStyle.qualityFor(AppSurfaceRole.control),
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
    settings: AppGlassStyle.settingsFor(context, AppSurfaceRole.toolbarControl),
    quality: AppGlassStyle.qualityFor(AppSurfaceRole.toolbarControl),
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
    settings: AppGlassStyle.settingsFor(context, AppSurfaceRole.bar),
    indicatorSettings: _tabBarIndicatorSettings,
    quality: AppGlassStyle.qualityFor(AppSurfaceRole.bar),
  );
}

Widget buildLiquidGlassPopover(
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
  return GlassPopover(
    popoverWidth: popoverWidth,
    popoverBorderRadius: popoverBorderRadius,
    autoAdjustToScreen: true,
    screenPadding: screenPadding,
    settings: AppGlassStyle.settingsFor(context, AppSurfaceRole.popover),
    quality: AppGlassStyle.qualityFor(AppSurfaceRole.popover),
    triggerBuilder: triggerBuilder,
    onOpen: onOpen,
    contentBuilder: contentBuilder,
  );
}
