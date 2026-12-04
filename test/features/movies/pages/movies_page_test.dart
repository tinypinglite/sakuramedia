import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/movies/pages/movies_page.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'desktop scheme A filter bar separates dimensions, shows dynamic resolution and non-duplicating more popover',
    (tester) async {
      final bundle = await createTestApiBundle();
      addTearDown(bundle.dispose);
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movies',
        body: _emptyMoviesPage(),
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/tags',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'tag_id': 1, 'name': '标签一', 'movie_count': 10},
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/media-tags',
        body: const <dynamic>[],
      );

      final router = await _pumpMoviesPage(
        tester,
        bundle: bundle,
        mobile: false,
      );

      expect(
        find.byKey(const Key('movies-filter-pill-status')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('movies-filter-pill-watch')), findsOneWidget);
      expect(find.byKey(const Key('movies-filter-pill-year')), findsOneWidget);
      expect(find.byKey(const Key('movies-filter-pill-tag')), findsOneWidget);
      expect(find.byKey(const Key('movies-filter-pill-more')), findsOneWidget);
      expect(
        find.byKey(const Key('movies-filter-pill-resolution')),
        findsNothing,
      );

      // 选择状态 = 可播放，自动关闭弹层并动态出现「分辨率」胶囊。
      await tester.tap(find.byKey(const Key('movies-filter-pill-status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可播放'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      var lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'playable');
      expect(
        find.byKey(const Key('movies-filter-pill-resolution')),
        findsOneWidget,
      );

      // 选择观看状态 = 未看。
      await tester.tap(find.byKey(const Key('movies-filter-pill-watch')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('未看'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'playable');
      expect(lastMoviesReq.uri.queryParameters['watch_status'], 'unwatched');

      // 选中标签后，标签胶囊独立显示计数，不遮盖状态/观看文案。
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MoviesPage)),
      );
      container
          .read(
            tagSelectionProvider(
              const TagSelectionScope.custom(
                instanceKey: 'desktop:movies:tags',
                preload: false,
              ),
            ).notifier,
          )
          .toggle(1);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('movies-filter-pill-status')),
          matching: find.text('可播放'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('movies-filter-pill-watch')),
          matching: find.text('未看'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('movies-filter-pill-tag')),
          matching: find.text('标签 · 1'),
        ),
        findsOneWidget,
      );

      // 打开「更多」，确认与顶栏零重复且可选低频项。
      await tester.tap(find.byKey(const Key('movies-filter-pill-more')));
      await tester.pumpAndSettle();
      expect(find.text('观看状态'), findsNothing);
      expect(find.text('发行年份'), findsNothing);
      await tester.tap(find.text('FC2'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['number_source'], 'fc2');

      // 关闭「更多」浮层后，通过次级摘要条点击重置全部。
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('重置').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'all');
      expect(lastMoviesReq.uri.queryParameters['watch_status'], isNull);
      expect(lastMoviesReq.uri.queryParameters['number_source'], 'all');
      expect(
        find.byKey(const Key('movies-filter-pill-resolution')),
        findsNothing,
      );
      expect(router.routeInformationProvider.value.uri.path, desktopMoviesPath);
    },
  );

  testWidgets('mobile movies header has search button routing to search', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies',
      body: _emptyMoviesPage(),
    );

    final router = await _pumpMoviesPage(tester, bundle: bundle, mobile: true);
    final searchButton = find.byKey(const Key('mobile-movies-search-button'));
    expect(searchButton, findsOneWidget);

    await tester.tap(searchButton);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, mobileSearchPath);
  });

  testWidgets('mobile discovery hub has search button routing to search', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/recommendations/movies',
      body: _emptyMoviesPage(),
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/recommendations/moments',
      body: _emptyMoviesPage(),
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/discover/taste-profile',
      body: const <String, dynamic>{
        'top_tags': <dynamic>[],
        'top_actors': <dynamic>[],
        'recent_watched_count': 0,
      },
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    GoRouter.optionURLReflectsImperativeAPIs = true;
    final router = GoRouter(
      initialLocation: mobileDiscoverPath,
      routes: <RouteBase>[
        GoRoute(
          path: mobileDiscoverPath,
          builder: (_, _) => const Scaffold(
            body: SafeArea(child: DiscoveryHubPage(mobile: true)),
          ),
        ),
        GoRoute(
          path: mobileSearchPath,
          builder: (_, _) => const Scaffold(body: Text('mobile-search-page')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      AppSurfaceRuntime.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: bundle.riverpodOverrides(),
          child: AppPlatformScope(
            platform: AppPlatform.mobile,
            child: MaterialApp.router(
              theme: sakuraMobileThemeData,
              locale: const Locale('zh'),
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final searchButton = find.byKey(
      const Key('mobile-discovery-search-button'),
    );
    expect(searchButton, findsOneWidget);
    await tester.tap(searchButton);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, mobileSearchPath);
  });
}

Future<GoRouter> _pumpMoviesPage(
  WidgetTester tester, {
  required TestApiBundle bundle,
  required bool mobile,
}) async {
  tester.view.physicalSize = mobile
      ? const Size(390, 844)
      : const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  GoRouter.optionURLReflectsImperativeAPIs = true;
  final router = GoRouter(
    initialLocation: mobile ? mobileMoviesPath : desktopMoviesPath,
    routes: <RouteBase>[
      GoRoute(
        path: mobile ? mobileMoviesPath : desktopMoviesPath,
        builder: (_, _) => Scaffold(body: MoviesPage(mobile: mobile)),
      ),
      GoRoute(
        path: mobile ? mobileSearchPath : desktopSearchPath,
        builder: (_, _) => const Scaffold(body: Text('search-target')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: AppPlatformScope(
          platform: mobile ? AppPlatform.mobile : AppPlatform.desktop,
          child: MaterialApp.router(
            theme: mobile ? sakuraMobileThemeData : sakuraDesktopThemeData,
            locale: const Locale('zh'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Map<String, dynamic> _emptyMoviesPage() => const <String, dynamic>{
  'items': <dynamic>[],
  'page': 1,
  'page_size': 24,
  'total': 0,
};
