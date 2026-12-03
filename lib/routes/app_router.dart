import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/routes_desktop.dart';
import 'package:sakuramedia/routes/routes_mobile.dart';
import 'package:sakuramedia/widgets/base/navigation/app_route_observer.dart';

GoRouter buildAppRouter(AppPlatform platform, SessionStore sessionStore) =>
    switch (platform) {
      AppPlatform.desktop => buildDesktopRouter(sessionStore: sessionStore),
      AppPlatform.mobile => buildMobileRouter(sessionStore: sessionStore),
    };

GoRouter buildDesktopRouter({required SessionStore sessionStore}) {
  return _buildRouter(
    sessionStore: sessionStore,
    navigatorKey: desktopRootNavigatorKey,
    routes: buildDesktopRouteTree(),
    rootRedirectPath: desktopOverviewPath,
  );
}

GoRouter buildMobileRouter({required SessionStore sessionStore}) {
  return _buildRouter(
    sessionStore: sessionStore,
    navigatorKey: mobileRootNavigatorKey,
    routes: buildMobileRouteTree(),
    rootRedirectPath: mobileOverviewPath,
  );
}

GoRouter _buildRouter({
  required SessionStore sessionStore,
  required GlobalKey<NavigatorState> navigatorKey,
  required List<RouteBase> routes,
  required String rootRedirectPath,
}) {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: '/',
    refreshListenable: sessionStore,
    observers: <NavigatorObserver>[
      _AppTooltipNavigatorObserver(),
      appPageRouteObserver,
    ],
    routes: routes,
    redirect: (context, state) {
      final path = state.uri.path;
      final hasSession = sessionStore.hasSession;
      final isLoginPage = path == loginPath;

      if (!hasSession && !isLoginPage) {
        return loginPath;
      }
      if (hasSession && isLoginPage) {
        return rootRedirectPath;
      }
      if (path == '/') {
        return hasSession ? rootRedirectPath : loginPath;
      }
      return null;
    },
  );
}

/// 导航变化时关闭已经打开的 Tooltip。
///
/// Flutter 3.47 的 Tooltip overlay 在被不透明路由遮住后仍会留在
/// Overlay theater 中；此时窗口尺寸变化可能触发 OverlayPortal 的尺寸断言。
/// 路由切换时先让现有 Tooltip 收起，避免它们跨路由继续持有 overlay child。
class _AppTooltipNavigatorObserver extends NavigatorObserver {
  void _dismissTooltips() {
    Tooltip.dismissAllToolTips();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissTooltips();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissTooltips();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _dismissTooltips();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissTooltips();
  }
}
