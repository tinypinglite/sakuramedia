import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/pages/activity_page.dart';
import 'package:sakuramedia/features/activity/pages/notifications_page.dart';
import 'package:sakuramedia/features/activity/providers/notification_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/sidebar_version_info.dart';
import 'package:sakuramedia/features/actors/pages/actor_detail_page.dart';
import 'package:sakuramedia/features/actors/pages/actors_page.dart';
import 'package:sakuramedia/features/auth/pages/login_page.dart';
import 'package:sakuramedia/features/auth/providers/account_profile_provider.dart';
import 'package:sakuramedia/features/clips/pages/clips_overview_page.dart';
import 'package:sakuramedia/features/downloads/pages/movie_subscriptions_page.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/home/pages/overview_page.dart';
import 'package:sakuramedia/features/home/pages/system_overview_page.dart';
import 'package:sakuramedia/features/home/widgets/feature_guide_dialog.dart';
import 'package:sakuramedia/features/media/pages/media_library_browse_page.dart';
import 'package:sakuramedia/features/media/pages/media_library_detail_page.dart';
import 'package:sakuramedia/features/media/pages/media_management_page.dart';
import 'package:sakuramedia/features/moments/pages/moments_page.dart';
import 'package:sakuramedia/features/movies/pages/creator_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/pages/movies_page.dart';
import 'package:sakuramedia/features/movies/pages/rankings_page.dart';
import 'package:sakuramedia/features/movies/pages/rated_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/tags_page.dart';
import 'package:sakuramedia/features/playlists/pages/playlist_detail_page.dart';
import 'package:sakuramedia/features/playlists/pages/playlists_page.dart';
import 'package:sakuramedia/features/search/widgets/top_bar_search_actions.dart';
import 'package:sakuramedia/features/settings/pages/configuration_page.dart';
import 'package:sakuramedia/features/settings/pages/system_diagnostics_page.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/videos/pages/video_list_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/routes/desktop_branch_cache.dart';
import 'package:sakuramedia/routes/route_builders.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_desktop_shell.dart';
import 'package:sakuramedia/widgets/shell/desktop/desktop_chrome_policy.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';
import 'package:sakuramedia/widgets/shell/sidebar_appearance_menu.dart';

final GlobalKey<NavigatorState> desktopRootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'desktop-root-navigator');
final GlobalKey<NavigatorState> desktopShellNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'desktop-shell-navigator');

const String _desktopChromeKey = 'desktopChrome';

class _DesktopRouteChrome {
  const _DesktopRouteChrome({
    required this.title,
    this.backTarget,
    this.layout = AppShellLayout.standard,
    this.showTopBar = true,
  });

  final String Function(AppLocalizations l10n, GoRouterState state) title;
  final String? backTarget;
  final AppShellLayout layout;
  final bool showTopBar;
}

DesktopTopBarConfig resolveDesktopTopBarConfig({
  required GoRouterState state,
  required AppLocalizations l10n,
}) {
  final chrome =
      state.topRoute?.metadata?[_desktopChromeKey] as _DesktopRouteChrome?;
  final fallbackPath = routeFallbackPath(
    state.extra,
    platform: AppPlatform.desktop,
  );
  final backTarget = chrome?.backTarget;
  return DesktopTopBarConfig(
    title: chrome?.title(l10n, state) ?? state.uri.path,
    fallbackPath: fallbackPath ?? backTarget,
    isBackEnabled: fallbackPath != null || backTarget != null,
  );
}

List<AppNavItem> desktopNavItems(AppLocalizations l10n) {
  final mine = l10n.routeNavMineSectionLabel;
  final browse = l10n.routeNavBrowseSectionLabel;
  final manage = l10n.routeNavManageSectionLabel;
  return <AppNavItem>[
    AppNavItem(
      name: 'overview',
      label: l10n.routeMyHomeTitle,
      path: desktopOverviewPath,
      icon: Icons.home_outlined,
      sectionLabel: mine,
    ),
    AppNavItem(
      name: 'playlists',
      label: l10n.routePlaylistsTitle,
      path: desktopPlaylistsPath,
      icon: Icons.playlist_play_outlined,
      sectionLabel: mine,
    ),
    AppNavItem(
      name: 'moments',
      label: l10n.routeMomentsTitle,
      path: desktopMomentsPath,
      icon: Icons.auto_awesome_motion_outlined,
      sectionLabel: mine,
    ),
    AppNavItem(
      name: 'clips',
      label: l10n.routeClipsTitle,
      path: desktopClipsPath,
      icon: Icons.content_cut_outlined,
      sectionLabel: mine,
    ),
    AppNavItem(
      name: 'discover',
      label: l10n.routeDiscoverTitle,
      path: desktopDiscoverPath,
      icon: Icons.travel_explore_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'movies',
      label: l10n.routeMoviesTitle,
      path: desktopMoviesPath,
      icon: Icons.movie_creation_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'actors',
      label: l10n.routeActorsTitle,
      path: desktopActorsPath,
      icon: Icons.face_retouching_natural_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'tags',
      label: l10n.routeTagsTitle,
      path: desktopTagsPath,
      icon: Icons.sell_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'media-libraries',
      label: l10n.routeMediaLibrariesBrowseTitle,
      path: desktopMediaLibrariesBrowsePath,
      icon: Icons.perm_media_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'videos',
      label: l10n.routeVideosTitle,
      path: desktopVideosPath,
      icon: Icons.video_library_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'system-overview',
      label: l10n.routeSystemOverviewTitle,
      path: desktopSystemOverviewPath,
      icon: Icons.space_dashboard_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'media',
      label: l10n.routeMediaManagementTitle,
      path: desktopMediaPath,
      icon: Icons.video_settings_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'download-tasks',
      label: l10n.routeDownloadTasksTitle,
      path: desktopDownloadTasksPath,
      icon: Icons.download_for_offline_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'movie-subscriptions',
      label: l10n.routeSubscriptionManagementTitle,
      path: desktopMovieSubscriptionsPath,
      icon: Icons.bookmark_added_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'activity',
      label: l10n.routeTaskCenterTitle,
      path: desktopActivityPath,
      icon: Icons.bolt_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'configuration',
      label: l10n.routeConfigurationTitle,
      path: desktopConfigurationPath,
      icon: Icons.settings_suggest_outlined,
      sectionLabel: manage,
    ),
  ];
}

List<RouteBase> buildDesktopRouteTree() {
  return <RouteBase>[
    // 壳外全屏路由
    _desktopRoute(
      path: loginPath,
      name: 'login',
      builder: (_, _) => const LoginPage(platform: AppPlatform.desktop),
    ),
    GoRoute(
      path: desktopMediaImportPath,
      name: 'desktop-media-import-redirect',
      redirect: (_, _) => AppPaths.mediaImport(),
    ),
    GoRoute(
      path: desktopAgentConnectPath,
      name: 'desktop-agent-connect-redirect',
      redirect: (_, _) => AppPaths.desktopConfiguration(tab: 'agent-connect'),
    ),
    ...buildFullscreenPlayerRoutes(mobile: false, buildRoute: _desktopRoute),

    // 桌面主壳：15 个常驻保活分支 + 壳内详情/子页
    ShellRoute(
      navigatorKey: desktopShellNavigatorKey,
      pageBuilder: (context, state, navigator) => NoTransitionPage<void>(
        key: state.pageKey,
        name: state.name ?? state.path,
        child: _DesktopShellScope(state: state, child: navigator),
      ),
      routes: <RouteBase>[
        StatefulShellRoute(
          branches: <StatefulShellBranch>[
            _desktopBranch(
              path: desktopOverviewPath,
              name: 'desktop-overview',
              title: (l10n) => l10n.routeMyHomeTitle,
              builder: (_, _) => const DesktopOverviewPage(),
            ),
            _desktopBranch(
              path: desktopPlaylistsPath,
              name: 'desktop-playlists',
              title: (l10n) => l10n.routePlaylistsTitle,
              builder: (_, _) => const DesktopPlaylistsPage(),
            ),
            _desktopBranch(
              path: desktopMomentsPath,
              name: 'desktop-moments',
              title: (l10n) => l10n.routeMomentsTitle,
              builder: (_, _) => const MomentsContent(mobile: false),
            ),
            _desktopBranch(
              path: desktopClipsPath,
              name: 'desktop-clips',
              title: (l10n) => l10n.routeClipsTitle,
              builder: (_, _) => const ClipsOverviewContent(mobile: false),
            ),
            _desktopBranch(
              path: desktopDiscoverPath,
              name: 'desktop-discover',
              title: (l10n) => l10n.routeDiscoverTitle,
              builder: (_, _) => const DiscoveryHubPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopMoviesPath,
              name: 'desktop-movies',
              title: (l10n) => l10n.routeMoviesTitle,
              builder: (_, _) => const MoviesPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopActorsPath,
              name: 'desktop-actors',
              title: (l10n) => l10n.routeActorsTitle,
              builder: (_, _) => const ActorsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopTagsPath,
              name: 'desktop-tags',
              title: (l10n) => l10n.routeTagsTitle,
              showTopBar: false,
              builder: (_, _) => const TagsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopMediaLibrariesBrowsePath,
              name: 'desktop-media-libraries',
              title: (l10n) => l10n.routeMediaLibrariesBrowseTitle,
              builder: (_, _) => const MediaLibraryBrowsePage(mobile: false),
            ),
            _desktopBranch(
              path: desktopVideosPath,
              name: 'desktop-videos',
              title: (l10n) => l10n.routeVideosTitle,
              builder: (_, _) => const VideoListPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopSystemOverviewPath,
              name: 'desktop-system-overview',
              title: (l10n) => l10n.routeSystemOverviewTitle,
              builder: (_, _) => const SystemOverviewPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopMediaPath,
              name: 'desktop-media',
              title: (l10n) => l10n.routeMediaManagementTitle,
              builder: (_, state) => MediaManagementContent(
                mobile: false,
                initialTab: routeQueryString(state, 'tab'),
              ),
            ),
            _desktopBranch(
              path: desktopDownloadTasksPath,
              name: 'desktop-download-tasks',
              title: (l10n) => l10n.routeDownloadTasksTitle,
              builder: (_, state) => buildDownloadTasksPage(state),
            ),
            _desktopBranch(
              path: desktopMovieSubscriptionsPath,
              name: 'desktop-movie-subscriptions',
              title: (l10n) => l10n.routeSubscriptionManagementTitle,
              builder: (_, _) => const MovieSubscriptionsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopActivityPath,
              name: 'desktop-activity',
              title: (l10n) => l10n.routeTaskCenterTitle,
              builder: (_, _) => const DesktopActivityPage(),
            ),
            _desktopBranch(
              path: desktopConfigurationPath,
              name: 'desktop-configuration',
              title: (l10n) => l10n.routeConfigurationTitle,
              builder: (_, state) => DesktopConfigurationPage(
                initialTab: routeQueryString(state, 'tab'),
              ),
            ),
          ],
          navigatorContainerBuilder: (context, navigationShell, children) =>
              DesktopBranchCache(
                currentIndex: navigationShell.currentIndex,
                children: children,
              ),
          pageBuilder: (context, state, navigationShell) =>
              NoTransitionPage<void>(
                key: state.pageKey,
                name: state.name ?? state.path,
                child: navigationShell,
              ),
        ),

        // 壳内详情/二级页
        ...buildSharedDiscoveryRoutes(
          mobile: false,
          buildRoute: _desktopShellRoute,
        ),
        _desktopShellRoute(
          path: '$desktopMediaLibrariesBrowsePath/:libraryId',
          name: 'desktop-media-library-detail',
          title: (l10n, _) => l10n.routeMediaLibrariesBrowseTitle,
          backTarget: desktopMediaLibrariesBrowsePath,
          builder: (_, state) => MediaLibraryDetailPage(
            libraryId: routePathInt(state, 'libraryId'),
            mobile: false,
            initialTab: routeQueryString(state, 'tab'),
          ),
        ),
        _desktopShellRoute(
          path: desktopRatingsPath,
          name: 'desktop-rated-movies',
          title: (l10n, _) => l10n.routeRatingsTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const RatedMoviesPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopRankingsPath,
          name: 'desktop-rankings',
          title: (l10n, _) => l10n.routeRankingsTitle,
          backTarget: desktopDiscoverPath,
          builder: (_, _) => const RankingsPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopSystemDiagnosticsPath,
          name: 'desktop-system-diagnostics',
          title: (l10n, _) => l10n.systemDiagnosticsComponentTitle,
          backTarget: desktopSystemOverviewPath,
          builder: (_, _) => const DesktopSystemDiagnosticsPage(),
        ),
        _desktopShellRoute(
          path: desktopNotificationsPath,
          name: 'desktop-notifications',
          title: (l10n, _) => l10n.routeNotificationsTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const NotificationsPage(mobile: false),
        ),
        ...buildSharedSearchRoutes(
          mobile: false,
          buildRoute: _desktopShellRoute,
        ),
        // /series/:seriesId、/makers、/directors 必须排在 /:movieNumber 之前
        _desktopShellRoute(
          path: '$desktopMovieSeriesPathPrefix/:seriesId',
          name: 'desktop-movie-series',
          title: (l10n, _) => l10n.routeSeriesMoviesTitle,
          backTarget: desktopMoviesPath,
          builder: (_, state) => buildSeriesMoviesPage(state, mobile: false),
        ),
        _desktopShellRoute(
          path: desktopMovieMakerPath,
          name: 'desktop-movie-maker',
          title: (l10n, state) {
            final name = state.uri.queryParameters['name']?.trim() ?? '';
            return name.isEmpty ? l10n.routeMakerMoviesTitle : name;
          },
          backTarget: desktopMoviesPath,
          builder: (_, state) => buildCreatorMoviesPage(
            state,
            kind: CreatorMoviesKind.maker,
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: desktopMovieDirectorPath,
          name: 'desktop-movie-director',
          title: (l10n, state) {
            final name = state.uri.queryParameters['name']?.trim() ?? '';
            return name.isEmpty ? l10n.routeDirectorMoviesTitle : name;
          },
          backTarget: desktopMoviesPath,
          builder: (_, state) => buildCreatorMoviesPage(
            state,
            kind: CreatorMoviesKind.director,
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopMoviesPath/:movieNumber',
          name: 'desktop-movie-detail',
          title: (l10n, _) => l10n.routeMovieDetailsTitle,
          backTarget: desktopMoviesPath,
          layout: AppShellLayout.immersive,
          builder: (_, state) => MovieDetailPage(
            movieNumber: state.pathParameters['movieNumber']!,
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopPlaylistsPath/:playlistId',
          name: 'desktop-playlist-detail',
          title: (l10n, _) => l10n.routePlaylistDetailsTitle,
          backTarget: desktopPlaylistsPath,
          builder: (_, state) => PlaylistDetailContent(
            playlistId: routePathInt(state, 'playlistId'),
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopActorsPath/:actorId',
          name: 'desktop-actor-detail',
          title: (l10n, _) => l10n.routeActorDetailsTitle,
          backTarget: desktopActorsPath,
          builder: (_, state) => ActorDetailContent(
            actorId: routePathInt(state, 'actorId'),
            mobile: false,
          ),
        ),
        ...buildSharedLibraryRoutes(
          mobile: false,
          buildRoute: _desktopShellRoute,
        ),
      ],
    ),
  ];
}

GoRoute _desktopRoute({
  required String path,
  required String name,
  required Widget Function(BuildContext context, GoRouterState state) builder,
}) {
  return GoRoute(
    path: path,
    name: name,
    pageBuilder: (context, state) => NoTransitionPage<void>(
      key: state.pageKey,
      name: name,
      child: builder(context, state),
    ),
  );
}

GoRoute _desktopShellRoute({
  required String path,
  required String name,
  required String Function(AppLocalizations l10n, GoRouterState state) title,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  String? backTarget,
  AppShellLayout layout = AppShellLayout.standard,
  bool showTopBar = true,
}) {
  return GoRoute(
    path: path,
    name: name,
    metadata: <String, dynamic>{
      _desktopChromeKey: _DesktopRouteChrome(
        title: title,
        backTarget: backTarget,
        layout: layout,
        showTopBar: showTopBar,
      ),
    },
    pageBuilder: (context, state) => NoTransitionPage<void>(
      key: state.pageKey,
      name: name,
      child: builder(context, state),
    ),
  );
}

StatefulShellBranch _desktopBranch({
  required String path,
  required String name,
  required String Function(AppLocalizations l10n) title,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  bool showTopBar = true,
}) {
  return StatefulShellBranch(
    routes: <RouteBase>[
      _desktopShellRoute(
        path: path,
        name: name,
        title: (l10n, _) => title(l10n),
        showTopBar: showTopBar,
        builder: builder,
      ),
    ],
  );
}

class _DesktopShellScope extends ConsumerWidget {
  const _DesktopShellScope({required this.state, required this.child});

  final GoRouterState state;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final unreadNotificationCount = ref.watch(
      notificationCenterProvider.select((value) => value.unreadCount),
    );
    final sidebarCollapsed = ref.watch(appShellSidebarCollapsedProvider);
    final appearance = ref.watch(appearanceProvider);
    final appearanceController = ref.read(appearanceProvider.notifier);
    final chrome =
        state.topRoute?.metadata?[_desktopChromeKey] as _DesktopRouteChrome?;
    final layout = chrome?.layout ?? AppShellLayout.standard;
    final currentPath = state.uri.path;
    final isSearchRoute =
        currentPath == desktopSearchPath ||
        currentPath.startsWith('$desktopSearchPath/');
    final topBarGlass =
        DesktopChromePolicy.of(context).usesGlassSidebar &&
        layout != AppShellLayout.immersive;
    return AppDesktopShell(
      currentPath: currentPath,
      layout: layout,
      topBarConfig: resolveDesktopTopBarConfig(state: state, l10n: l10n),
      shellNavigatorKey: desktopShellNavigatorKey,
      navItems: desktopNavItems(l10n),
      showTopBar: chrome?.showTopBar ?? true,
      sidebarCollapsed: sidebarCollapsed,
      onToggleSidebar: ref
          .read(appShellSidebarCollapsedProvider.notifier)
          .toggle,
      topBarActions: isSearchRoute
          ? null
          : TopBarSearchActions(
              currentPath: currentPath,
              glass: topBarGlass,
            ),
      unreadNotificationCount: unreadNotificationCount,
      isNotificationsActive: currentPath == desktopNotificationsPath,
      onOpenNotifications: () {
        if (currentPath == desktopNotificationsPath) return;
        context.push(desktopNotificationsPath, extra: currentPath);
      },
      onLogout: () => context.logOut(),
      appearanceMenu: SidebarAppearanceMenu(
        themeMode: appearance.themeMode,
        themeColor: appearance.themeColor,
        collapsed: sidebarCollapsed,
        onThemeModeChanged: appearanceController.setThemeMode,
        onThemeColorChanged: appearanceController.setThemeColor,
      ),
      versionFooter: SidebarVersionInfo(
        onOpenPluginUpdates: () {
          ref
              .read(configurationTabRequestProvider.notifier)
              .request('configuration-tab-plugins');
          context.go(desktopConfigurationPath);
        },
        onOpenFeatureGuide: () => showFeatureGuideDialog(context, mobile: false),
      ),
      child: child,
    );
  }
}
