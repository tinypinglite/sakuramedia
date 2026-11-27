import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/downloads/presentation/pages/desktop/download_tasks_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_target.dart';
import 'package:sakuramedia/routes/app_router.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_api_bundle.dart';

void main() {
  test('desktop fallback metadata only accepts desktop paths', () {
    expect(
      AppRouteExtra.fallbackPathOf(
        const AppRouteExtra(fallbackPath: '/desktop/library/movies'),
        platform: AppPlatform.desktop,
      ),
      '/desktop/library/movies',
    );
    expect(
      AppRouteExtra.fallbackPathOf(
        const AppRouteExtra(fallbackPath: '/mobile/overview'),
        platform: AppPlatform.desktop,
      ),
      isNull,
    );
    expect(
      AppRouteExtra.fallbackPathOf(
        '/desktop/library/actors',
        platform: AppPlatform.desktop,
      ),
      '/desktop/library/actors',
    );
    expect(
      AppRouteExtra.fallbackPathOf(
        '/mobile/library/actors',
        platform: AppPlatform.mobile,
      ),
      '/mobile/library/actors',
    );
  });

  test('path parameters are URI encoded', () {
    expect(
      DesktopRoutes.movieDetail(movieNumber: 'ABC 001').path,
      '/desktop/library/movies/ABC%20001',
    );
    expect(
      MobileRoutes.movieDetail(movieNumber: 'ABC 001').path,
      '/mobile/library/movies/ABC%20001',
    );
    expect(
      DesktopRoutes.search(query: 'hello world').path,
      '/desktop/search/hello%20world',
    );
  });

  test('merged playback media ids keep click order in route query', () {
    final target = DesktopRoutes.moviePlayer(
      movieNumber: 'ABC-001',
      mergedLibraryId: 3,
      mergedMediaIds: const <int>[12, 10],
    );

    expect(
      Uri.parse(target.location).queryParameters['mergedMediaIds'],
      '12,10',
    );
    expect(parseMergedMediaIds('12,10'), <int>[12, 10]);
    expect(parseMergedMediaIds('12,12'), isEmpty);
    expect(parseMergedMediaIds('12'), isEmpty);
    expect(parseMergedMediaIds('12,0'), isEmpty);
    expect(parseMergedMediaIds('12,x'), isEmpty);
    expect(parseMergedMediaIds(null), isNull);
  });

  test('default query values are omitted from outbound URLs', () {
    expect(DesktopRoutes.search(query: 'abc').location, '/desktop/search/abc');
    expect(DesktopRoutes.imageSearch().location, '/desktop/search/image');
    expect(
      DesktopRoutes.clipCollectionPlay(collectionId: 5).location,
      '/desktop/library/clip-collections/5/play',
    );
    expect(
      DesktopRoutes.videoCollectionPlay(collectionId: 5).location,
      '/desktop/library/video-collections/5/play',
    );
    expect(
      DesktopRoutes.movieSeries(seriesId: 7, seriesName: '   ').location,
      '/desktop/library/movies/series/7',
    );
  });

  testWidgets('desktop detail targets keep fallback metadata in route extra', (
    tester,
  ) async {
    Object? routeExtra;
    late BuildContext actionContext;
    final router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (context, state) => Builder(
            builder: (context) {
              actionContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
        for (final path in <String>[
          '/desktop/library/movies/:movieNumber',
          '/desktop/library/movies/series/:seriesId',
          '/desktop/library/actors/:actorId',
          '/desktop/library/playlists/:playlistId',
          '/desktop/library/movies/:movieNumber/player',
          '/desktop/search',
          '/desktop/search/:query',
        ])
          GoRoute(
            path: path,
            builder: (context, state) {
              routeExtra = state.extra;
              return const SizedBox.shrink();
            },
          ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    Future<void> reset() async {
      router.go('/home');
      await tester.pumpAndSettle();
      routeExtra = null;
    }

    await _pushAndSettle(
      tester,
      router,
      () => DesktopRoutes.movieDetail(
        movieNumber: 'ABC-001',
        fallbackPath: '/desktop/library/movies',
      ).push(actionContext),
    );
    expect(routeExtra, isA<AppRouteExtra>());
    expect(
      (routeExtra! as AppRouteExtra).fallbackPath,
      '/desktop/library/movies',
    );

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => DesktopRoutes.movieSeries(
        seriesId: 7,
        fallbackPath: '/desktop/library/movies/ABC-001',
      ).push(actionContext),
    );
    expect(
      (routeExtra! as AppRouteExtra).fallbackPath,
      '/desktop/library/movies/ABC-001',
    );

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => DesktopRoutes.actorDetail(
        actorId: 1,
        fallbackPath: '/desktop/search/舞雪',
      ).push(actionContext),
    );
    expect((routeExtra! as AppRouteExtra).fallbackPath, '/desktop/search/舞雪');

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => DesktopRoutes.playlistDetail(
        playlistId: 8,
        fallbackPath: '/desktop/library/movies/ABC-001',
      ).push(actionContext),
    );
    expect(
      (routeExtra! as AppRouteExtra).fallbackPath,
      '/desktop/library/movies/ABC-001',
    );

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => DesktopRoutes.moviePlayer(
        movieNumber: 'ABC-001',
        fallbackPath: '/desktop/library/movies/ABC-001',
        mediaId: 100,
      ).push(actionContext),
    );
    expect(
      (routeExtra! as AppRouteExtra).fallbackPath,
      '/desktop/library/movies/ABC-001',
    );
  });

  testWidgets(
    'desktop search target keeps fallback for empty and query routes',
    (tester) async {
      Object? routeExtra;
      late BuildContext actionContext;
      final router = GoRouter(
        initialLocation: '/home',
        routes: <RouteBase>[
          GoRoute(
            path: '/home',
            builder: (context, state) => Builder(
              builder: (context) {
                actionContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
          GoRoute(
            path: '/desktop/search',
            builder: (context, state) {
              routeExtra = state.extra;
              return const SizedBox.shrink();
            },
          ),
          GoRoute(
            path: '/desktop/search/:query',
            builder: (context, state) {
              routeExtra = state.extra;
              return const SizedBox.shrink();
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      DesktopRoutes.search(
        query: '',
        fallbackPath: '/desktop/library/movies',
        useOnlineSearch: true,
      ).push(actionContext);
      await tester.pumpAndSettle();
      expect(
        (routeExtra! as AppRouteExtra).fallbackPath,
        '/desktop/library/movies',
      );
      expect(
        Uri.parse(
          router.routeInformationProvider.value.uri.toString(),
        ).queryParameters['useOnlineSearch'],
        'true',
      );

      router.go('/home');
      await tester.pumpAndSettle();
      DesktopRoutes.search(
        query: 'ssni888',
        fallbackPath: '/desktop/library/actors',
      ).push(actionContext);
      await tester.pumpAndSettle();
      expect(
        (routeExtra! as AppRouteExtra).fallbackPath,
        '/desktop/library/actors',
      );
    },
  );

  testWidgets('mobile download tasks uses camelCase and accepts legacy alias', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final session = SessionStore.inMemory();
    await session.saveBaseUrl('https://api.example.com');
    await session.saveTokens(
      accessToken: 'test',
      refreshToken: 'test',
      expiresAt: DateTime(2099),
    );
    addTearDown(session.dispose);
    final bundle = await createTestApiBundle(session);
    addTearDown(bundle.dispose);

    const downloadsPath = '/mobile/system/download-tasks';
    final router = buildMobileRouter(sessionStore: session);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: MaterialApp.router(
          theme: sakuraMobileThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          builder: (context, child) =>
              OKToast(child: child ?? const SizedBox.shrink()),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final target = MobileRoutes.downloadTasks(movieNumber: 'SSIS-801');
    final targetUri = Uri.parse(target.location);
    expect(targetUri.queryParameters['downloadMovieNumber'], 'SSIS-801');
    expect(
      targetUri.queryParameters.containsKey('download-movie-number'),
      isFalse,
    );

    router.go('$downloadsPath?download-movie-number=SSIS-801');
    await tester.pumpAndSettle();
    final page = tester.widget<DesktopDownloadTasksPage>(
      find.byType(DesktopDownloadTasksPage),
    );
    expect(page.initialDownloadMovieNumber, 'SSIS-801');
  });

  testWidgets('query helpers prefer canonical camelCase and fall back to alias', (
    tester,
  ) async {
    late GoRouterState captured;
    final router = GoRouter(
      initialLocation: '/probe?media-id=9&start-index=3&use-online-search=true',
      routes: <RouteBase>[
        GoRoute(
          path: '/probe',
          builder: (_, state) {
            captured = state;
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(routeQueryInt(captured, 'mediaId', alias: 'media-id'), 9);
    expect(
      routeQueryInt(
        captured,
        'startIndex',
        alias: 'start-index',
        defaultValue: 0,
      ),
      3,
    );
    expect(
      routeQueryBool(captured, 'useOnlineSearch', alias: 'use-online-search'),
      isTrue,
    );

    router.go(
      '/probe?mediaId=42&media-id=9&useOnlineSearch=false&use-online-search=true',
    );
    await tester.pumpAndSettle();

    expect(routeQueryInt(captured, 'mediaId', alias: 'media-id'), 42);
    expect(
      routeQueryInt(
        captured,
        'startIndex',
        alias: 'start-index',
        defaultValue: 0,
      ),
      0,
    );
    expect(
      routeQueryBool(captured, 'useOnlineSearch', alias: 'use-online-search'),
      isFalse,
    );
  });

  testWidgets('mobile series target carries fallback metadata', (tester) async {
    Object? routeExtra;
    late BuildContext actionContext;
    final router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (context, state) => Builder(
            builder: (context) {
              actionContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
        GoRoute(
          path: '/mobile/library/movies/series/:seriesId',
          builder: (context, state) {
            routeExtra = state.extra;
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _pushAndSettle(
      tester,
      router,
      () => MobileRoutes.movieSeries(
        seriesId: 7,
        fallbackPath: '/mobile/library/movies/ABC-001',
      ).push(actionContext),
    );
    expect(
      (routeExtra! as AppRouteExtra).fallbackPath,
      '/mobile/library/movies/ABC-001',
    );
  });
}

Future<void> _pushAndSettle(
  WidgetTester tester,
  GoRouter router,
  VoidCallback action,
) async {
  action();
  await tester.pumpAndSettle();
  expect(router.routeInformationProvider.value.uri.path, isNotEmpty);
}
