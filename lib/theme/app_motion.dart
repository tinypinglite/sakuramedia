import 'package:material_ui/material_ui.dart';

/// 应用内 UI 过渡的统一节奏常量。
///
/// 只约束界面动画（淡入、展开、切换）；播放器进度、Cast 进度、
/// 下载/任务轮询等真实时间语义不要使用这里的时长。
/// 不随明暗模式、主题色或平台变化，因此不作为 [ThemeExtension] 注册。
@immutable
class AppMotion {
  const AppMotion.defaults();

  /// 小范围反馈：hover、勾选、颜色切换。
  final Duration fast = const Duration(milliseconds: 120);

  /// 常规显隐与淡入淡出。
  final Duration normal = const Duration(milliseconds: 180);

  /// 面板/抽屉展开。
  final Duration slow = const Duration(milliseconds: 250);

  /// 跨页面或较大区域的过渡。
  final Duration slower = const Duration(milliseconds: 320);

  /// 默认缓动。
  final Curve standard = Curves.easeOutCubic;
}

extension AppMotionThemeDataX on ThemeData {
  AppMotion get appMotion => const AppMotion.defaults();
}

extension AppMotionBuildContextX on BuildContext {
  AppMotion get appMotion => const AppMotion.defaults();
}
