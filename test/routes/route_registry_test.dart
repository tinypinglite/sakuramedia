import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_route_target.dart';
import 'package:sakuramedia/routes/app_router.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/routes/routes_desktop.dart';
import 'package:sakuramedia/routes/routes_mobile.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_desktop_shell.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('zh'));
  });

  test('desktop and mobile route trees expose the complete route surface', () {
    final desktopTree = buildDesktopRouteTree();
    final desktopOutside = desktopTree.whereType<GoRoute>().toList();
    final desktopShell = desktopTree.whereType<ShellRoute>().single;
    final desktopStateful = desktopShell.routes
        .whereType<StatefulShellRoute>()
        .single;
    final desktopShellLevel = desktopShell.routes.whereType<GoRoute>().toList();

    expect(desktopOutside.length, 6);
    expect(desktopStateful.branches.length, 19);
    expect(desktopShellLevel.length, 25);

    final allDesktopRoutes = _collectGoRoutes(desktopTree);
    expect(allDesktopRoutes.length, 50);
    expect(
      allDesktopRoutes.map((route) => route.name).toSet().length,
      allDesktopRoutes.length,
    );

    final mobileTree = buildMobileRouteTree();
    final mobileOutside = mobileTree.whereType<GoRoute>().toList();
    final mobileStateful = mobileTree.whereType<StatefulShellRoute>().single;
    final mobileBranchRoots = mobileStateful.branches
        .expand((branch) => branch.routes.whereType<GoRoute>())
        .toList();
    final mobileBranchChildren = mobileBranchRoots
        .expand((root) => root.routes.whereType<GoRoute>())
        .toList();

    expect(mobileOutside.length, 44);
    expect(mobileStateful.branches.length, 5);
    expect(mobileBranchRoots.length, 5);
    expect(mobileBranchChildren.length, 8);
    expect(mobileOverviewBranchIndex, 0);

    final allMobileRoutes = _collectGoRoutes(mobileTree);
    expect(allMobileRoutes.length, 57);
    expect(
      allMobileRoutes.map((route) => route.name).toSet().length,
      allMobileRoutes.length,
    );
  });

  test('navigation metadata matches expected order, sections, and actions', () {
    final desktopItems = desktopNavItems(l10n);
    expect(desktopItems.length, 22);
    expect(
      desktopItems.map((item) => item.name).toSet().length,
      desktopItems.length,
    );
    expect(desktopItems.first.sectionLabel, isNull);
    expect(
      desktopItems.skip(1).every((item) => item.sectionLabel != null),
      isTrue,
    );
    expect(desktopItems.map((item) => item.path).toList(), <String>[
      desktopOverviewPath,
      desktopDiscoverPath,
      desktopMoviesPath,
      desktopActorsPath,
      desktopTagsPath,
      desktopMomentsPath,
      desktopClipsPath,
      desktopPlaylistsPath,
      desktopFavoritesPath,
      desktopRecentlyPlayedPath,
      desktopRecentViewsPath,
      desktopRatingsPath,
      desktopVideosPath,
      desktopRankingsPath,
      desktopMediaPath,
      desktopMediaImportPath,
      desktopDownloadTasksPath,
      desktopActivityPath,
      desktopMovieSubscriptionsPath,
      desktopNotificationsPath,
      desktopAgentConnectPath,
      desktopConfigurationPath,
    ]);
    expect(
      desktopItems
          .where((item) => item.pushMode)
          .map((item) => item.name)
          .toList(),
      <String>['favorites', 'recently-played', 'recent-views'],
    );
    expect(
      desktopItems
          .where((item) => item.badge == AppDrawerBadge.notifications)
          .map((item) => item.name)
          .toList(),
      <String>['notifications'],
    );

    final mobileItems = mobileNavItems(l10n);
    expect(mobileItems.length, 5);
    expect(mobileItems.map((item) => item.path).toList(), <String>[
      mobileOverviewPath,
      mobileMoviesPath,
      mobileActorsPath,
      mobileRankingsPath,
      mobilePornboxPath,
    ]);

    var clientProxyTaps = 0;
    final drawerSections = mobileDrawerSections(
      l10n,
      onClientProxyTap: () => clientProxyTaps++,
    );
    expect(drawerSections.length, 5);
    final drawerEntries = drawerSections
        .expand((section) => section.entries)
        .toList(growable: false);
    expect(drawerEntries.length, 25);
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

    final clientProxyEntry = drawerEntries.singleWhere(
      (entry) => entry.key == 'client-proxy',
    );
    clientProxyEntry.onTap!();
    expect(clientProxyTaps, 1);
  });

  test('canonical query values are used by public route factories', () {
    expect(
      DesktopRoutes.downloadTasks(movieNumber: 'ABC-1').location,
      contains('downloadMovieNumber=ABC-1'),
    );
    expect(
      MobileRoutes.downloadTasks(movieNumber: 'ABC-1').location,
      contains('downloadMovieNumber=ABC-1'),
    );
    expect(
      DesktopRoutes.moviePlayer(
        movieNumber: 'ABC-1',
        mediaId: 9,
        positionSeconds: 12,
      ).location,
      allOf(contains('mediaId=9'), contains('positionSeconds=12')),
    );
    expect(
      DesktopRoutes.search(query: 'hello', useOnlineSearch: true).location,
      contains('useOnlineSearch=true'),
    );
    expect(
      DesktopRoutes.imageSearch(
        draftId: 'd1',
        currentMovieNumber: 'ABC-1',
        currentMovieScope: 'current',
        mode: 'video',
      ).location,
      allOf(
        contains('draftId=d1'),
        contains('currentMovieNumber=ABC-1'),
        contains('currentMovieScope=current'),
        contains('mode=video'),
      ),
    );
    expect(
      DesktopRoutes.videoCollectionPlay(
        collectionId: 2,
        startIndex: 3,
        sort: 'recent',
      ).location,
      allOf(contains('startIndex=3'), contains('sort=recent')),
    );
    expect(
      DesktopRoutes.movieSeries(seriesId: 4, seriesName: 'Series A').location,
      contains('seriesName=Series+A'),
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

    // 搜索关键词页动态解码标题并启用返回按钮
    router.go(
      DesktopRoutes.search(
        query: '舞雪',
        fallbackPath: desktopMoviesPath,
      ).location,
      extra: const AppRouteExtra(fallbackPath: desktopMoviesPath),
    );
    await tester.pumpAndSettle();
    final searchShell = tester.widget<AppDesktopShell>(
      find.byType(AppDesktopShell),
    );
    expect(searchShell.showTopBar, isTrue);
    expect(searchShell.layout, AppShellLayout.standard);
    expect(searchShell.topBarConfig.title, '舞雪');
    expect(searchShell.topBarConfig.isBackEnabled, isTrue);
    expect(searchShell.topBarConfig.fallbackPath, desktopMoviesPath);

    // 影片详情页使用沉浸布局并默认回退到影片库
    router.go(DesktopRoutes.movieDetail(movieNumber: 'ABC-001').location);
    await tester.pumpAndSettle();
    final detailShell = tester.widget<AppDesktopShell>(
      find.byType(AppDesktopShell),
    );
    expect(detailShell.layout, AppShellLayout.immersive);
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
