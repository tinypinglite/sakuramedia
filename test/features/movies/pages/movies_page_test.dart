import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/movies/pages/movies_page.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'desktop quick filter toggles playable and unwatched and preserves combined label with tags',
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

      await tester.tap(find.byKey(const Key('movies-quick-filter-playable')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      var lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'playable');

      await tester.tap(find.byKey(const Key('movies-quick-filter-unwatched')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'playable');
      expect(lastMoviesReq.uri.queryParameters['watch_status'], 'unwatched');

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

      // 同时选中标签与其他筛选时，触发器文案保留未看/可播放摘要而不丢掉，也不丢失标签计数。
      expect(find.textContaining('未看'), findsWidgets);
      expect(find.textContaining('标签 · 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('movies-quick-filter-playable')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      lastMoviesReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/movies',
      );
      expect(lastMoviesReq.uri.queryParameters['status'], 'all');
      expect(lastMoviesReq.uri.queryParameters['watch_status'], 'unwatched');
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
