import 'package:material_ui/material_ui.dart';

/// 桌面侧栏尺寸常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppSidebarTokens {
  const AppSidebarTokens.defaults();

  final double expandedWidth = 220;

  /// 收起 = 完全隐藏，内容区占满窗口宽度。
  final double collapsedWidth = 0;
  final double itemHeight = 44;

  /// 玻璃面板与窗口边缘之间的留白。
  final double outerInset = 8;

  /// 玻璃面板圆角。
  final double panelRadius = 24;

  /// 展开态在壳层 row 中占据的总宽度：玻璃面板 + 两侧内收边距。
  double get expandedFootprintWidth => expandedWidth + outerInset * 2;
}

extension AppSidebarTokensThemeDataX on ThemeData {
  AppSidebarTokens get appSidebarTokens => const AppSidebarTokens.defaults();
}

extension AppSidebarTokensBuildContextX on BuildContext {
  AppSidebarTokens get appSidebarTokens => const AppSidebarTokens.defaults();
}
