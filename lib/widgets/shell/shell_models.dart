import 'package:material_ui/material_ui.dart';

enum AppDrawerBadge { notifications }

@immutable
class DesktopTopBarConfig {
  const DesktopTopBarConfig({
    required this.title,
    required this.fallbackPath,
    required this.isBackEnabled,
  });

  final String title;
  final String? fallbackPath;
  final bool isBackEnabled;
}

@immutable
class AppNavItem {
  const AppNavItem({
    required this.name,
    required this.label,
    required this.path,
    required this.icon,
    this.activeIcon,
    this.sectionLabel,
    this.pushMode = false,
    this.badge,
  });

  final String name;
  final String label;
  final String path;
  final IconData icon;

  /// 选中态使用的实心图标；`null` 时回退到 [icon]。
  final IconData? activeIcon;

  /// 该目的地所属分区的标题。`null` 表示其前不渲染分区标题（如概览置顶）。
  final String? sectionLabel;

  /// 为 true 时点击侧栏使用 `push` 而非 `go`（如收藏/最近播放/最近浏览）。
  final bool pushMode;
  final AppDrawerBadge? badge;
}

@immutable
class AppDrawerSection {
  const AppDrawerSection({
    required this.id,
    required this.header,
    required this.entries,
  });

  final String id;
  final String header;
  final List<AppDrawerEntry> entries;
}

@immutable
class AppDrawerEntry {
  const AppDrawerEntry({
    required this.key,
    this.path,
    this.onTap,
    required this.label,
    required this.icon,
    this.badge,
    this.visible,
  }) : assert(path != null || onTap != null, '条目必须能导航或触发动作');

  final String key;

  /// 点击后跳转的路由路径；纯动作条目为 null。
  final String? path;

  /// 纯动作条目点击后的回调，优先于 [path]。
  final VoidCallback? onTap;

  final String label;
  final IconData icon;
  final AppDrawerBadge? badge;
  final bool Function()? visible;
}
