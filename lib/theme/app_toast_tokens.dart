import 'package:material_ui/material_ui.dart';

/// 全局 Toast 胶囊尺寸与字号常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppToastTokens {
  const AppToastTokens.defaults();

  final double maxWidth = 420;
  final double horizontalScreenInset = 24;
  final double minWidth = 96;
  final double minHeight = 44;
  final double borderRadius = 22;
  final double horizontalPadding = 22;
  final double verticalPadding = 14;
  final double textSize = 15;

  BorderRadius get borderRadiusValue => BorderRadius.circular(borderRadius);
}

extension AppToastTokensThemeDataX on ThemeData {
  AppToastTokens get appToastTokens => const AppToastTokens.defaults();
}

extension AppToastTokensBuildContextX on BuildContext {
  AppToastTokens get appToastTokens => const AppToastTokens.defaults();
}
