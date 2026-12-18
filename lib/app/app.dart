import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/app/appearance_store.dart';
import 'package:sakuramedia/app/first_login_performance_hint.dart';
import 'package:sakuramedia/app/first_subscription_hint.dart';
import 'package:sakuramedia/app/language/language_store.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/network_permission_hint.dart';
import 'package:sakuramedia/app/network_proxy_store.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/app/web_usage_notice.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/app/providers/network_proxy_providers.dart';
import 'package:sakuramedia/app/window_bootstrap_desktop.dart'
    show applyDesktopWindowAppearance;
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/activity/providers/announcement_feed_provider.dart';
import 'package:sakuramedia/features/activity/widgets/critical_announcement_host.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_router.dart';
import 'package:sakuramedia/routes/routes_desktop.dart';
import 'package:sakuramedia/routes/routes_mobile.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 允许发起拖拽滚动的指针类型集合(应用全局 [ScrollConfiguration] 使用)。
///
/// 必须为 [PointerDeviceKind] 全集 —— 尤其不能漏掉 [PointerDeviceKind.unknown]:
/// 无障碍服务 / 远程控制工具(如 Android VoiceAccess、RustDesk 经
/// `AccessibilityService.dispatchGesture` 注入的滑动手势)上报的 pointer kind
/// 即为 unknown,缺它会导致这类来源只能点击、无法滚动(Flutter 框架默认集合
/// `_kTouchLikeDeviceTypes` 同样包含 unknown,原因一致)。
const Set<PointerDeviceKind> kAppScrollDragDevices = <PointerDeviceKind>{
  PointerDeviceKind.touch,
  PointerDeviceKind.mouse,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
  PointerDeviceKind.trackpad,
  PointerDeviceKind.unknown,
};

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.platformOverride,
    this.sessionStore,
    this.appearanceStore,
    this.languageStore,
    this.networkProxyStore,
    this.onboardingStore,
    this.announcementStateStore,
    this.observers,
    this.providerOverrides = const <Override>[],
    this.appOverlayBuilder,
    this.showWebUsageNotice = kIsWeb,
  });

  final AppPlatform? platformOverride;
  final SessionStore? sessionStore;

  /// 外观偏好存储；生产传 SharedPreferences 实现，测试/预览默认内存实现。
  final AppearanceStore? appearanceStore;

  /// 界面语言存储；生产传 SharedPreferences 实现，测试/预览默认内存实现。
  final AppLanguageStore? languageStore;

  /// 全局 HTTP 代理存储；生产传 SharedPreferences 实现，测试/预览默认内存实现。
  final NetworkProxyStore? networkProxyStore;

  /// 一次性上手提示存储；生产传 SharedPreferences 实现，测试/预览默认内存实现。
  final OnboardingStore? onboardingStore;

  /// 公告已读/严重公告确认状态；生产传 SharedPreferences 实现。
  final AnnouncementStateStore? announcementStateStore;

  /// 挂到组合根 [ProviderScope] 上的观察者。
  ///
  /// 生产不传。给 `test/app_test.dart` 的路由冒烟用：provider 在 build 里抛的
  /// 异常会被 Riverpod 收进 `AsyncError`、由页面渲染成普通错误态，从外面看不出
  /// 是「接线错了」还是「后端没连上」；挂 `providerDidFail` 才分得清。
  final List<ProviderObserver>? observers;

  /// 组合根额外注入的 Riverpod overrides（供在线交互式 Demo 注入内存模拟后端）。
  final List<Override> providerOverrides;

  /// 可选全局浮层包装器，位于主题、多语言与路由之上（供在线 Demo 挂载模式提示条）。
  final Widget Function(BuildContext context, Widget child)? appOverlayBuilder;

  /// 是否在每次打开应用时弹出 Web 端使用提示与客户端下载引导。
  final bool showWebUsageNotice;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late AppPlatform _platform;
  late SessionStore _activeSessionStore;
  late AppearanceStore _activeAppearanceStore;
  late AppLanguageStore _activeLanguageStore;
  late NetworkProxyStore _activeNetworkProxyStore;
  late OnboardingStore _activeOnboardingStore;
  late AnnouncementStateStore _activeAnnouncementStateStore;
  late GoRouter _router;
  late bool _ownsSessionStore;

  @override
  void initState() {
    super.initState();
    _initializeAppState();
  }

  @override
  void didUpdateWidget(covariant MyApp oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.platformOverride == widget.platformOverride &&
        oldWidget.sessionStore == widget.sessionStore &&
        oldWidget.languageStore == widget.languageStore &&
        oldWidget.networkProxyStore == widget.networkProxyStore &&
        oldWidget.onboardingStore == widget.onboardingStore &&
        oldWidget.announcementStateStore == widget.announcementStateStore) {
      return;
    }

    _disposeAppState();
    _initializeAppState();
  }

  @override
  void dispose() {
    _disposeAppState();
    super.dispose();
  }

  void _initializeAppState() {
    _platform = resolveAppPlatform(override: widget.platformOverride);
    _ownsSessionStore = widget.sessionStore == null;
    _activeSessionStore = widget.sessionStore ?? SessionStore.inMemory();
    _activeAppearanceStore =
        widget.appearanceStore ?? InMemoryAppearanceStore();
    _activeLanguageStore = widget.languageStore ?? InMemoryLanguageStore();
    _activeNetworkProxyStore =
        widget.networkProxyStore ?? InMemoryNetworkProxyStore();
    _activeOnboardingStore =
        widget.onboardingStore ?? InMemoryOnboardingStore();
    _activeAnnouncementStateStore =
        widget.announcementStateStore ?? InMemoryAnnouncementStateStore();
    _router = buildAppRouter(_platform, _activeSessionStore);
  }

  void _disposeAppState() {
    _router.dispose();
    if (_ownsSessionStore) {
      _activeSessionStore.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 组合根：将外部 Store 实例注入 ProviderScope；key 绑定会话实例，
    // `didUpdateWidget` 换 sessionStore 时重建整棵容器树。
    return AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: ProviderScope(
        key: ObjectKey(_activeSessionStore),
        overrides: [
          sessionStoreProvider.overrideWithValue(_activeSessionStore),
          appearanceStoreProvider.overrideWithValue(_activeAppearanceStore),
          appLanguageStoreProvider.overrideWithValue(_activeLanguageStore),
          networkProxyStoreProvider.overrideWithValue(_activeNetworkProxyStore),
          announcementStateStoreProvider.overrideWithValue(
            _activeAnnouncementStateStore,
          ),
          onboardingStoreProvider.overrideWithValue(_activeOnboardingStore),
          ...widget.providerOverrides,
        ],
        observers: widget.observers,
        child: AppPlatformScope(
          platform: _platform,
          child: _SakuraApp(
            platform: _platform,
            router: _router,
            onboardingStore: _activeOnboardingStore,
            appOverlayBuilder: widget.appOverlayBuilder,
            showWebUsageNotice: widget.showWebUsageNotice,
          ),
        ),
      ),
    );
  }
}

/// 主题装配层：读外观偏好，构建明暗主题并同步平台窗口外观。
class _SakuraApp extends ConsumerStatefulWidget {
  const _SakuraApp({
    required this.platform,
    required this.router,
    required this.onboardingStore,
    this.appOverlayBuilder,
    this.showWebUsageNotice = false,
  });

  final AppPlatform platform;
  final GoRouter router;
  final OnboardingStore onboardingStore;
  final Widget Function(BuildContext context, Widget child)? appOverlayBuilder;
  final bool showWebUsageNotice;

  @override
  ConsumerState<_SakuraApp> createState() => _SakuraAppState();
}

class _SakuraAppState extends ConsumerState<_SakuraApp>
    with WidgetsBindingObserver {
  bool _playerShortcutsHintClaimed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant _SakuraApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onboardingStore != widget.onboardingStore) {
      _playerShortcutsHintClaimed = false;
    }
  }

  bool _claimPlayerShortcutsHint() {
    if (_playerShortcutsHintClaimed ||
        widget.onboardingStore.hasSeenPlayerShortcutsHint) {
      return false;
    }
    _playerShortcutsHintClaimed = true;
    unawaited(widget.onboardingStore.markPlayerShortcutsHintSeen());
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Brightness get _platformBrightness =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  GlobalKey<NavigatorState> get _rootNavigatorKey => switch (widget.platform) {
    AppPlatform.desktop => desktopRootNavigatorKey,
    AppPlatform.mobile => mobileRootNavigatorKey,
  };

  void _openDownloadSelectionPolicy() {
    if (widget.platform == AppPlatform.mobile) {
      widget.router.push(mobileSettingsDownloadSelectionPath);
      return;
    }
    ref
        .read(configurationTabRequestProvider.notifier)
        .request('configuration-tab-download-selection');
    widget.router.go(desktopConfigurationPath);
  }

  @override
  void didChangePlatformBrightness() {
    // 只有跟随系统才需要响应：同步 toast 样式与原生窗口外观；
    // 固定明/暗模式不随系统切换变化。
    final appearance = ref.read(appearanceProvider);
    if (appearance.themeMode != ThemeMode.system) {
      return;
    }
    unawaited(
      applyDesktopWindowAppearance(
        brightness: _platformBrightness,
        windowVibrancy: appearance.windowVibrancy,
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    final language = ref.watch(appLanguageControllerProvider);

    ref.listen(appearanceProvider, (previous, next) {
      if (previous == null) {
        return;
      }
      if (previous.surfaceStyle != next.surfaceStyle) {
        unawaited(
          AppSurfaceRuntime.ensureInitialized(style: next.surfaceStyle),
        );
      }
      final previousBrightness = effectiveBrightness(
        previous,
        _platformBrightness,
      );
      final nextBrightness = effectiveBrightness(next, _platformBrightness);
      if (previousBrightness != nextBrightness ||
          previous.windowVibrancy != next.windowVibrancy) {
        unawaited(
          applyDesktopWindowAppearance(
            brightness: nextBrightness,
            windowVibrancy: next.windowVibrancy,
          ),
        );
      }
    });

    final themeColor = appearance.themeColor;
    final lightTheme = switch (widget.platform) {
      AppPlatform.mobile => buildSakuraMobileThemeData(themeColor: themeColor),
      AppPlatform.desktop => buildSakuraDesktopThemeData(
        themeColor: themeColor,
      ),
    };
    final darkTheme = switch (widget.platform) {
      AppPlatform.mobile => buildSakuraMobileThemeData(
        themeColor: themeColor,
        brightness: Brightness.dark,
      ),
      AppPlatform.desktop => buildSakuraDesktopThemeData(
        themeColor: themeColor,
        brightness: Brightness.dark,
      ),
    };

    return WebUsageNoticeHost(
      enabled: widget.showWebUsageNotice,
      platform: widget.platform,
      navigatorKey: _rootNavigatorKey,
      child: NetworkPermissionHintHost(
      platform: widget.platform,
      navigatorKey: _rootNavigatorKey,
      child: CriticalAnnouncementHost(
        sessionStore: ref.read(sessionStoreProvider),
        navigatorKey: _rootNavigatorKey,
        isLoginPage: () =>
            widget.router.routerDelegate.currentConfiguration.uri.path ==
            loginPath,
        child: FirstLoginPerformanceHintHost(
          sessionStore: ref.read(sessionStoreProvider),
          onboardingStore: widget.onboardingStore,
          platform: widget.platform,
          navigatorKey: _rootNavigatorKey,
          isLoginPage: () =>
              widget.router.routerDelegate.currentConfiguration.uri.path ==
              loginPath,
          shouldSuppress: () => ref
              .read(announcementFeedProvider)
              .criticalUnacknowledged
              .isNotEmpty,
          child: FirstSubscriptionHintHost(
            onboardingStore: widget.onboardingStore,
            platform: widget.platform,
            navigatorKey: _rootNavigatorKey,
            onOpenDownloadSelectionPolicy: _openDownloadSelectionPolicy,
            child: MaterialApp.router(
              onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
              debugShowCheckedModeBanner: false,
              locale: language.locale,
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              theme: lightTheme,
              darkTheme: darkTheme,
              themeMode: appearance.themeMode,
              routerConfig: widget.router,
              builder: (context, child) {
                final content = AppImageFullscreenHost(
                  child: ScrollConfiguration(
                    behavior: const MaterialScrollBehavior().copyWith(
                      dragDevices: kAppScrollDragDevices,
                      scrollbars: false,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
                final wrappedContent =
                    widget.appOverlayBuilder?.call(context, content) ?? content;
                // Windows 无边框由 runner 原生实现，不需要 Dart 边缘热区。
                // ignore: deprecated_member_use
                return AppSurfaceStyleScope(
                  style: appearance.surfaceStyle,
                  child: MaterialUiCompatibilityBridge(
                    child: OKToast(
                      child: SakuraDesktopShortcutHintScope(
                        claimHint: _claimPlayerShortcutsHint,
                        child: wrappedContent,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }
}
