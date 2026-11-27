import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_backend.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_style.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

class AppGlassTabItem {
  const AppGlassTabItem({
    required this.icon,
    this.activeIcon,
    required this.label,
  });

  final Widget icon;
  final Widget? activeIcon;
  final String label;
}

class AppGlassTabBar extends StatelessWidget {
  const AppGlassTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.barHeight,
    required this.verticalPadding,
    required this.horizontalPadding,
    required this.barBorderRadius,
    required this.iconSize,
    required this.selectedIconColor,
    required this.unselectedIconColor,
    required this.selectedLabelColor,
    required this.unselectedLabelColor,
    required this.selectedLabelStyle,
    required this.unselectedLabelStyle,
  });

  final List<AppGlassTabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final double barHeight;
  final double verticalPadding;
  final double horizontalPadding;
  final double barBorderRadius;
  final double iconSize;
  final Color selectedIconColor;
  final Color unselectedIconColor;
  final Color selectedLabelColor;
  final Color unselectedLabelColor;
  final TextStyle selectedLabelStyle;
  final TextStyle unselectedLabelStyle;

  @override
  Widget build(BuildContext context) {
    if (tabs.isEmpty) {
      return const SizedBox.shrink();
    }
    if (AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat) {
      return AppGlassFlatSurface(
        height: barHeight,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        borderRadius: BorderRadius.circular(barBorderRadius),
        role: AppFlatSurfaceRole.bar,
        child: Row(
          children: <Widget>[
            for (var index = 0; index < tabs.length; index++)
              Expanded(child: _buildFlatTab(tabs[index], index)),
          ],
        ),
      );
    }

    return buildLiquidGlassTabBar(
      context,
      tabs: <({Widget icon, Widget? activeIcon, String label})>[
        for (final tab in tabs)
          (icon: tab.icon, activeIcon: tab.activeIcon, label: tab.label),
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
    );
  }

  Widget _buildFlatTab(AppGlassTabItem tab, int index) {
    final selected = index == selectedIndex;
    final iconColor = selected ? selectedIconColor : unselectedIconColor;
    final labelColor = selected ? selectedLabelColor : unselectedLabelColor;
    final labelStyle = (selected ? selectedLabelStyle : unselectedLabelStyle)
        .copyWith(color: labelColor);

    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: AppInteractiveSurface(
        onTap: () => onTabSelected(index),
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
}
