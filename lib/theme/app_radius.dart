import 'package:material_ui/material_ui.dart';

/// 全局圆角标尺常量。
///
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppRadius {
  const AppRadius.defaults();

  final double xs = 4;
  final double sm = 8;
  final double md = 12;
  final double lg = 16;
  final double xl = 28;
  final double pill = 999;

  BorderRadius get xsBorder => BorderRadius.circular(xs);
  BorderRadius get smBorder => BorderRadius.circular(sm);
  BorderRadius get mdBorder => BorderRadius.circular(md);
  BorderRadius get lgBorder => BorderRadius.circular(lg);
  BorderRadius get xlBorder => BorderRadius.circular(xl);
  BorderRadius get pillBorder => BorderRadius.circular(pill);
}

extension AppRadiusThemeDataX on ThemeData {
  AppRadius get appRadius => const AppRadius.defaults();
}

extension AppRadiusBuildContextX on BuildContext {
  AppRadius get appRadius => const AppRadius.defaults();
}
