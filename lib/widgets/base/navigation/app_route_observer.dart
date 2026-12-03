import 'package:material_ui/material_ui.dart';

/// 全局页面级路由观察者：仅监听 [PageRoute]（不响应弹窗/底部抽屉等 [PopupRoute]），
/// 供需要感知页面被其他全屏页面覆盖或恢复的容器（如移动端横屏播放壳）订阅。
final RouteObserver<PageRoute<dynamic>> appPageRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
