import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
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
import 'package:sakuramedia/features/auth/widgets/account_security_content.dart';
import 'package:sakuramedia/features/downloads/pages/download_selection_policy_page.dart';
import 'package:sakuramedia/features/downloads/pages/movie_subscriptions_page.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/home/pages/mobile_overview_page.dart';
import 'package:sakuramedia/features/home/pages/system_overview_page.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/home/widgets/feature_guide_dialog.dart';
import 'package:sakuramedia/features/media/pages/media_import_page.dart';
import 'package:sakuramedia/features/media/pages/media_library_browse_page.dart';
import 'package:sakuramedia/features/media/pages/media_library_detail_page.dart';
import 'package:sakuramedia/features/media/pages/media_management_page.dart';
import 'package:sakuramedia/features/media/pages/media_tags_page.dart';
import 'package:sakuramedia/features/movies/pages/creator_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/pages/movies_page.dart';
import 'package:sakuramedia/features/movies/pages/rankings_page.dart';
import 'package:sakuramedia/features/movies/pages/rated_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/tags_page.dart';
import 'package:sakuramedia/features/player/widgets/external_player_settings_content.dart';
import 'package:sakuramedia/features/playlists/pages/playlist_detail_page.dart';
import 'package:sakuramedia/features/settings/pages/downloaders_page.dart';
import 'package:sakuramedia/features/settings/pages/indexers_page.dart';
import 'package:sakuramedia/features/settings/pages/media_libraries_page.dart';
import 'package:sakuramedia/features/settings/pages/metadata_sources_page.dart';
import 'package:sakuramedia/features/settings/pages/plugins_page.dart';
import 'package:sakuramedia/features/settings/pages/storage_connections_page.dart';
import 'package:sakuramedia/features/settings/pages/strm_export_page.dart';
import 'package:sakuramedia/features/settings/widgets/agent_connect_card.dart';
import 'package:sakuramedia/features/settings/widgets/appearance_settings_content.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_market_content.dart';
import 'package:sakuramedia/features/settings/widgets/system_maintenance_content.dart';
import 'package:sakuramedia/features/videos/pages/video_list_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/route_builders.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/decor/app_ambient_backdrop.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_shell.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';
import 'package:sakuramedia/widgets/shell/mobile/mobile_overview_drawer.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';
import 'package:sakuramedia/widgets/shell/sidebar_appearance_menu.dart';

final GlobalKey<NavigatorState> mobileRootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-root-navigator');
final GlobalKey<NavigatorState> mobileOverviewNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-overview-navigator');
final GlobalKey<NavigatorState> mobileDiscoverNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-discover-navigator');
final GlobalKey<NavigatorState> mobileMoviesNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-movies-navigator');
final GlobalKey<NavigatorState> mobileActorsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-actors-navigator');
final GlobalKey<NavigatorState> mobilePornboxNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-pornbox-navigator');

const int mobileOverviewBranchIndex = 0;

List<AppNavItem> mobileNavItems(AppLocalizations l10n) {
  return <AppNavItem>[
    AppNavItem(
      name: 'overview',
      label: l10n.overviewTabMine,
      path: mobileOverviewPath,
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
    AppNavItem(
      name: 'discover',
      label: l10n.routeDiscoverTitle,
      path: mobileDiscoverPath,
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore,
    ),
    AppNavItem(
      name: 'movies',
      label: l10n.routeMoviesTitle,
      path: mobileMoviesPath,
      icon: Icons.movie_outlined,
      activeIcon: Icons.movie,
    ),
    AppNavItem(
      name: 'actors',
      label: l10n.routeActorsTitle,
      path: mobileActorsPath,
      icon: Icons.face_4_outlined,
      activeIcon: Icons.face_4,
    ),
    AppNavItem(
      name: 'pornbox',
      label: l10n.routeVideosTitle,
      path: mobilePornboxPath,
      icon: Icons.video_library_outlined,
      activeIcon: Icons.video_library,
    ),
  ];
}

List<AppDrawerSection> mobileDrawerSections(
  AppLocalizations l10n, {
  required VoidCallback onClientProxyTap,
}) {
  return <AppDrawerSection>[
    AppDrawerSection(
      id: 'home',
      header: l10n.shellDrawerGroupHome,
      entries: <AppDrawerEntry>[
        AppDrawerEntry(
          key: 'overview',
          path: mobileSystemOverviewPath,
          label: l10n.routeSystemOverviewTitle,
          icon: Icons.space_dashboard_outlined,
        ),
        AppDrawerEntry(
          key: 'notifications',
          path: mobileNotificationsPath,
          label: l10n.shellNavNotifications,
          icon: Icons.notifications_none_rounded,
          badge: AppDrawerBadge.notifications,
        ),
      ],
    ),
    AppDrawerSection(
      id: 'content',
      header: l10n.shellDrawerGroupMyContent,
      entries: <AppDrawerEntry>[
        AppDrawerEntry(
          key: 'browse-media-libraries',
          path: mobileMediaLibrariesBrowsePath,
          label: l10n.routeMediaLibrariesBrowseTitle,
          icon: Icons.perm_media_outlined,
        ),
        AppDrawerEntry(
          key: 'ratings',
          path: mobileRatingsPath,
          label: l10n.shellNavMyRatings,
          icon: Icons.star_outline_rounded,
        ),
        AppDrawerEntry(
          key: 'tags',
          path: mobileTagsPath,
          label: l10n.shellNavTags,
          icon: Icons.sell_outlined,
        ),
      ],
    ),
    AppDrawerSection(
      id: 'downloads-tasks',
      header: l10n.shellDrawerGroupDownloadsTasks,
      entries: <AppDrawerEntry>[
        AppDrawerEntry(
          key: 'download-tasks',
          path: mobileDownloadTasksPath,
          label: l10n.shellNavDownloadTasks,
          icon: Icons.download_for_offline_outlined,
        ),
        AppDrawerEntry(
          key: 'activity',
          path: mobileActivityPath,
          label: l10n.shellNavTaskCenter,
          icon: Icons.bolt_outlined,
        ),
        AppDrawerEntry(
          key: 'movie-subscriptions',
          path: mobileMovieSubscriptionsPath,
          label: l10n.shellNavSubscriptions,
          icon: Icons.bookmark_added_outlined,
        ),
      ],
    ),
    AppDrawerSection(
      id: 'media-connections',
      header: l10n.shellDrawerGroupMediaConnections,
      entries: <AppDrawerEntry>[
        AppDrawerEntry(
          key: 'media-management',
          path: mobileMediaManagementPath,
          label: l10n.shellNavMediaManagement,
          icon: Icons.video_settings_outlined,
        ),
        AppDrawerEntry(
          key: 'media-import',
          path: mobileMediaImportPath,
          label: l10n.shellNavMediaImport,
          icon: Icons.drive_folder_upload_outlined,
        ),
        AppDrawerEntry(
          key: 'storage-connections',
          path: mobileSettingsStorageConnectionsPath,
          label: l10n.configTabStorageConnections,
          icon: Icons.cloud_outlined,
        ),
        AppDrawerEntry(
          key: 'media-libraries',
          path: mobileSettingsMediaLibrariesPath,
          label: l10n.shellNavMediaLibraries,
          icon: Icons.video_library_outlined,
        ),
        AppDrawerEntry(
          key: 'media-tags',
          path: mobileSettingsMediaTagsPath,
          label: l10n.shellNavMediaTags,
          icon: Icons.sell_outlined,
        ),
        AppDrawerEntry(
          key: 'metadata-sources',
          path: mobileSettingsMetadataSourcesPath,
          label: l10n.configTabMetadataSources,
          icon: Icons.cloud_sync_outlined,
        ),
        AppDrawerEntry(
          key: 'strm-export',
          path: mobileSettingsStrmExportPath,
          label: l10n.configTabStrmExport,
          icon: Icons.output_rounded,
        ),
        AppDrawerEntry(
          key: 'downloaders',
          path: mobileSettingsDownloadersPath,
          label: l10n.shellNavDownloaders,
          icon: Icons.download_outlined,
        ),
        AppDrawerEntry(
          key: 'indexers',
          path: mobileSettingsIndexersPath,
          label: l10n.shellNavIndexers,
          icon: Icons.travel_explore_outlined,
        ),
        AppDrawerEntry(
          key: 'download-selection',
          path: mobileSettingsDownloadSelectionPath,
          label: l10n.configTabDownloadSelection,
          icon: Icons.filter_alt_outlined,
        ),
      ],
    ),
    AppDrawerSection(
      id: 'system-account',
      header: l10n.shellDrawerGroupSystemAccount,
      entries: <AppDrawerEntry>[
        AppDrawerEntry(
          key: 'plugins',
          path: mobileSettingsPluginsPath,
          label: l10n.shellNavPlugins,
          icon: Icons.extension_outlined,
        ),
        AppDrawerEntry(
          key: 'agent-connect',
          path: mobileAgentConnectPath,
          label: l10n.agentConnectTitle,
          icon: Icons.smart_toy_outlined,
        ),
        AppDrawerEntry(
          key: 'system-maintenance',
          path: mobileSettingsSystemMaintenancePath,
          label: l10n.shellNavSystemMaintenance,
          icon: Icons.build_outlined,
        ),
        AppDrawerEntry(
          key: 'external-player',
          path: mobileSettingsExternalPlayerPath,
          label: l10n.shellNavExternalPlayer,
          icon: Icons.open_in_new_rounded,
          visible: () => !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
        ),
        AppDrawerEntry(
          key: 'appearance',
          path: mobileSettingsAppearancePath,
          label: l10n.shellNavAppearance,
          icon: Icons.palette_outlined,
        ),
        AppDrawerEntry(
          key: 'client-proxy',
          onTap: onClientProxyTap,
          label: l10n.clientProxyTitle,
          icon: Icons.settings_ethernet_rounded,
          visible: () => !kIsWeb,
        ),
        AppDrawerEntry(
          key: 'account-security',
          path: mobileSettingsAccountSecurityPath,
          label: l10n.shellNavAccountSecurity,
          icon: Icons.security_rounded,
        ),
      ],
    ),
  ];
}

List<RouteBase> buildMobileRouteTree() {
  return <RouteBase>[
    // 登录页与壳外全屏播放/投屏页
    GoRoute(
      path: loginPath,
      name: 'login',
      pageBuilder: (_, state) => MaterialPage<void>(
        key: state.pageKey,
        name: 'login',
        child: const LoginPage(platform: AppPlatform.mobile),
      ),
    ),
    ...buildFullscreenPlayerRoutes(
      mobile: true,
      buildRoute: _mobileCupertinoRoute,
    ),

    // 壳外搜索、抽屉入口与设置子页
    ...buildSharedSearchRoutes(
      mobile: true,
      buildRoute: _mobileSharedSubpage(),
    ),
    _mobileSubpage(
      path: mobileMediaLibrariesBrowsePath,
      name: 'mobile-media-libraries-browse',
      title: (l10n, _) => l10n.routeMediaLibrariesBrowseTitle,
      glassChrome: true,
      builder: (_, _) => const MediaLibraryBrowsePage(mobile: true),
    ),
    _mobileSubpage(
      path: '$mobileMediaLibrariesBrowsePath/:libraryId',
      name: 'mobile-media-library-detail',
      title: (l10n, _) => l10n.routeMediaLibrariesBrowseTitle,
      backTarget: mobileMediaLibrariesBrowsePath,
      glassChrome: true,
      builder: (_, state) => MediaLibraryDetailPage(
        libraryId: routePathInt(state, 'libraryId'),
        mobile: true,
        initialTab: routeQueryString(state, 'tab'),
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsStorageConnectionsPath,
      name: 'mobile-settings-storage-connections',
      title: (l10n, _) => l10n.configTabStorageConnections,
      builder: (_, _) => const StorageConnectionsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsMediaLibrariesPath,
      name: 'mobile-settings-media-libraries',
      title: (l10n, _) => l10n.configTabMediaLibraries,
      builder: (_, _) => const MediaLibrariesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsMediaTagsPath,
      name: 'mobile-settings-media-tags',
      title: (l10n, _) => l10n.configTabMediaTags,
      builder: (_, _) => const MediaTagsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsMetadataSourcesPath,
      name: 'mobile-settings-metadata-sources',
      title: (l10n, _) => l10n.configTabMetadataSources,
      builder: (_, _) => const MetadataSourcesPage(active: true, mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsStrmExportPath,
      name: 'mobile-settings-strm-export',
      title: (l10n, _) => l10n.configTabStrmExport,
      builder: (_, _) => const StrmExportPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsPluginsPath,
      name: 'mobile-settings-plugins',
      title: (l10n, _) => l10n.configTabPlugins,
      builder: (_, _) => const PluginsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsPluginMarketPath,
      name: 'mobile-settings-plugin-market',
      title: (l10n, _) => l10n.pluginMarketTitle,
      builder: (_, _) => const PluginMarketContent(mobile: true),
    ),
    _mobileSubpage(
      path: mobileRatingsPath,
      name: 'mobile-rated-movies',
      title: (l10n, _) => l10n.routeRatingsTitle,
      glassChrome: true,
      builder: (_, _) => const RatedMoviesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSystemOverviewPath,
      name: 'mobile-system-overview',
      title: (l10n, _) => l10n.routeSystemOverviewTitle,
      builder: (_, _) => const SystemOverviewPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileMediaImportPath,
      name: 'mobile-media-import',
      title: (l10n, _) => l10n.routeMediaImportTitle,
      builder: (_, _) => const MediaImportPage(),
    ),
    _mobileSubpage(
      path: mobileActivityPath,
      name: 'mobile-activity',
      title: (l10n, _) => l10n.routeTaskCenterTitle,
      glassChrome: true,
      builder: (_, _) => const DesktopActivityPage(),
    ),
    _mobileSubpage(
      path: mobileDownloadTasksPath,
      name: 'mobile-download-tasks',
      title: (l10n, _) => l10n.routeDownloadTasksTitle,
      glassChrome: true,
      builder: (_, state) => buildDownloadTasksPage(state),
    ),
    _mobileSubpage(
      path: mobileNotificationsPath,
      name: 'mobile-notifications',
      title: (l10n, _) => l10n.routeMessagesTitle,
      glassChrome: true,
      builder: (_, _) => const NotificationsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileMediaManagementPath,
      name: 'mobile-media-management',
      title: (l10n, _) => l10n.routeMediaManagementTitle,
      glassChrome: true,
      builder: (_, _) => const MediaManagementContent(mobile: true),
    ),
    _mobileSubpage(
      path: mobileMovieSubscriptionsPath,
      name: 'mobile-movie-subscriptions',
      title: (l10n, _) => l10n.routeSubscriptionManagementTitle,
      glassChrome: true,
      builder: (_, _) => const MovieSubscriptionsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsDownloadersPath,
      name: 'mobile-settings-downloaders',
      title: (l10n, _) => l10n.configTabDownloadClients,
      builder: (_, _) => const DownloadersPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsIndexersPath,
      name: 'mobile-settings-indexers',
      title: (l10n, _) => l10n.configTabIndexers,
      builder: (_, _) => const IndexersPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsDownloadSelectionPath,
      name: 'mobile-settings-download-selection',
      title: (l10n, _) => l10n.configTabDownloadSelection,
      autoHideAppBar: false,
      builder: (_, _) => const MobileDownloadSelectionPolicyPage(),
    ),
    _mobileSubpage(
      path: mobileAgentConnectPath,
      name: 'mobile-agent-connect',
      title: (l10n, _) => l10n.agentConnectTitle,
      builder: (_, _) => const SingleChildScrollView(
        key: Key('agent-connect-page'),
        child: AgentConnectCard(isMobile: true),
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsSystemMaintenancePath,
      name: 'mobile-settings-system-maintenance',
      title: (l10n, _) => l10n.configTabSystemMaintenance,
      builder: (_, _) => const SystemMaintenanceContent(
        active: true,
        variant: SystemMaintenanceContentVariant.mobile,
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsExternalPlayerPath,
      name: 'mobile-settings-external-player',
      title: (l10n, _) => l10n.configTabExternalPlayer,
      builder: (_, _) => ListView(
        key: const Key('mobile-external-player-settings'),
        children: const <Widget>[ExternalPlayerSettingsContent()],
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsAppearancePath,
      name: 'mobile-settings-appearance',
      title: (l10n, _) => l10n.configTabAppearance,
      builder: (_, _) => ListView(
        key: const Key('mobile-appearance-settings'),
        children: const <Widget>[AppearanceSettingsContent()],
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsAccountSecurityPath,
      name: 'mobile-settings-account-security',
      title: (l10n, _) => l10n.configTabAccountSecurity,
      builder: (_, _) => const AccountSecurityContent(mobile: true),
    ),
    _mobileSubpage(
      path: mobileTagsPath,
      name: 'mobile-tags',
      title: (l10n, _) => l10n.routeTagsTitle,
      glassChrome: true,
      builder: (_, _) => const TagsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileRankingsPath,
      name: 'mobile-rankings',
      title: (l10n, _) => l10n.routeRankingsBoardTitle,
      backTarget: mobileDiscoverPath,
      glassChrome: true,
      builder: (_, _) => const RankingsPage(mobile: true, embedded: true),
    ),
    ...buildSharedLibraryRoutes(
      mobile: true,
      buildRoute: _mobileSharedSubpage(glassChrome: true),
    ),

    // 移动端 5 底栏主壳
    StatefulShellRoute.indexedStack(
      branches: <StatefulShellBranch>[
        _mobileBranch(
          navigatorKey: mobileOverviewNavigatorKey,
          path: mobileOverviewPath,
          name: 'mobile-overview',
          child: const MobileOverviewPage(),
          routes: <RouteBase>[
            _mobileSubpage(
              path: 'playlists/:playlistId',
              name: 'mobile-playlist-detail',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routePlaylistDetailsTitle,
              glassChrome: true,
              builder: (_, state) => PlaylistDetailContent(
                playlistId: routePathInt(state, 'playlistId'),
                mobile: true,
              ),
            ),
          ],
        ),
        _mobileBranch(
          navigatorKey: mobileDiscoverNavigatorKey,
          path: mobileDiscoverPath,
          name: 'mobile-discover',
          child: const DiscoveryHubPage(mobile: true),
          routes: <RouteBase>[
            ...buildSharedDiscoveryRoutes(
              mobile: true,
              buildRoute: _mobileSharedSubpage(
                parentNavigatorKey: mobileRootNavigatorKey,
                glassChrome: true,
              ),
            ),
          ],
        ),
        _mobileBranch(
          navigatorKey: mobileMoviesNavigatorKey,
          path: mobileMoviesPath,
          name: 'mobile-movies',
          child: const MoviesPage(mobile: true),
          routes: <RouteBase>[
            // series/:seriesId、makers、directors 必须排在 :movieNumber 之前
            _mobileSubpage(
              path: 'series/:seriesId',
              name: 'mobile-movie-series',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routeSeriesMoviesTitle,
              backTarget: mobileMoviesPath,
              glassChrome: true,
              builder: (_, state) => buildSeriesMoviesPage(state, mobile: true),
            ),
            _mobileSubpage(
              path: 'makers',
              name: 'mobile-movie-maker',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routeMakerMoviesTitle,
              backTarget: mobileMoviesPath,
              glassChrome: true,
              builder: (_, state) => buildCreatorMoviesPage(
                state,
                kind: CreatorMoviesKind.maker,
                mobile: true,
              ),
            ),
            _mobileSubpage(
              path: 'directors',
              name: 'mobile-movie-director',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routeDirectorMoviesTitle,
              backTarget: mobileMoviesPath,
              glassChrome: true,
              builder: (_, state) => buildCreatorMoviesPage(
                state,
                kind: CreatorMoviesKind.director,
                mobile: true,
              ),
            ),
            _mobileSubpage(
              path: ':movieNumber',
              name: 'mobile-movie-detail',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routeMovieDetailsTitle,
              backTarget: mobileMoviesPath,
              bodyPadding: AppPageInsets.zero,
              immersive: true,
              builder: (_, state) => MovieDetailPage(
                movieNumber: state.pathParameters['movieNumber']!,
                mobile: true,
              ),
            ),
          ],
        ),
        _mobileBranch(
          navigatorKey: mobileActorsNavigatorKey,
          path: mobileActorsPath,
          name: 'mobile-actors',
          child: const ActorsPage(mobile: true),
          routes: <RouteBase>[
            _mobileSubpage(
              path: ':actorId',
              name: 'mobile-actor-detail',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n, _) => l10n.routeActorDetailsTitle,
              backTarget: mobileActorsPath,
              glassChrome: true,
              builder: (_, state) => ActorDetailContent(
                actorId: routePathInt(state, 'actorId'),
                mobile: true,
              ),
            ),
          ],
        ),
        _mobileBranch(
          navigatorKey: mobilePornboxNavigatorKey,
          path: mobilePornboxPath,
          name: 'mobile-pornbox',
          child: const VideoListPage(mobile: true),
        ),
      ],
      builder: (context, state, navigationShell) =>
          _MobileRootShellScope(state: state, navigationShell: navigationShell),
    ),
  ];
}

StatefulShellBranch _mobileBranch({
  required GlobalKey<NavigatorState> navigatorKey,
  required String path,
  required String name,
  required Widget child,
  List<RouteBase> routes = const <RouteBase>[],
}) {
  return StatefulShellBranch(
    navigatorKey: navigatorKey,
    routes: <RouteBase>[
      GoRoute(
        path: path,
        name: name,
        pageBuilder: (_, state) => NoTransitionPage<void>(
          key: state.pageKey,
          name: name,
          child: child,
        ),
        routes: routes,
      ),
    ],
  );
}

GoRoute _mobileCupertinoRoute({
  required String path,
  required String name,
  required Widget Function(BuildContext context, GoRouterState state) builder,
}) {
  return GoRoute(
    path: path,
    name: name,
    pageBuilder: (context, state) => CupertinoPage<void>(
      key: state.pageKey,
      name: name,
      child: builder(context, state),
    ),
  );
}

SharedShellRouteBuilder _mobileSharedSubpage({
  GlobalKey<NavigatorState>? parentNavigatorKey,
  bool glassChrome = false,
}) =>
    ({
      required String path,
      required String name,
      required String Function(AppLocalizations l10n, GoRouterState state)
      title,
      required Widget Function(BuildContext context, GoRouterState state)
      builder,
      String? backTarget,
    }) => _mobileSubpage(
      path: path,
      name: name,
      title: title,
      builder: builder,
      backTarget: backTarget ?? mobileOverviewPath,
      parentNavigatorKey: parentNavigatorKey,
      glassChrome: glassChrome,
    );

GoRoute _mobileSubpage({
  required String path,
  required String name,
  required String Function(AppLocalizations l10n, GoRouterState state) title,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  String backTarget = mobileOverviewPath,
  GlobalKey<NavigatorState>? parentNavigatorKey,
  EdgeInsetsGeometry bodyPadding = AppPageInsets.compactStandard,
  bool immersive = false,
  bool glassChrome = false,
  bool autoHideAppBar = true,
}) {
  return GoRoute(
    path: path,
    name: name,
    parentNavigatorKey: parentNavigatorKey,
    pageBuilder: (context, state) => CupertinoPage<void>(
      key: state.pageKey,
      name: name,
      child: Builder(
        builder: (context) => AppMobileSubpageShell(
          title: title(AppLocalizations.of(context), state),
          defaultLocation: backTarget,
          fallbackPath: routeFallbackPath(
            state.extra,
            platform: AppPlatform.mobile,
          ),
          currentPath: state.uri.path,
          bodyPadding: bodyPadding,
          immersive: immersive,
          glassChrome: glassChrome,
          autoHideAppBar: autoHideAppBar,
          child: builder(context, state),
        ),
      ),
    ),
  );
}

class _MobileRootShellScope extends ConsumerWidget {
  const _MobileRootShellScope({
    required this.state,
    required this.navigationShell,
  });

  final GoRouterState state;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPath = state.uri.path;
    final enableOverviewDrawer =
        navigationShell.currentIndex == mobileOverviewBranchIndex;
    final enableOverviewDrawerDrag =
        enableOverviewDrawer &&
        currentPath == mobileOverviewPath &&
        ref.watch(mobileOverviewTabIndexProvider) == 0;
    final l10n = ref.watch(appLocalizationsProvider);
    return AppMobileShell(
      currentPath: currentPath,
      navItems: mobileNavItems(l10n),
      currentIndex: navigationShell.currentIndex,
      drawer: enableOverviewDrawer
          ? Consumer(
              builder: (drawerContext, drawerRef, _) {
                final appearance = drawerRef.watch(appearanceProvider);
                final appearanceController = drawerRef.read(
                  appearanceProvider.notifier,
                );
                return MobileOverviewDrawer(
                  hostContext: context,
                  sections: mobileDrawerSections(
                    l10n,
                    onClientProxyTap: () => showNetworkProxyDialog(context),
                  ),
                  unreadNotificationCount: drawerRef.watch(
                    notificationCenterProvider.select(
                      (value) => value.unreadCount,
                    ),
                  ),
                  onSelected: (entry) => context.push(entry.path!),
                  onLogout: () => context.logOut(),
                  appearanceMenu: SidebarAppearanceMenu(
                    themeMode: appearance.themeMode,
                    themeColor: appearance.themeColor,
                    onThemeModeChanged: appearanceController.setThemeMode,
                    onThemeColorChanged: appearanceController.setThemeColor,
                  ),
                  versionFooter: SidebarVersionInfo(
                    onOpenPluginUpdates: () {
                      Navigator.of(drawerContext).pop();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (context.mounted) {
                          context.push(mobileSettingsPluginsPath);
                        }
                      });
                    },
                    onOpenFeatureGuide: () {
                      Navigator.of(drawerContext).pop();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (context.mounted) {
                          showFeatureGuideDialog(context, mobile: true);
                        }
                      });
                    },
                  ),
                );
              },
            )
          : null,
      drawerEnableOpenDragGesture: enableOverviewDrawerDrag,
      drawerScrimColor: context.appColors.modalBarrier,
      background: const AppAmbientBackdrop(
        mobile: true,
        child: SizedBox.expand(),
      ),
      onDestinationSelected: (index) {
        navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        );
      },
      child: navigationShell,
    );
  }
}
