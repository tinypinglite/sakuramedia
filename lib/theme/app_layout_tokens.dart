import 'package:material_ui/material_ui.dart';

/// 全局布局尺寸与响应式断点常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppLayoutTokens {
  const AppLayoutTokens.defaults();

  final double inlineActionButtonSize = 32;
  final double panelIconContainerSize = 48;
  final double segmentedControlHeight = 42;
  final double filterFieldWidthSm = 160;
  final double filterFieldWidthMd = 180;
  final double filterFieldWidthXl = 220;
  final double dialogWidthSm = 420;
  final double dialogWidthMd = 520;
  final double dialogWidthLg = 680;
  final double dialogInsetPadding = 24;

  /// 媒体导入弹窗内目录浏览器的固定视窗高度，保证在最小分辨率下也能显示 ≥5 行条目。
  final double directoryBrowserHeight = 280;

  /// 页面从宽屏双列切到单列/紧凑导航的宽度阈值。
  final double breakpointCompact = 420;

  /// 中型内容区的分栏阈值。
  final double breakpointMedium = 520;

  /// 桌面工作台布局阈值。
  final double breakpointDesktop = 980;
}

extension AppLayoutTokensThemeDataX on ThemeData {
  AppLayoutTokens get appLayoutTokens => const AppLayoutTokens.defaults();
}

extension AppLayoutTokensBuildContextX on BuildContext {
  AppLayoutTokens get appLayoutTokens => const AppLayoutTokens.defaults();
}
