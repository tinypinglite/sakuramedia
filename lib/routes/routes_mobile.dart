import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/features/account/presentation/widgets/account_security_content.dart';
import 'package:sakuramedia/features/activity/presentation/pages/desktop/activity_page.dart';
import 'package:sakuramedia/features/activity/presentation/pages/mobile/notifications_page.dart';
import 'package:sakuramedia/features/activity/presentation/providers/notification_center_provider.dart';
import 'package:sakuramedia/features/actors/presentation/pages/shared/actor_detail_content.dart';
import 'package:sakuramedia/features/actors/presentation/pages/shared/actors_page.dart';
import 'package:sakuramedia/features/agent_connect/presentation/widgets/agent_connect_card.dart';
import 'package:sakuramedia/features/auth/presentation/actions/auth_actions.dart';
import 'package:sakuramedia/features/auth/presentation/login_page.dart';
import 'package:sakuramedia/features/cast/presentation/pages/cast_remote_page.dart';
import 'package:sakuramedia/features/clip_collections/presentation/pages/shared/clip_collection_detail_content.dart';
import 'package:sakuramedia/features/clip_collections/presentation/pages/shared/clip_collection_play_content.dart';
import 'package:sakuramedia/features/clip_collections/presentation/pages/shared/clip_collections_content.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/mobile/mobile_download_selection_policy_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/downloaders_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/indexers_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/media_libraries_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/media_tags_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/metadata_sources_page.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/appearance_settings_content.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/system_maintenance_content.dart';
import 'package:sakuramedia/features/discovery/presentation/pages/shared/discovery_recommendation_content.dart';
import 'package:sakuramedia/features/downloads/presentation/pages/desktop/download_tasks_page.dart';
import 'package:sakuramedia/features/external_player/presentation/widgets/external_player_settings_content.dart';
import 'package:sakuramedia/features/image_search/presentation/image_search_filter_state.dart';
import 'package:sakuramedia/features/image_search/presentation/pages/shared/image_search_draft_page.dart';
import 'package:sakuramedia/features/image_search/presentation/providers/image_search_state.dart';
import 'package:sakuramedia/features/media/presentation/pages/shared/media_management_content.dart';
import 'package:sakuramedia/features/media_import/presentation/pages/shared/media_import_page.dart';
import 'package:sakuramedia/features/moment_collections/presentation/pages/shared/moment_collection_detail_content.dart';
import 'package:sakuramedia/features/moment_collections/presentation/pages/shared/moment_collections_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_merged_play_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_player_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/rated_movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/series_movies_content.dart';
import 'package:sakuramedia/features/overview/presentation/pages/mobile/mobile_overview_page.dart';
import 'package:sakuramedia/features/overview/presentation/pages/mobile/system_overview_page.dart';
import 'package:sakuramedia/features/overview/presentation/pages/shared/latest_movies_page.dart';
import 'package:sakuramedia/features/overview/presentation/pages/shared/recently_subscribed_movies_page.dart';
import 'package:sakuramedia/features/overview/presentation/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/playlists/data/dto/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/presentation/pages/shared/playlist_detail_content.dart';
import 'package:sakuramedia/features/playlists/presentation/pages/shared/system_playlist_page.dart';
import 'package:sakuramedia/features/plugins/presentation/pages/mobile/mobile_plugins_page.dart';
import 'package:sakuramedia/features/plugins/presentation/widgets/plugin_market_content.dart';
import 'package:sakuramedia/features/rankings/presentation/pages/shared/rankings_page.dart';
import 'package:sakuramedia/features/recent_views/presentation/pages/shared/recent_views_page.dart';
import 'package:sakuramedia/features/search/presentation/catalog_search_page.dart';
import 'package:sakuramedia/features/subscriptions/presentation/pages/shared/follow_page.dart';
import 'package:sakuramedia/features/subscriptions/presentation/pages/shared/movie_subscriptions_page.dart';
import 'package:sakuramedia/features/tags/presentation/pages/tags_page.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_collection_detail_content.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_collection_play_content.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_collections_content.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_list_page.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_player_content.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_thumbnail_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_route_target.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/domain/movies/player/landscape_player_system_ui.dart';
import 'package:sakuramedia/widgets/domain/settings/network_proxy_dialog.dart';
import 'package:sakuramedia/widgets/domain/updates/sidebar_version_info.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_ambient_backdrop.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_shell.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';
import 'package:sakuramedia/widgets/shell/mobile/mobile_overview_drawer.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';

final GlobalKey<NavigatorState> mobileRootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-root-navigator');
final GlobalKey<NavigatorState> mobileOverviewNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-overview-navigator');
final GlobalKey<NavigatorState> mobileMoviesNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-movies-navigator');
final GlobalKey<NavigatorState> mobileActorsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-actors-navigator');
final GlobalKey<NavigatorState> mobileRankingsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-rankings-navigator');
final GlobalKey<NavigatorState> mobilePornboxNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-pornbox-navigator');

const int mobileOverviewBranchIndex = 0;
const double _mobilePlayerDividerHandleBuffer = 12;

List<AppNavItem> mobileNavItems(AppLocalizations l10n) {
  return <AppNavItem>[
    AppNavItem(
      name: 'overview',
      label: l10n.routeOverviewTitle,
      path: mobileOverviewPath,
      icon: Icons.pix_outlined,
      activeIcon: Icons.pix,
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
      name: 'rankings',
      label: l10n.routeRankingsBoardTitle,
      path: mobileRankingsPath,
      icon: Icons.local_fire_department_outlined,
      activeIcon: Icons.local_fire_department,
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
          label: l10n.shellNavOverview,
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
          key: 'favorites',
          path: mobileFavoritesPath,
          label: l10n.shellNavFavorites,
          icon: Icons.favorite_border_rounded,
        ),
        AppDrawerEntry(
          key: 'recently-played',
          path: mobileRecentlyPlayedPath,
          label: l10n.shellNavRecentlyPlayed,
          icon: Icons.play_circle_outline_rounded,
        ),
        AppDrawerEntry(
          key: 'recent-views',
          path: mobileRecentViewsPath,
          label: l10n.shellNavRecentViews,
          icon: Icons.visibility_outlined,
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
          visible: () => defaultTargetPlatform == TargetPlatform.android,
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
    _mobileCupertinoRoute(
      path: '$mobileMoviesPath/:movieNumber/player',
      name: 'mobile-movie-player',
      builder: (_, state) {
        final movieNumber = state.pathParameters['movieNumber']!;
        final fallbackPath = MobileRoutes.movieDetail(
          movieNumber: movieNumber,
        ).path;
        final mergedLibraryId = routeQueryInt(
          state,
          'mergedLibraryId',
          alias: 'merged-library-id',
        );
        final mergedMediaIds = parseMergedMediaIds(
          routeQueryString(state, 'mergedMediaIds', alias: 'merged-media-ids'),
        );
        final initialMediaId = routeQueryInt(
          state,
          'mediaId',
          alias: 'media-id',
        );
        final initialPositionSeconds = routeQueryInt(
          state,
          'positionSeconds',
          alias: 'position-seconds',
        );
        return MobileLandscapePlayerShell(
          builder: (orientationLock) {
            if (mergedLibraryId != null) {
              return MovieMergedPlayContent(
                movieNumber: movieNumber,
                libraryId: mergedLibraryId,
                mediaIds: mergedMediaIds,
                fallbackPath: fallbackPath,
                useTouchOptimizedControls: true,
                imageSearchRoutePath: mobileImageSearchPath,
                orientationLock: orientationLock,
              );
            }
            return MoviePlayerContent(
              movieNumber: movieNumber,
              initialMediaId: initialMediaId,
              initialPositionSeconds: initialPositionSeconds,
              fallbackPath: fallbackPath,
              imageSearchRoutePath: mobileImageSearchPath,
              useTouchOptimizedControls: true,
              dividerHandleBuffer: _mobilePlayerDividerHandleBuffer,
              orientationLock: orientationLock,
            );
          },
        );
      },
    ),
    _mobileCupertinoRoute(
      path: mobileCastRemotePath,
      name: 'mobile-cast-remote',
      builder: (_, _) => const CastRemotePage(),
    ),
    _mobileCupertinoRoute(
      path: '$mobileVideosPath/:videoId/player',
      name: 'mobile-video-player',
      builder: (_, state) {
        final videoId = int.parse(state.pathParameters['videoId']!);
        final initialPositionSeconds = routeQueryInt(
          state,
          'positionSeconds',
          alias: 'position-seconds',
        );
        return MobileLandscapePlayerShell(
          builder: (orientationLock) => VideoPlayerContent(
            videoId: videoId,
            fallbackPath: mobilePornboxPath,
            initialPositionSeconds: initialPositionSeconds,
            imageSearchRoutePath: mobileImageSearchPath,
            useTouchOptimizedControls: true,
            orientationLock: orientationLock,
          ),
        );
      },
    ),
    _mobileCupertinoRoute(
      path: '$mobileClipCollectionsPath/:collectionId/play',
      name: 'mobile-clip-collection-play',
      builder: (_, state) {
        final collectionId = int.parse(state.pathParameters['collectionId']!);
        final startIndex = routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!;
        return MobileLandscapePlayerShell(
          builder: (orientationLock) => ClipCollectionPlayContent(
            collectionId: collectionId,
            startIndex: startIndex,
            useTouchOptimizedControls: true,
            orientationLock: orientationLock,
          ),
        );
      },
    ),
    _mobileCupertinoRoute(
      path: '$mobileVideoCollectionsPath/:collectionId/play',
      name: 'mobile-video-collection-play',
      builder: (_, state) {
        final collectionId = int.parse(state.pathParameters['collectionId']!);
        final startIndex = routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!;
        final sort = routeQueryString(state, 'sort');
        return MobileLandscapePlayerShell(
          builder: (orientationLock) => VideoCollectionPlayContent(
            collectionId: collectionId,
            startIndex: startIndex,
            sort: sort,
            imageSearchRoutePath: mobileImageSearchPath,
            useTouchOptimizedControls: true,
            orientationLock: orientationLock,
          ),
        );
      },
    ),

    // 壳外搜索、抽屉入口与设置子页
    _mobileSubpage(
      path: mobileSearchPath,
      name: 'mobile-search-empty',
      title: (l10n) => l10n.routeSearchTitle,
      builder: (_, state) => CatalogSearchPage(
        initialQuery: '',
        mobile: true,
        initialUseOnlineSearch: routeQueryBool(
          state,
          'useOnlineSearch',
          alias: 'use-online-search',
        ),
      ),
    ),
    // 静态路径 /image 必须排在 /:query 之前
    _mobileSubpage(
      path: mobileImageSearchPath,
      name: 'mobile-image-search',
      title: (l10n) => l10n.routeImageSearchTitle,
      builder: (_, state) => ImageSearchDraftPage(
        platform: AppPlatform.mobile,
        draftId: routeQueryString(state, 'draftId', alias: 'draft-id'),
        currentMovieNumber: routeQueryString(
          state,
          'currentMovieNumber',
          alias: 'current-movie-number',
        ),
        initialCurrentMovieScope:
            ImageSearchCurrentMovieScope.values.asNameMap()[routeQueryString(
              state,
              'currentMovieScope',
              alias: 'current-movie-scope',
            )] ??
            ImageSearchCurrentMovieScope.all,
        initialInputKind:
            ImageSearchInputKind.values.asNameMap()[routeQueryString(
              state,
              'mode',
            )] ??
            ImageSearchInputKind.image,
      ),
    ),
    _mobileSubpage(
      path: '$mobileSearchPath/:query',
      name: 'mobile-search',
      title: (l10n) => l10n.routeSearchTitle,
      builder: (_, state) => CatalogSearchPage(
        initialQuery: state.pathParameters['query']!,
        mobile: true,
        initialUseOnlineSearch: routeQueryBool(
          state,
          'useOnlineSearch',
          alias: 'use-online-search',
        ),
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsMediaLibrariesPath,
      name: 'mobile-settings-media-libraries',
      title: (l10n) => l10n.configTabMediaLibraries,
      builder: (_, _) => const MediaLibrariesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsMediaTagsPath,
      name: 'mobile-settings-media-tags',
      title: (l10n) => l10n.configTabMediaTags,
      builder: (_, _) => const MediaTagsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsMetadataSourcesPath,
      name: 'mobile-settings-metadata-sources',
      title: (l10n) => l10n.configTabMetadataSources,
      builder: (_, _) => const MetadataSourcesPage(active: true, mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsPluginsPath,
      name: 'mobile-settings-plugins',
      title: (l10n) => l10n.configTabPlugins,
      builder: (_, _) => const MobilePluginsPage(),
    ),
    _mobileSubpage(
      path: mobileSettingsPluginMarketPath,
      name: 'mobile-settings-plugin-market',
      title: (l10n) => l10n.pluginMarketTitle,
      builder: (_, _) => const PluginMarketContent(mobile: true),
    ),
    _mobileSubpage(
      path: mobileLatestMoviesPath,
      name: 'mobile-latest-movies',
      title: (l10n) => l10n.routeLatestAddedTitle,
      glassChrome: true,
      builder: (_, _) => const LatestMoviesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileRecentlySubscribedMoviesPath,
      name: 'mobile-recently-subscribed-movies',
      title: (l10n) => l10n.routeRecentlySubscribedTitle,
      glassChrome: true,
      builder: (_, _) => const RecentlySubscribedMoviesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileRecentViewsPath,
      name: 'mobile-recent-views',
      title: (l10n) => l10n.routeRecentViewsTitle,
      glassChrome: true,
      builder: (_, _) => const RecentViewsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileFavoritesPath,
      name: 'mobile-favorites',
      title: (l10n) => l10n.routeFavoritesTitle,
      glassChrome: true,
      builder: (_, _) =>
          const SystemPlaylistPage(kind: PlaylistKind.favorites, mobile: true),
    ),
    _mobileSubpage(
      path: mobileRecentlyPlayedPath,
      name: 'mobile-recently-played',
      title: (l10n) => l10n.routeRecentlyPlayedTitle,
      glassChrome: true,
      builder: (_, _) => const SystemPlaylistPage(
        kind: PlaylistKind.recentlyPlayed,
        mobile: true,
      ),
    ),
    _mobileSubpage(
      path: mobileRatingsPath,
      name: 'mobile-rated-movies',
      title: (l10n) => l10n.routeRatingsTitle,
      glassChrome: true,
      builder: (_, _) => const RatedMoviesPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSystemOverviewPath,
      name: 'mobile-system-overview',
      title: (l10n) => l10n.routeOverviewTitle,
      builder: (_, _) => const MobileSystemOverviewPage(),
    ),
    _mobileSubpage(
      path: mobileMediaImportPath,
      name: 'mobile-media-import',
      title: (l10n) => l10n.routeMediaImportTitle,
      builder: (_, _) => const MediaImportPage(),
    ),
    _mobileSubpage(
      path: mobileActivityPath,
      name: 'mobile-activity',
      title: (l10n) => l10n.routeTaskCenterTitle,
      glassChrome: true,
      builder: (_, _) => const DesktopActivityPage(),
    ),
    _mobileSubpage(
      path: mobileDownloadTasksPath,
      name: 'mobile-download-tasks',
      title: (l10n) => l10n.routeDownloadTasksTitle,
      glassChrome: true,
      builder: (_, state) => DesktopDownloadTasksPage(
        initialDownloadMovieNumber: routeQueryString(
          state,
          'downloadMovieNumber',
          alias: 'download-movie-number',
        ),
      ),
    ),
    _mobileSubpage(
      path: mobileNotificationsPath,
      name: 'mobile-notifications',
      title: (l10n) => l10n.routeMessagesTitle,
      glassChrome: true,
      builder: (_, _) => const MobileNotificationsPage(),
    ),
    _mobileSubpage(
      path: mobileMediaManagementPath,
      name: 'mobile-media-management',
      title: (l10n) => l10n.routeMediaManagementTitle,
      glassChrome: true,
      builder: (_, _) => const MediaManagementContent(mobile: true),
    ),
    _mobileSubpage(
      path: mobileMovieSubscriptionsPath,
      name: 'mobile-movie-subscriptions',
      title: (l10n) => l10n.routeSubscriptionManagementTitle,
      glassChrome: true,
      builder: (_, _) => const MovieSubscriptionsPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsDownloadersPath,
      name: 'mobile-settings-downloaders',
      title: (l10n) => l10n.configTabDownloadClients,
      builder: (_, _) => const DownloadersPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsIndexersPath,
      name: 'mobile-settings-indexers',
      title: (l10n) => l10n.configTabIndexers,
      builder: (_, _) => const IndexersPage(mobile: true),
    ),
    _mobileSubpage(
      path: mobileSettingsDownloadSelectionPath,
      name: 'mobile-settings-download-selection',
      title: (l10n) => l10n.configTabDownloadSelection,
      autoHideAppBar: false,
      builder: (_, _) => const MobileDownloadSelectionPolicyPage(),
    ),
    _mobileSubpage(
      path: mobileAgentConnectPath,
      name: 'mobile-agent-connect',
      title: (l10n) => l10n.agentConnectTitle,
      builder: (_, _) => const SingleChildScrollView(
        key: Key('agent-connect-page'),
        child: AgentConnectCard(isMobile: true),
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsSystemMaintenancePath,
      name: 'mobile-settings-system-maintenance',
      title: (l10n) => l10n.configTabSystemMaintenance,
      builder: (_, _) => const SystemMaintenanceContent(
        active: true,
        variant: SystemMaintenanceContentVariant.mobile,
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsExternalPlayerPath,
      name: 'mobile-settings-external-player',
      title: (l10n) => l10n.configTabExternalPlayer,
      builder: (_, _) => ListView(
        key: const Key('mobile-external-player-settings'),
        children: const <Widget>[ExternalPlayerSettingsContent()],
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsAppearancePath,
      name: 'mobile-settings-appearance',
      title: (l10n) => l10n.configTabAppearance,
      builder: (_, _) => ListView(
        key: const Key('mobile-appearance-settings'),
        children: const <Widget>[AppearanceSettingsContent()],
      ),
    ),
    _mobileSubpage(
      path: mobileSettingsAccountSecurityPath,
      name: 'mobile-settings-account-security',
      title: (l10n) => l10n.configTabAccountSecurity,
      builder: (_, _) => const AccountSecurityContent(mobile: true),
    ),
    _mobileSubpage(
      path: '$mobileVideosPath/:videoId/thumbnails',
      name: 'mobile-video-thumbnails',
      title: (l10n) => l10n.routeThumbnailsTitle,
      backTarget: mobilePornboxPath,
      glassChrome: true,
      builder: (_, state) => VideoThumbnailContent(
        videoId: int.parse(state.pathParameters['videoId']!),
        mobile: true,
      ),
    ),
    _mobileSubpage(
      path: mobileTagsPath,
      name: 'mobile-tags',
      title: (l10n) => l10n.routeTagsTitle,
      glassChrome: true,
      builder: (_, _) => const TagsPage(mobile: true),
    ),
    _mobileSubpage(
      path: '$mobileTagsPath/:tagId',
      name: 'mobile-tag-movies',
      title: (l10n) => l10n.routeTagsTitle,
      backTarget: mobileTagsPath,
      glassChrome: true,
      builder: (_, state) => TagsPage(
        mobile: true,
        initialTagId: int.parse(state.pathParameters['tagId']!),
      ),
    ),
    _mobileSubpage(
      path: mobileClipCollectionsPath,
      name: 'mobile-clip-collections',
      title: (l10n) => l10n.routeClipCollectionsTitle,
      glassChrome: true,
      builder: (_, _) => const ClipCollectionsContent(mobile: true),
    ),
    _mobileSubpage(
      path: '$mobileClipCollectionsPath/:collectionId',
      name: 'mobile-clip-collection-detail',
      title: (l10n) => l10n.routeCollectionsTitle,
      backTarget: mobileClipCollectionsPath,
      glassChrome: true,
      builder: (_, state) => ClipCollectionDetailContent(
        collectionId: int.parse(state.pathParameters['collectionId']!),
        mobile: true,
      ),
    ),
    _mobileSubpage(
      path: mobileMomentCollectionsPath,
      name: 'mobile-moment-collections',
      title: (l10n) => l10n.routeMomentCollectionsTitle,
      glassChrome: true,
      builder: (_, _) => const MomentCollectionsContent(isMobile: true),
    ),
    _mobileSubpage(
      path: '$mobileMomentCollectionsPath/:collectionId',
      name: 'mobile-moment-collection-detail',
      title: (l10n) => l10n.routeCollectionsTitle,
      backTarget: mobileMomentCollectionsPath,
      glassChrome: true,
      builder: (_, state) => MomentCollectionDetailContent(
        collectionId: int.parse(state.pathParameters['collectionId']!),
        isMobile: true,
      ),
    ),
    _mobileSubpage(
      path: mobileVideoCollectionsPath,
      name: 'mobile-video-collections',
      title: (l10n) => l10n.routeVideoCollectionsTitle,
      backTarget: mobilePornboxPath,
      glassChrome: true,
      builder: (_, _) => const VideoCollectionsContent(mobile: true),
    ),
    _mobileSubpage(
      path: '$mobileVideoCollectionsPath/:collectionId',
      name: 'mobile-video-collection-detail',
      title: (l10n) => l10n.routeCollectionsTitle,
      backTarget: mobileVideoCollectionsPath,
      glassChrome: true,
      builder: (_, state) => VideoCollectionDetailContent(
        collectionId: int.parse(state.pathParameters['collectionId']!),
        mobile: true,
      ),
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
              path: 'discover/follow',
              name: 'mobile-follow',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routeNewActorReleasesTitle,
              glassChrome: true,
              builder: (_, _) => const FollowPage(mobile: true),
            ),
            _mobileSubpage(
              path: 'discover/movies',
              name: 'mobile-discover-movies',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routeRecommendedMoviesTitle,
              glassChrome: true,
              builder: (_, _) => const DiscoveryMoviesContent(mobile: true),
            ),
            _mobileSubpage(
              path: 'discover/moments',
              name: 'mobile-discover-moments',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routeRecommendedMomentsTitle,
              glassChrome: true,
              builder: (_, _) => const DiscoveryMomentsContent(mobile: true),
            ),
            _mobileSubpage(
              path: 'discover/hot-actress-releases',
              name: 'mobile-hot-actress-releases',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routePopularNewReleasesTitle,
              glassChrome: true,
              builder: (_, _) => const HotActressReleasesContent(mobile: true),
            ),
            _mobileSubpage(
              path: 'playlists/:playlistId',
              name: 'mobile-playlist-detail',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routePlaylistDetailsTitle,
              glassChrome: true,
              builder: (_, state) => PlaylistDetailContent(
                playlistId: int.parse(state.pathParameters['playlistId']!),
                mobile: true,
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
            // series/:seriesId 必须排在 :movieNumber 之前
            _mobileSubpage(
              path: 'series/:seriesId',
              name: 'mobile-movie-series',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routeSeriesMoviesTitle,
              backTarget: mobileMoviesPath,
              glassChrome: true,
              builder: (_, state) => SeriesMoviesContent(
                seriesId: int.parse(state.pathParameters['seriesId']!),
                initialSeriesName: routeQueryString(
                  state,
                  'seriesName',
                  alias: 'series-name',
                ),
                mobile: true,
              ),
            ),
            _mobileSubpage(
              path: ':movieNumber',
              name: 'mobile-movie-detail',
              parentNavigatorKey: mobileRootNavigatorKey,
              title: (l10n) => l10n.routeMovieDetailsTitle,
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
              title: (l10n) => l10n.routeActorDetailsTitle,
              backTarget: mobileActorsPath,
              glassChrome: true,
              builder: (_, state) => ActorDetailContent(
                actorId: int.parse(state.pathParameters['actorId']!),
                mobile: true,
              ),
            ),
          ],
        ),
        _mobileBranch(
          navigatorKey: mobileRankingsNavigatorKey,
          path: mobileRankingsPath,
          name: 'mobile-rankings',
          child: const RankingsPage(mobile: true),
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

GoRoute _mobileSubpage({
  required String path,
  required String name,
  required String Function(AppLocalizations l10n) title,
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
      child: _LocalizedMobileSubpageShell(
        title: title,
        defaultLocation: backTarget,
        fallbackPath: AppRouteExtra.fallbackPathOf(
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
  );
}

class _MobileRootShellScope extends ConsumerStatefulWidget {
  const _MobileRootShellScope({
    required this.state,
    required this.navigationShell,
  });

  final GoRouterState state;
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<_MobileRootShellScope> createState() =>
      _MobileRootShellScopeState();
}

class _MobileRootShellScopeState extends ConsumerState<_MobileRootShellScope> {
  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final currentPath = widget.state.uri.path;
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
              builder: (drawerContext, drawerRef, _) => MobileOverviewDrawer(
                hostContext: context,
                sections: mobileDrawerSections(
                  l10n,
                  onClientProxyTap: () =>
                      unawaited(showNetworkProxyDialog(context)),
                ),
                unreadNotificationCount: drawerRef.watch(
                  notificationCenterProvider.select(
                    (value) => value.unreadCount,
                  ),
                ),
                onSelected: (entry) =>
                    AppRouteTarget(entry.path!).push(context),
                onLogout: () => context.logOut(),
                versionFooter: SidebarVersionInfo(
                  onOpenPluginUpdates: () {
                    Navigator.of(drawerContext).pop();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) {
                        MobileRoutes.settingsPlugins().push(context);
                      }
                    });
                  },
                ),
              ),
            )
          : null,
      drawerEnableOpenDragGesture: enableOverviewDrawerDrag,
      drawerScrimColor: context.appColors.modalBarrier,
      background: const AppMobileAmbientBackdrop(child: SizedBox.expand()),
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

class _LocalizedMobileSubpageShell extends StatelessWidget {
  const _LocalizedMobileSubpageShell({
    required this.title,
    required this.defaultLocation,
    required this.fallbackPath,
    required this.currentPath,
    required this.bodyPadding,
    required this.immersive,
    required this.glassChrome,
    required this.autoHideAppBar,
    required this.child,
  });

  final String Function(AppLocalizations l10n) title;
  final String defaultLocation;
  final String? fallbackPath;
  final String currentPath;
  final EdgeInsetsGeometry bodyPadding;
  final bool immersive;
  final bool glassChrome;
  final bool autoHideAppBar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppMobileSubpageShell(
      title: title(AppLocalizations.of(context)),
      defaultLocation: defaultLocation,
      fallbackPath: fallbackPath,
      currentPath: currentPath,
      bodyPadding: bodyPadding,
      immersive: immersive,
      autoHideAppBar: autoHideAppBar,
      glassChrome: glassChrome,
      child: child,
    );
  }
}
