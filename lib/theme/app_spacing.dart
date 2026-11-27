import 'package:material_ui/material_ui.dart';

/// 全局间距标尺常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppSpacing {
  const AppSpacing.defaults();

  final double xs = 4;
  final double sm = 8;
  final double md = 12;
  final double lg = 16;
  final double xl = 24;
  final double xxl = 32;
  final double xxxl = 40;
}

extension AppSpacingThemeDataX on ThemeData {
  AppSpacing get appSpacing => const AppSpacing.defaults();
}

extension AppSpacingBuildContextX on BuildContext {
  AppSpacing get appSpacing => const AppSpacing.defaults();
}
