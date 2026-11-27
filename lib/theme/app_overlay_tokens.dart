import 'package:material_ui/material_ui.dart';

/// 浮层、菜单与播放器叠层尺寸及透明度常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppOverlayTokens {
  const AppOverlayTokens.defaults();

  final double surfaceRadius = 18;
  final double popoverRadius = 24;
  final double surfaceShadowAlpha = 0.22;

  /// hover 叠色透明度，目前由主题给 Material 内置控件兜底，以及登录页、
  /// 下拉选择、播放器浮层等自绘 hover 使用。自研可点组件（AppInteractiveSurface）
  /// 不做 hover 底色。
  final double hoverAlpha = 0.08;

  /// 按下态叠加的中性色透明度，主题用它给 Material 内置控件的 overlayColor
  /// 兜底；自研可点组件的按下反馈是整体变淡，见 `app_interactive_surface.dart`。
  final double pressAlpha = 0.12;

  final double menuVerticalPadding = 6;
  final double drawerVerticalPadding = 8;
  final double menuGap = 6;
  final double menuItemHeight = 40;
  final double controlMinWidth = 48;
  final double controlMinHeight = 34;
  final double controlHorizontalPadding = 6;
  final double controlVerticalPadding = 4;
  final double controlSideGap = 14;
  final double controlTrailingGap = 14;
  final double controlCheckSlotWidth = 24;
  final double controlCheckIconSize = 18;
  final double menuWidthSm = 144;
  final double menuWidthMd = 188;
  final double playerDrawerWidth = 196;
  final double playerSubtitleMenuWidth = 300;
  final double playerInfoDrawerWidth = 360;
  final double playerDrawerHorizontalInset = 10;
  final double playerControlBarHorizontalInset = 12;
  final double playerControlBarTopInset = 18;
  final double playerSeekBarHorizontalInset = 30;
  final double playerSeekBarBottomInset = 75;
  final double playerBackBadgeMaxWidth = 280;
  final double playerBackBadgeMinHeight = 44;
  final double playerBackOverlayTop = 24;
  final double playerBackOverlayLeft = 12;

  BorderRadius get surfaceBorderRadius => BorderRadius.circular(surfaceRadius);
  BorderRadius get popoverBorderRadius => BorderRadius.circular(popoverRadius);
}

extension AppOverlayTokensThemeDataX on ThemeData {
  AppOverlayTokens get appOverlayTokens => const AppOverlayTokens.defaults();
}

extension AppOverlayTokensBuildContextX on BuildContext {
  AppOverlayTokens get appOverlayTokens => const AppOverlayTokens.defaults();
}
