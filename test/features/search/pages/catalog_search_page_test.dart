import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/desktop_movie_filter_bar.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/features/search/pages/catalog_search_page.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

import '../../../support/test_api_bundle.dart';

const _movieNumber = 'ABP-123';

Map<String, dynamic> _moviePage() => <String, dynamic>{
  'items': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 11,
      'movie_number': _movieNumber,
      'title': 'Movie 1',
      'cover_image': null,
      'release_date': null,
      'duration_minutes': 120,
      'is_subscribed': false,
      'can_play': true,
    },
  ],
  'page': 1,
  'page_size': 50,
  'total': 1,
};

Map<String, dynamic> _emptyPage() => <String, dynamic>{
  'items': <dynamic>[],
  'page': 1,
  'page_size': 50,
  'total': 0,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mobile in <bool>[false, true]) {
    testWidgets(
      '${mobile ? 'mobile' : 'desktop'} search keeps its entry behavior',
      (tester) async {
        final session = SessionStore.inMemory();
        await session.saveBaseUrl('https://api.example.com');
        await session.saveTokens(
          accessToken: 'test',
          refreshToken: 'test',
          expiresAt: DateTime(2099),
        );
        final bundle = await createTestApiBundle(session);
        addTearDown(bundle.dispose);
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/movies',
          body: _moviePage(),
        );
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/actors',
          body: _emptyPage(),
        );

        final router = _buildSearchRouter(mobile: mobile);
        addTearDown(router.dispose);
        await _pumpSearchApp(
          tester,
          router: router,
          bundle: bundle,
          mobile: mobile,
        );

        final searchField = find.byType(CatalogSearchField);
        final searchInput = find.descendant(
          of: searchField,
          matching: find.byType(AppTextField),
        );
        final searchSubmit = find.descendant(
          of: searchField,
          matching: find.byIcon(Icons.search_rounded),
        );
        expect(searchField, findsOneWidget);
        expect(searchInput, findsOneWidget);
        expect(searchSubmit, findsOneWidget);

        expect(router.canPop(), isFalse);
        await tester.tap(searchSubmit);
        await tester.pumpAndSettle();
        expect(router.canPop(), mobile ? isFalse : isTrue);
        if (!mobile) {
          router.pop();
          await tester.pumpAndSettle();
        }

        await tester.enterText(searchInput, _movieNumber);
        await tester.tap(searchSubmit);
        await tester.pumpAndSettle();

        final queryLocation = AppPaths.search(
          query: _movieNumber,
          mobile: mobile,
        );
        expect(
          router.routeInformationProvider.value.uri.toString(),
          queryLocation,
        );
        expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
        expect(find.byIcon(Icons.swap_vert_rounded), findsOneWidget);

        await tester.tap(find.widgetWithText(MovieSummaryCard, _movieNumber));
        await tester.pumpAndSettle();
        final detailLocation = AppPaths.movieDetail(
          _movieNumber,
          mobile: mobile,
        );
        expect(router.routeInformationProvider.value.uri.path, detailLocation);

        router.pop();
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.toString(),
          queryLocation,
        );
      },
    );
  }

  testWidgets('local search renders tab hit counts and image search buttons', (
    tester,
  ) async {
    final session = SessionStore.inMemory();
    await session.saveBaseUrl('https://api.example.com');
    await session.saveTokens(
      accessToken: 'test',
      refreshToken: 'test',
      expiresAt: DateTime(2099),
    );
    final bundle = await createTestApiBundle(session);
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: <String, dynamic>{
        'items': _moviePage()['items'],
        'page': 1,
        'page_size': 24,
        'total': 7,
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: <String, dynamic>{
        'items': const <dynamic>[],
        'page': 1,
        'page_size': 24,
        'total': 3,
      },
    );

    final router = GoRouter(
      initialLocation: AppPaths.search(query: _movieNumber),
      routes: <RouteBase>[
        GoRoute(
          path: desktopImageSearchPath,
          builder: (_, state) =>
              Text('image-search:${state.uri.queryParameters['mode'] ?? ''}'),
        ),
        GoRoute(
          path: '$desktopSearchPath/:query',
          builder: (context, state) => _searchPage(
            mobile: false,
            initialQuery: state.pathParameters['query']!,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...bundle.riverpodOverrides(),
          imageSearchEnabledProvider.overrideWithValue(true),
        ],
        child: MaterialApp.router(
          theme: sakuraThemeData,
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

    expect(find.widgetWithText(Tab, '影片 (7)'), findsOneWidget);
    expect(find.widgetWithText(Tab, '女优 (3)'), findsOneWidget);
    expect(
      find.byKey(const Key('catalog-search-text-image-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('catalog-search-image-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('catalog-search-text-image-button')));
    await tester.pumpAndSettle();
    expect(find.text('image-search:text'), findsOneWidget);
  });

  testWidgets('desktop movie filter and sort toolbar aligns to trailing edge', (
    tester,
  ) async {
    final session = SessionStore.inMemory();
    await session.saveBaseUrl('https://api.example.com');
    await session.saveTokens(
      accessToken: 'test',
      refreshToken: 'test',
      expiresAt: DateTime(2099),
    );
    final bundle = await createTestApiBundle(session);
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _moviePage(),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _emptyPage(),
    );

    final router = GoRouter(
      initialLocation: AppPaths.search(query: _movieNumber),
      routes: <RouteBase>[
        GoRoute(
          path: '$desktopSearchPath/:query',
          builder: (context, state) => _searchPage(
            mobile: false,
            initialQuery: state.pathParameters['query']!,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    tester.view.physicalSize = const Size(1280, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: MaterialApp.router(
          theme: sakuraThemeData,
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

    final searchFieldRect = tester.getRect(find.byType(CatalogSearchField));
    final tabBarRect = tester.getRect(find.byType(AppTabBar));
    final filterBarRect = tester.getRect(find.byType(DesktopMovieFilterBar));
    final sortButtonRect = tester.getRect(
      find.byType(AppSortMenuButton<MovieSortField>),
    );

    expect(tabBarRect.left, moreOrLessEquals(searchFieldRect.left, epsilon: 1));
    expect(filterBarRect.left, greaterThan(tabBarRect.left));
    expect(
      sortButtonRect.right,
      moreOrLessEquals(searchFieldRect.right, epsilon: 2),
    );
    expect(tabBarRect.right, lessThan(filterBarRect.left));

    // 窄桌面宽度边界（680 与 < 680）切换时不溢出。
    tester.view.physicalSize = const Size(680, 760);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(600, 760);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

GoRouter _buildSearchRouter({required bool mobile}) {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final searchPath = mobile ? mobileSearchPath : desktopSearchPath;
  final detailPrefix = mobile
      ? '/mobile/library/movies'
      : '/desktop/library/movies';
  return GoRouter(
    initialLocation: searchPath,
    routes: <RouteBase>[
      GoRoute(
        path: searchPath,
        builder: (context, state) =>
            _searchPage(mobile: mobile, initialQuery: ''),
      ),
      GoRoute(
        path: '$searchPath/:query',
        builder: (context, state) => _searchPage(
          mobile: mobile,
          initialQuery: state.pathParameters['query']!,
        ),
      ),
      GoRoute(
        path: '$detailPrefix/:movieNumber',
        builder: (context, state) => Text(state.pathParameters['movieNumber']!),
      ),
    ],
  );
}

Widget _searchPage({required bool mobile, required String initialQuery}) {
  return CatalogSearchPage(initialQuery: initialQuery, mobile: mobile);
}

Future<void> _pumpSearchApp(
  WidgetTester tester, {
  required GoRouter router,
  required TestApiBundle bundle,
  required bool mobile,
}) async {
  tester.view.physicalSize = mobile
      ? const Size(390, 844)
      : const Size(1100, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: bundle.riverpodOverrides(),
      child: MaterialApp.router(
        theme: sakuraThemeData,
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
}
