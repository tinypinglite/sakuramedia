import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sakuramedia/app/app.dart';
import 'package:sakuramedia/app/appearance_store.dart';
import 'package:sakuramedia/app/bootstrap.dart';
import 'package:sakuramedia/app/demo/demo_banner.dart';
import 'package:sakuramedia/app/demo/demo_http_client_adapter.dart';
import 'package:sakuramedia/app/demo/demo_state.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/language_store.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/app_update_check_provider.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/theme/app_theme_color.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 在线交互式 Demo 专用入口（编译命令：`flutter build web --release -t lib/main_demo.dart`）。
///
/// 与生产入口 `lib/main.dart` 完全隔离：不请求真实后端，预置登录会话并把 `ApiClient`
/// 挂接到 [DemoHttpClientAdapter]，所有增删改操作仅驻留内存。
Future<void> main() async {
  await bootstrapApplication();
  await AppSurfaceRuntime.ensureInitialized(style: AppSurfaceStyle.flat);

  final initialLanguage = _resolveInitialDemoLanguage();
  final baseUrl = resolveDemoBaseUrl();
  final basePathPrefix = Uri.tryParse(baseUrl)?.path ?? '';
  final demoState = DemoState()..accountLanguage = initialLanguage.apiTag;
  final initialSession = await _buildLoggedInDemoSession(baseUrl);

  runApp(
    _SakuraDemoRoot(
      demoState: demoState,
      baseUrl: baseUrl,
      basePathPrefix: basePathPrefix,
      initialLanguage: initialLanguage,
      initialSession: initialSession,
    ),
  );
}

String resolveDemoBaseUrl() {
  if (!kIsWeb) {
    return 'https://demo.sakuramedia.local';
  }
  final resolved = Uri.base.resolve('.').toString();
  return resolved.endsWith('/')
      ? resolved.substring(0, resolved.length - 1)
      : resolved;
}

AppLanguage _resolveInitialDemoLanguage() {
  final langParam = Uri.base.queryParameters['lang']?.trim().toLowerCase();
  if (langParam != null && langParam.isNotEmpty) {
    return langParam.startsWith('en') ? AppLanguage.en : AppLanguage.zhCN;
  }
  final systemCode =
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return systemCode.toLowerCase().startsWith('zh')
      ? AppLanguage.zhCN
      : AppLanguage.en;
}

Future<SessionStore> _buildLoggedInDemoSession(String baseUrl) async {
  final session = SessionStore.inMemory();
  await session.saveBaseUrl(baseUrl);
  await session.saveTokens(
    accessToken: 'demo-access-token',
    refreshToken: 'demo-refresh-token',
    expiresAt: DateTime.utc(2035, 1, 1),
  );
  return session;
}

class _NoOpAppUpdateCheck extends AppUpdateCheck {
  @override
  AppUpdateCheckState build() => AppUpdateCheckState.initial;
}

class _SakuraDemoRoot extends StatefulWidget {
  const _SakuraDemoRoot({
    required this.demoState,
    required this.baseUrl,
    required this.basePathPrefix,
    required this.initialLanguage,
    required this.initialSession,
  });

  final DemoState demoState;
  final String baseUrl;
  final String basePathPrefix;
  final AppLanguage initialLanguage;
  final SessionStore initialSession;

  @override
  State<_SakuraDemoRoot> createState() => _SakuraDemoRootState();
}

class _SakuraDemoRootState extends State<_SakuraDemoRoot> {
  late SessionStore _sessionStore;
  late AppearanceStore _appearanceStore;
  late AppLanguageStore _languageStore;
  late OnboardingStore _onboardingStore;

  @override
  void initState() {
    super.initState();
    _sessionStore = widget.initialSession;
    _appearanceStore = InMemoryAppearanceStore(
      const AppearanceSettings(
        themeMode: ThemeMode.system,
        themeColor: AppThemeColor.crimson,
        surfaceStyle: AppSurfaceStyle.flat,
        windowVibrancy: false,
      ),
    );
    _languageStore = InMemoryLanguageStore(widget.initialLanguage);
    _onboardingStore = _buildDemoOnboardingStore();
  }

  @override
  void dispose() {
    _sessionStore.dispose();
    super.dispose();
  }

  OnboardingStore _buildDemoOnboardingStore() {
    return InMemoryOnboardingStore()
      ..markPerformanceHintSeen()
      ..markMovieSubscriptionHintSeen()
      ..markActorSubscriptionHintSeen()
      ..markPlayerThumbnailHintSeen();
  }

  Future<void> _resetDemo() async {
    final currentLang = _languageStore.read() ?? widget.initialLanguage;
    widget.demoState.reset();
    widget.demoState.accountLanguage = currentLang.apiTag;
    final freshSession = await _buildLoggedInDemoSession(widget.baseUrl);
    if (!mounted) {
      freshSession.dispose();
      return;
    }
    final oldSession = _sessionStore;
    setState(() {
      _sessionStore = freshSession;
      _onboardingStore = _buildDemoOnboardingStore();
    });
    scheduleMicrotask(oldSession.dispose);
  }

  List<Override> _buildOverrides() {
    return <Override>[
      appPackageInfoLoaderProvider.overrideWithValue(
        () async => PackageInfo(
          appName: 'SakuraMedia',
          packageName: 'sakuramedia.demo',
          version: '0.18.0-demo',
          buildNumber: '180',
          buildSignature: '',
        ),
      ),
      appUpdateCheckProvider.overrideWith(_NoOpAppUpdateCheck.new),
      apiClientProvider.overrideWith((ref) {
        final client = ApiClient(
          sessionStore: ref.watch(sessionStoreProvider),
          languageProvider: () =>
              ref.read(appLanguageControllerProvider).apiTag,
          localizationsProvider: () => ref.read(appLocalizationsProvider),
          clientPlatformProvider: resolveClientPlatformName,
          clientVersionLoader: () async => '0.18.0-demo',
        );
        final fallbackAdapter = client.rawDio.httpClientAdapter;
        final demoAdapter = DemoHttpClientAdapter(
          state: widget.demoState,
          assetFallbackAdapter: fallbackAdapter,
          basePathPrefix: widget.basePathPrefix,
        );
        client.rawDio.httpClientAdapter = demoAdapter;
        client.rawRefreshDio.httpClientAdapter = demoAdapter;
        ref.onDispose(client.dispose);
        return client;
      }),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MyApp(
      sessionStore: _sessionStore,
      appearanceStore: _appearanceStore,
      languageStore: _languageStore,
      onboardingStore: _onboardingStore,
      providerOverrides: _buildOverrides(),
      showWebUsageNotice: false,
      appOverlayBuilder: (context, child) => DemoModeOverlay(
        onReset: () => unawaited(_resetDemo()),
        child: child,
      ),
    );
  }
}
