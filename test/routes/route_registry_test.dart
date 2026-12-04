import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_router.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/routes/routes_desktop.dart';
import 'package:sakuramedia/routes/routes_mobile.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_desktop_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('zh'));
  });

  test('desktop and mobile route names are unique', () {
    for (final routes in <List<GoRoute>>[
      _collectGoRoutes(buildDesktopRouteTree()),
      _collectGoRoutes(buildMobileRouteTree()),
    ]) {
      expect(routes.map((route) => route.name).toSet().length, routes.length);
    }
  });

  test('mobile drawer entries map to valid mobile routes and actions', () {
    var clientProxyTaps = 0;
    final drawerEntries = mobileDrawerSections(
      l10n,
      onClientProxyTap: () => clientProxyTaps++,
    ).expand((section) => section.entries).toList(growable: false);

    expect(
      drawerEntries.map((entry) => entry.key).toSet().length,
      drawerEntries.length,
    );

    final mobileRoutePaths = _collectGoRoutes(
      buildMobileRouteTree(),
    ).map((route) => route.path).toSet();
    for (final entry in drawerEntries) {
      if (entry.path case final path?) {
        expect(mobileRoutePaths.contains(path), isTrue, reason: path);
      }
    }

    drawerEntries.singleWhere((entry) => entry.key == 'client-proxy').onTap!();
    expect(clientProxyTaps, 1);

    final drawerKeys = drawerEntries.map((entry) => entry.key).toSet();
    expect(
      drawerKeys,
      containsAll(<String>['overview', 'notifications', 'ratings', 'tags']),
    );
    expect(drawerKeys, isNot(contains('favorites')));
    expect(drawerKeys, isNot(contains('recently-played')));
    expect(drawerKeys, isNot(contains('recent-views')));

    final strmExportEntry = drawerEntries.singleWhere(
      (entry) => entry.key == 'strm-export',
    );
    expect(strmExportEntry.path, mobileSettingsStrmExportPath);
  });

  test('desktop sidebar converges into mine, browse, and manage sections', () {
    final items = desktopNavItems(l10n);
    final names = items.map((item) => item.name).toList();
    expect(names, <String>[
      'overview',
      'playlists',
      'moments',
      'clips',
      'discover',
      'movies',
      'actors',
      'tags',
      'videos',
      'system-overview',
      'media',
      'media-import',
      'download-tasks',
      'activity',
      'movie-subscriptions',
      'notifications',
      'agent-connect',
      'configuration',
    ]);

    expect(
      items
          .where((item) => item.sectionLabel == l10n.routeNavMineSectionLabel)
          .map((item) => item.name),
      <String>['overview', 'playlists', 'moments', 'clips'],
    );
    expect(
      items
          .where((item) => item.sectionLabel == l10n.routeNavBrowseSectionLabel)
          .map((item) => item.name),
      <String>['discover', 'movies', 'actors', 'tags', 'videos'],
    );
    expect(
      items
          .where((item) => item.sectionLabel == l10n.routeNavManageSectionLabel)
          .first
          .name,
      'system-overview',
    );

    final desktopPaths = _collectGoRoutes(
      buildDesktopRouteTree(),
    ).map((route) => route.path).toSet();
    expect(
      desktopPaths,
      containsAll(<String>[
        desktopOverviewPath,
        desktopSystemOverviewPath,
        desktopFavoritesPath,
        desktopRecentlyPlayedPath,
        desktopRecentViewsPath,
        desktopRatingsPath,
        desktopRankingsPath,
      ]),
    );
  });

  test('mobile bottom nav promotes discover and keeps rankings route', () {
    final items = mobileNavItems(l10n);
    expect(items.map((item) => item.name), <String>[
      'overview',
      'discover',
      'movies',
      'actors',
      'pornbox',
    ]);
    expect(items.map((item) => item.path), <String>[
      mobileOverviewPath,
      mobileDiscoverPath,
      mobileMoviesPath,
      mobileActorsPath,
      mobilePornboxPath,
    ]);
    expect(items.first.label, l10n.overviewTabMine);

    final mobilePaths = _collectGoRoutes(
      buildMobileRouteTree(),
    ).map((route) => route.path).toSet();
    expect(
      mobilePaths,
      containsAll(<String>[
        mobileOverviewPath,
        mobileDiscoverPath,
        mobileRankingsPath,
        mobileFavoritesPath,
        mobileRecentlyPlayedPath,
        mobileRecentViewsPath,
      ]),
    );
  });

  testWidgets('desktop shell resolves top bar title, back target, and layout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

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

    final router = buildDesktopRouter(sessionStore: session)
      ..go(desktopTagsPath);
    addTearDown(router.dispose);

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
          builder: (context, child) =>
              OKToast(child: child ?? const SizedBox.shrink()),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 标签页隐藏顶栏
    expect(find.byKey(const Key('desktop-shell-topbar')), findsNothing);

    // 搜索关键词页动态解码标题并启用返回按钮，且隐藏顶栏重复搜索框
    router.go(AppPaths.search(query: '舞雪'), extra: desktopMoviesPath);
    await tester.pumpAndSettle();
    final searchShell = tester.widget<AppDesktopShell>(
      find.byType(AppDesktopShell),
    );
    expect(searchShell.showTopBar, isTrue);
    expect(searchShell.topBarActions, isNull);
    expect(searchShell.layout, AppShellLayout.standard);
    expect(searchShell.topBarConfig.title, '舞雪');
    expect(searchShell.topBarConfig.isBackEnabled, isTrue);
    expect(searchShell.topBarConfig.fallbackPath, desktopMoviesPath);

    // 影片详情页使用沉浸布局并默认回退到影片库，恢复顶栏搜索入口
    router.go(AppPaths.movieDetail('ABC-001'));
    await tester.pumpAndSettle();
    final detailShell = tester.widget<AppDesktopShell>(
      find.byType(AppDesktopShell),
    );
    expect(detailShell.layout, AppShellLayout.immersive);
    expect(detailShell.topBarActions, isNotNull);
    expect(detailShell.topBarConfig.title, l10n.routeMovieDetailsTitle);
    expect(detailShell.topBarConfig.isBackEnabled, isTrue);
    expect(detailShell.topBarConfig.fallbackPath, desktopMoviesPath);
  });
}

List<GoRoute> _collectGoRoutes(List<RouteBase> routes) {
  final result = <GoRoute>[];
  for (final route in routes) {
    if (route is GoRoute) {
      result.add(route);
      result.addAll(_collectGoRoutes(route.routes));
    } else if (route is ShellRoute) {
      result.addAll(_collectGoRoutes(route.routes));
    } else if (route is StatefulShellRoute) {
      for (final branch in route.branches) {
        result.addAll(_collectGoRoutes(branch.routes));
      }
    }
  }
  return result;
}
