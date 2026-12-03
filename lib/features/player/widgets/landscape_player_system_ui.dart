import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/immersive_system_ui.dart';
import 'package:sakuramedia/widgets/base/media/video/player_screen_orientation.dart';

/// 播放页统一声明沉浸式系统栏样式。
///
/// 播放页是 shell 之外的独立路由，不继承移动壳层的 `AnnotatedRegion`；这里固定
/// 透明底 + 浅色图标，旋转过程中系统栏即使短暂复现也不会沿用壳层的白色
/// surfaceCard 底色。
const SystemUiOverlayStyle playerImmersiveSystemOverlayStyle =
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    );

Widget wrapWithPlayerImmersiveOverlay(Widget child) {
  return AnnotatedRegion<SystemUiOverlayStyle>(
    value: playerImmersiveSystemOverlayStyle,
    child: child,
  );
}

/// 进入播放页：按方向锁状态应用屏幕方向并隐藏系统栏。
Future<void> enterLandscapePlayerSystemUi({bool lockLandscape = true}) async {
  await setImmersiveSystemUi(enabled: true);
  await applyPlayerOrientationLock(locked: lockLandscape);
}

/// 退出播放页：恢复系统栏并解除方向锁定，交给系统默认。
Future<void> restoreSystemUiAfterLandscapePlayer() async {
  await setImmersiveSystemUi(enabled: false);
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    setImmersiveSystemUi(enabled: false);
  });
}
