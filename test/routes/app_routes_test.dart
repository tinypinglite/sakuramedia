import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/downloads/pages/download_tasks_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_router.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/routes/route_builders.dart';
import 'package:sakuramedia/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_api_bundle.dart';

void main() {
  test('desktop fallback metadata only accepts desktop paths', () {
    expect(
      routeFallbackPath(
        '/desktop/library/movies',
        platform: AppPlatform.desktop,
      ),
      '/desktop/library/movies',
    );
    expect(
      routeFallbackPath('/mobile/overview', platform: AppPlatform.desktop),
      isNull,
    );
    expect(
      routeFallbackPath(
        '/desktop/library/actors',
        platform: AppPlatform.desktop,
      ),
      '/desktop/library/actors',
    );
    expect(
      routeFallbackPath('/mobile/library/actors', platform: AppPlatform.mobile),
      '/mobile/library/actors',
    );
  });

  test('path parameters are URI encoded', () {
    expect(
      AppPaths.movieDetail('ABC 001'),
      '/desktop/library/movies/ABC%20001',
    );
    expect(
      AppPaths.movieDetail('ABC 001', mobile: true),
      '/mobile/library/movies/ABC%20001',
    );
    expect(
      AppPaths.search(query: 'hello world'),
      '/desktop/search/hello%20world',
    );
  });

  test('merged playback media ids keep click order in route query', () {
    final location = AppPaths.moviePlayer(
      movieNumber: 'ABC-001',
      mergedLibraryId: 3,
      mergedMediaIds: const <int>[12, 10],
    );

    expect(Uri.parse(location).queryParameters['mergedMediaIds'], '12,10');
    expect(parseMergedMediaIds('12,10'), <int>[12, 10]);
    expect(parseMergedMediaIds('12,12'), isEmpty);
    expect(parseMergedMediaIds('12'), isEmpty);
    expect(parseMergedMediaIds('12,0'), isEmpty);
    expect(parseMergedMediaIds('12,x'), isEmpty);
    expect(parseMergedMediaIds(null), isNull);
  });

  test('default query values are omitted from outbound URLs', () {
    expect(AppPaths.search(query: 'abc'), '/desktop/search/abc');
    expect(AppPaths.imageSearch(), '/desktop/search/image');
    expect(
      AppPaths.clipCollectionPlay(collectionId: 5),
      '/desktop/library/clip-collections/5/play',
    );
    expect(
      AppPaths.videoCollectionPlay(collectionId: 5),
      '/desktop/library/video-collections/5/play',
    );
    expect(
      AppPaths.movieSeries(seriesId: 7, seriesName: '   '),
      '/desktop/library/movies/series/7',
    );
  });

  testWidgets('desktop detail targets keep fallback metadata in route extra', (
    tester,
  ) async {
    Object? routeExtra;
    late BuildContext actionContext;
    GoRouter.optionURLReflectsImperativeAPIs = true;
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
      () => actionContext.push(
        AppPaths.movieDetail('ABC-001'),
        extra: '/desktop/library/movies',
      ),
    );
    expect(routeExtra, '/desktop/library/movies');

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => actionContext.push(
        AppPaths.movieSeries(seriesId: 7),
        extra: '/desktop/library/movies/ABC-001',
      ),
    );
    expect(routeExtra, '/desktop/library/movies/ABC-001');

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => actionContext.push(
        AppPaths.actorDetail(1),
        extra: '/desktop/search/舞雪',
      ),
    );
    expect(routeExtra, '/desktop/search/舞雪');

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => actionContext.push(
        AppPaths.playlistDetail(8),
        extra: '/desktop/library/movies/ABC-001',
      ),
    );
    expect(routeExtra, '/desktop/library/movies/ABC-001');

    await reset();
    await _pushAndSettle(
      tester,
      router,
      () => actionContext.push(
        AppPaths.moviePlayer(movieNumber: 'ABC-001', mediaId: 100),
        extra: '/desktop/library/movies/ABC-001',
      ),
    );
    expect(routeExtra, '/desktop/library/movies/ABC-001');
  });

  testWidgets(
    'desktop search target keeps fallback for empty and query routes',
    (tester) async {
      Object? routeExtra;
      late BuildContext actionContext;
      GoRouter.optionURLReflectsImperativeAPIs = true;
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

      actionContext.push(
        AppPaths.search(query: '', useOnlineSearch: true),
        extra: '/desktop/library/movies',
      );
      await tester.pumpAndSettle();
      expect(routeExtra, '/desktop/library/movies');
      expect(
        Uri.parse(
          router.routeInformationProvider.value.uri.toString(),
        ).queryParameters['useOnlineSearch'],
        'true',
      );

      router.go('/home');
      await tester.pumpAndSettle();
      actionContext.push(
        AppPaths.search(query: 'ssni888'),
        extra: '/desktop/library/actors',
      );
      await tester.pumpAndSettle();
      expect(routeExtra, '/desktop/library/actors');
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

    final location = AppPaths.downloadTasks(
      movieNumber: 'SSIS-801',
      mobile: true,
    );
    final targetUri = Uri.parse(location);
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
    GoRouter.optionURLReflectsImperativeAPIs = true;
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
      () => actionContext.push(
        AppPaths.movieSeries(seriesId: 7, mobile: true),
        extra: '/mobile/library/movies/ABC-001',
      ),
    );
    expect(routeExtra, '/mobile/library/movies/ABC-001');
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
