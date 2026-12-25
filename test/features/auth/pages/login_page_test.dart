import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/auth/pages/login_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('password visibility toggle updates the secure field', (
    tester,
  ) async {
    await _pumpLogin(tester);

    EditableText passwordText() {
      return tester.widget<EditableText>(
        find.descendant(
          of: _loginField('密码'),
          matching: find.byType(EditableText),
        ),
      );
    }

    expect(passwordText().obscureText, isTrue);
    await tester.tap(find.byKey(const Key('login-password-toggle')));
    await tester.pump();
    expect(passwordText().obscureText, isFalse);
  });

  testWidgets('successful login persists session and navigates to overview', (
    tester,
  ) async {
    final sessionStore = SessionStore.inMemory();
    final bundle = await createTestApiBundle(sessionStore);
    addTearDown(bundle.dispose);
    addTearDown(sessionStore.dispose);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/auth/tokens',
      body: <String, dynamic>{
        'access_token': 'access-123',
        'refresh_token': 'refresh-456',
        'token_type': 'Bearer',
        'expires_in': 3600,
        'expires_at': DateTime.utc(2099).toIso8601String(),
        'refresh_expires_at': DateTime.utc(2099).toIso8601String(),
        'user': <String, dynamic>{'username': 'account', 'language': 'zh-CN'},
      },
    );

    final router = GoRouter(
      initialLocation: loginPath,
      routes: <RouteBase>[
        GoRoute(
          path: loginPath,
          builder: (_, _) => const LoginPage(platform: AppPlatform.desktop),
        ),
        GoRoute(
          path: desktopOverviewPath,
          builder: (_, _) => const Scaffold(body: Text('overview-ready')),
        ),
      ],
    );
    addTearDown(router.dispose);
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: MaterialApp.router(
          theme: buildSakuraDesktopThemeData(),
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _submitCredentials(tester, password: 'secret');

    expect(find.text('overview-ready'), findsOneWidget);
    expect(sessionStore.baseUrl, 'http://192.168.1.10:38000');
    expect(sessionStore.accessToken, 'access-123');
    expect(sessionStore.refreshToken, 'refresh-456');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'redirecting immediately on saveTokens still applies server language',
    (tester) async {
      final sessionStore = SessionStore.inMemory();
      final bundle = await createTestApiBundle(sessionStore);
      addTearDown(bundle.dispose);
      addTearDown(sessionStore.dispose);
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/auth/tokens',
        body: <String, dynamic>{
          'access_token': 'access-123',
          'refresh_token': 'refresh-456',
          'token_type': 'Bearer',
          'expires_in': 3600,
          'expires_at': DateTime.utc(2099).toIso8601String(),
          'refresh_expires_at': DateTime.utc(2099).toIso8601String(),
          'user': <String, dynamic>{'username': 'account', 'language': 'en'},
        },
      );

      final router = GoRouter(
        initialLocation: loginPath,
        refreshListenable: sessionStore,
        redirect: (_, state) =>
            sessionStore.hasSession && state.uri.path == loginPath
            ? desktopOverviewPath
            : null,
        routes: <RouteBase>[
          GoRoute(
            path: loginPath,
            pageBuilder: (_, _) => const NoTransitionPage<void>(
              child: LoginPage(platform: AppPlatform.desktop),
            ),
          ),
          GoRoute(
            path: desktopOverviewPath,
            pageBuilder: (_, _) => const NoTransitionPage<void>(
              child: Scaffold(body: Text('overview-ready')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: bundle.riverpodOverrides(),
          child: MaterialApp.router(
            theme: buildSakuraDesktopThemeData(),
            locale: const Locale('zh'),
            localizationsDelegates: <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _submitCredentials(tester, password: 'secret');

      expect(find.text('overview-ready'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold)),
        listen: false,
      );
      expect(container.read(appLanguageControllerProvider), AppLanguage.en);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('login failure stays on the page and shows an inline error', (
    tester,
  ) async {
    final bundle = await _pumpLogin(tester);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/auth/tokens',
      statusCode: 401,
      body: <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'invalid_credentials',
          'message': '用户名或密码错误',
        },
      },
    );

    await _submitCredentials(tester, password: 'wrong-password');

    expect(find.byKey(const Key('login-error-message')), findsOneWidget);
    expect(find.text('用户名或密码错误'), findsOneWidget);
    expect(find.text('初始默认：account'), findsNWidgets(2));
    expect(
      find.byKey(const Key('login-local-network-permission-hint')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('macOS transport failure prompts for local network permission', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      final bundle = await _pumpLogin(tester);
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/auth/tokens',
        responder: (options, _) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            message: 'Connection failed',
          );
        },
      );

      await _submitCredentials(tester, password: 'account');

      expect(find.byKey(const Key('login-error-message')), findsOneWidget);
      expect(
        find.byKey(const Key('login-local-network-permission-hint')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
    'compact short viewports scroll cleanly without RenderFlex overflow',
    (tester) async {
      final sessionStore = SessionStore.inMemory();
      final bundle = await createTestApiBundle(sessionStore);
      addTearDown(bundle.dispose);
      addTearDown(sessionStore.dispose);
      addTearDown(tester.view.reset);

      for (final viewport in const <({Size size, bool mobile})>[
        (size: Size(800, 600), mobile: false),
        (size: Size(375, 580), mobile: true),
      ]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport.size;

        await pumpWithProviders(
          tester,
          home: LoginPage(
            platform: viewport.mobile
                ? AppPlatform.mobile
                : AppPlatform.desktop,
          ),
          bundle: bundle,
          mobile: viewport.mobile,
          physicalSize: viewport.size,
          wrap: (child) => child,
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final submitButton = find.byKey(const Key('login-submit-button'));
        await tester.ensureVisible(submitButton);
        await tester.pumpAndSettle();
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final scrollState = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          ),
        );
        expect(scrollState.position.maxScrollExtent, greaterThan(0));
      }
    },
  );
}

Future<TestApiBundle> _pumpLogin(WidgetTester tester) async {
  final sessionStore = SessionStore.inMemory();
  final bundle = await createTestApiBundle(sessionStore);
  addTearDown(bundle.dispose);
  addTearDown(sessionStore.dispose);

  await pumpWithProviders(
    tester,
    home: const LoginPage(platform: AppPlatform.desktop),
    bundle: bundle,
    mobile: false,
    wrap: (child) => child,
  );
  await tester.pumpAndSettle();
  return bundle;
}

Future<void> _submitCredentials(
  WidgetTester tester, {
  required String password,
}) async {
  await tester.enterText(_loginField('服务器地址'), '192.168.1.10:38000');
  await tester.enterText(_loginField('用户名'), 'account');
  await tester.enterText(_loginField('密码'), password);
  await tester.tap(find.byKey(const Key('login-submit-button')));
  await tester.pumpAndSettle();
}

Finder _loginField(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is AppTextField && widget.label == label,
  );
}
