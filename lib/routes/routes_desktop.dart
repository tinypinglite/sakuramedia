import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/features/activity/presentation/pages/desktop/activity_page.dart';
import 'package:sakuramedia/features/activity/presentation/pages/desktop/notifications_page.dart';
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
import 'package:sakuramedia/features/clips/presentation/pages/shared/clips_overview_content.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/desktop/configuration_page.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/configuration_tab_request_provider.dart';
import 'package:sakuramedia/features/discovery/presentation/pages/shared/discovery_overview_content.dart';
import 'package:sakuramedia/features/discovery/presentation/pages/shared/discovery_recommendation_content.dart';
import 'package:sakuramedia/features/downloads/presentation/pages/desktop/download_tasks_page.dart';
import 'package:sakuramedia/features/image_search/presentation/image_search_filter_state.dart';
import 'package:sakuramedia/features/image_search/presentation/pages/shared/image_search_draft_page.dart';
import 'package:sakuramedia/features/image_search/presentation/providers/image_search_state.dart';
import 'package:sakuramedia/features/media/presentation/pages/shared/media_management_content.dart';
import 'package:sakuramedia/features/media_import/presentation/pages/shared/media_import_page.dart';
import 'package:sakuramedia/features/moment_collections/presentation/pages/shared/moment_collection_detail_content.dart';
import 'package:sakuramedia/features/moment_collections/presentation/pages/shared/moment_collections_content.dart';
import 'package:sakuramedia/features/moments/presentation/pages/shared/moments_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_merged_play_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_player_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/rated_movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/series_movies_content.dart';
import 'package:sakuramedia/features/overview/presentation/pages/desktop/overview_page.dart';
import 'package:sakuramedia/features/overview/presentation/pages/shared/latest_movies_page.dart';
import 'package:sakuramedia/features/overview/presentation/pages/shared/recently_subscribed_movies_page.dart';
import 'package:sakuramedia/features/playlists/data/dto/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/presentation/pages/desktop/playlists_page.dart';
import 'package:sakuramedia/features/playlists/presentation/pages/shared/playlist_detail_content.dart';
import 'package:sakuramedia/features/playlists/presentation/pages/shared/system_playlist_page.dart';
import 'package:sakuramedia/features/rankings/presentation/pages/shared/rankings_page.dart';
import 'package:sakuramedia/features/recent_views/presentation/pages/shared/recent_views_page.dart';
import 'package:sakuramedia/features/search/presentation/catalog_search_page.dart';
import 'package:sakuramedia/features/search/presentation/widgets/top_bar_search_actions.dart';
import 'package:sakuramedia/features/subscriptions/presentation/pages/shared/follow_page.dart';
import 'package:sakuramedia/features/subscriptions/presentation/pages/shared/movie_subscriptions_page.dart';
import 'package:sakuramedia/features/system_diagnostics/presentation/pages/desktop/system_diagnostics_page.dart';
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
import 'package:sakuramedia/routes/desktop_branch_cache.dart';
import 'package:sakuramedia/widgets/domain/updates/sidebar_version_info.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_desktop_shell.dart';
import 'package:sakuramedia/widgets/shell/desktop/desktop_chrome_policy.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';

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
  final fallbackPath = AppRouteExtra.fallbackPathOf(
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
  final browse = l10n.routeNavBrowseSectionLabel;
  final manage = l10n.routeNavManageSectionLabel;
  return <AppNavItem>[
    AppNavItem(
      name: 'overview',
      label: l10n.routeOverviewTitle,
      path: desktopOverviewPath,
      icon: Icons.space_dashboard_outlined,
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
      name: 'moments',
      label: l10n.routeMomentsTitle,
      path: desktopMomentsPath,
      icon: Icons.auto_awesome_motion_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'clips',
      label: l10n.routeClipsTitle,
      path: desktopClipsPath,
      icon: Icons.content_cut_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'playlists',
      label: l10n.routePlaylistsTitle,
      path: desktopPlaylistsPath,
      icon: Icons.playlist_play_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'favorites',
      label: l10n.routeFavoritesTitle,
      path: desktopFavoritesPath,
      icon: Icons.favorite_border_rounded,
      sectionLabel: browse,
      pushMode: true,
    ),
    AppNavItem(
      name: 'recently-played',
      label: l10n.routeRecentlyPlayedTitle,
      path: desktopRecentlyPlayedPath,
      icon: Icons.play_circle_outline_rounded,
      sectionLabel: browse,
      pushMode: true,
    ),
    AppNavItem(
      name: 'recent-views',
      label: l10n.routeRecentViewsTitle,
      path: desktopRecentViewsPath,
      icon: Icons.visibility_outlined,
      sectionLabel: browse,
      pushMode: true,
    ),
    AppNavItem(
      name: 'ratings',
      label: l10n.routeRatingsTitle,
      path: desktopRatingsPath,
      icon: Icons.star_outline_rounded,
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
      name: 'rankings',
      label: l10n.routeRankingsTitle,
      path: desktopRankingsPath,
      icon: Icons.local_fire_department_outlined,
      sectionLabel: browse,
    ),
    AppNavItem(
      name: 'media',
      label: l10n.routeMediaManagementTitle,
      path: desktopMediaPath,
      icon: Icons.video_settings_outlined,
      sectionLabel: manage,
    ),
    AppNavItem(
      name: 'media-import',
      label: l10n.routeMediaImportTitle,
      path: desktopMediaImportPath,
      icon: Icons.drive_folder_upload_outlined,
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
      name: 'activity',
      label: l10n.routeTaskCenterTitle,
      path: desktopActivityPath,
      icon: Icons.bolt_outlined,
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
      name: 'notifications',
      label: l10n.routeNotificationsTitle,
      path: desktopNotificationsPath,
      icon: Icons.notifications_none_outlined,
      sectionLabel: manage,
      badge: AppDrawerBadge.notifications,
    ),
    AppNavItem(
      name: 'agent-connect',
      label: l10n.agentConnectTitle,
      path: desktopAgentConnectPath,
      icon: Icons.smart_toy_outlined,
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
    _desktopRoute(
      path: '$desktopMoviesPath/:movieNumber/player',
      name: 'desktop-movie-player',
      builder: (_, state) {
        final movieNumber = state.pathParameters['movieNumber']!;
        final fallbackPath =
            AppRouteExtra.fallbackPathOf(
              state.extra,
              platform: AppPlatform.desktop,
            ) ??
            DesktopRoutes.movieDetail(movieNumber: movieNumber).path;
        final mergedLibraryId = routeQueryInt(
          state,
          'mergedLibraryId',
          alias: 'merged-library-id',
        );
        if (mergedLibraryId != null) {
          return MovieMergedPlayContent(
            movieNumber: movieNumber,
            libraryId: mergedLibraryId,
            mediaIds: parseMergedMediaIds(
              routeQueryString(
                state,
                'mergedMediaIds',
                alias: 'merged-media-ids',
              ),
            ),
            fallbackPath: fallbackPath,
            useTouchOptimizedControls: false,
            imageSearchRoutePath: desktopImageSearchPath,
          );
        }
        return MoviePlayerContent(
          movieNumber: movieNumber,
          initialMediaId: routeQueryInt(state, 'mediaId', alias: 'media-id'),
          initialPositionSeconds: routeQueryInt(
            state,
            'positionSeconds',
            alias: 'position-seconds',
          ),
          fallbackPath: fallbackPath,
          imageSearchRoutePath: desktopImageSearchPath,
          useTouchOptimizedControls: false,
          dividerHandleBuffer: 0,
        );
      },
    ),
    _desktopRoute(
      path: desktopCastRemotePath,
      name: 'desktop-cast-remote',
      builder: (_, _) => const CastRemotePage(),
    ),
    _desktopRoute(
      path: '$desktopVideosPath/:videoId/player',
      name: 'desktop-video-player',
      builder: (_, state) => VideoPlayerContent(
        videoId: int.parse(state.pathParameters['videoId']!),
        initialPositionSeconds: routeQueryInt(
          state,
          'positionSeconds',
          alias: 'position-seconds',
        ),
        fallbackPath:
            AppRouteExtra.fallbackPathOf(
              state.extra,
              platform: AppPlatform.desktop,
            ) ??
            desktopVideosPath,
      ),
    ),
    _desktopRoute(
      path: '$desktopClipCollectionsPath/:collectionId/play',
      name: 'desktop-clip-collection-play',
      builder: (_, state) => ClipCollectionPlayContent(
        collectionId: int.parse(state.pathParameters['collectionId']!),
        startIndex: routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!,
      ),
    ),
    _desktopRoute(
      path: '$desktopVideoCollectionsPath/:collectionId/play',
      name: 'desktop-video-collection-play',
      builder: (_, state) => VideoCollectionPlayContent(
        collectionId: int.parse(state.pathParameters['collectionId']!),
        startIndex: routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!,
        sort: routeQueryString(state, 'sort'),
      ),
    ),

    // 桌面主壳：19 个常驻保活分支 + 25 个壳内详情/子页
    ShellRoute(
      navigatorKey: desktopShellNavigatorKey,
      builder: (context, state, navigator) =>
          _DesktopShellScope(state: state, child: navigator),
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
              title: (l10n, _) => l10n.routeOverviewTitle,
              builder: (_, _) => const DesktopOverviewPage(),
            ),
            _desktopBranch(
              path: desktopDiscoverPath,
              name: 'desktop-discover',
              title: (l10n, _) => l10n.routeDiscoverTitle,
              builder: (_, _) => const DiscoveryOverviewContent(
                mobile: false,
                previewSize: 12,
              ),
            ),
            _desktopBranch(
              path: desktopMoviesPath,
              name: 'desktop-movies',
              title: (l10n, _) => l10n.routeMoviesTitle,
              builder: (_, _) => const MoviesPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopActorsPath,
              name: 'desktop-actors',
              title: (l10n, _) => l10n.routeActorsTitle,
              builder: (_, _) => const ActorsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopTagsPath,
              name: 'desktop-tags',
              title: (l10n, _) => l10n.routeTagsTitle,
              showTopBar: false,
              builder: (_, _) => const TagsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopMomentsPath,
              name: 'desktop-moments',
              title: (l10n, _) => l10n.routeMomentsTitle,
              builder: (_, _) => const MomentsContent(mobile: false),
            ),
            _desktopBranch(
              path: desktopPlaylistsPath,
              name: 'desktop-playlists',
              title: (l10n, _) => l10n.routePlaylistsTitle,
              builder: (_, _) => const DesktopPlaylistsPage(),
            ),
            _desktopBranch(
              path: desktopRatingsPath,
              name: 'desktop-rated-movies',
              title: (l10n, _) => l10n.routeRatingsTitle,
              builder: (_, _) => const RatedMoviesPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopClipsPath,
              name: 'desktop-clips',
              title: (l10n, _) => l10n.routeClipsTitle,
              builder: (_, _) => const ClipsOverviewContent(mobile: false),
            ),
            _desktopBranch(
              path: desktopVideosPath,
              name: 'desktop-videos',
              title: (l10n, _) => l10n.routeVideosTitle,
              builder: (_, _) => const VideoListPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopRankingsPath,
              name: 'desktop-rankings',
              title: (l10n, _) => l10n.routeRankingsTitle,
              builder: (_, _) => const RankingsPage(mobile: false),
            ),
            _desktopBranch(
              path: desktopActivityPath,
              name: 'desktop-activity',
              title: (l10n, _) => l10n.routeTaskCenterTitle,
              builder: (_, _) => const DesktopActivityPage(),
            ),
            _desktopBranch(
              path: desktopDownloadTasksPath,
              name: 'desktop-download-tasks',
              title: (l10n, _) => l10n.routeDownloadTasksTitle,
              builder: (_, state) => DesktopDownloadTasksPage(
                initialDownloadMovieNumber: routeQueryString(
                  state,
                  'downloadMovieNumber',
                  alias: 'download-movie-number',
                ),
              ),
            ),
            _desktopBranch(
              path: desktopMediaPath,
              name: 'desktop-media',
              title: (l10n, _) => l10n.routeMediaManagementTitle,
              builder: (_, _) => const MediaManagementContent(mobile: false),
            ),
            _desktopBranch(
              path: desktopNotificationsPath,
              name: 'desktop-notifications',
              title: (l10n, _) => l10n.routeNotificationsTitle,
              builder: (_, _) => const DesktopNotificationsPage(),
            ),
            _desktopBranch(
              path: desktopAgentConnectPath,
              name: 'desktop-agent-connect',
              title: (l10n, _) => l10n.agentConnectTitle,
              builder: (_, _) => const SingleChildScrollView(
                key: Key('agent-connect-page'),
                child: AgentConnectCard(isMobile: false),
              ),
            ),
            _desktopBranch(
              path: desktopConfigurationPath,
              name: 'desktop-configuration',
              title: (l10n, _) => l10n.routeConfigurationTitle,
              builder: (_, _) => const DesktopConfigurationPage(),
            ),
            _desktopBranch(
              path: desktopMediaImportPath,
              name: 'desktop-media-import',
              title: (l10n, _) => l10n.routeMediaImportTitle,
              builder: (_, _) => const MediaImportPage(),
            ),
            _desktopBranch(
              path: desktopMovieSubscriptionsPath,
              name: 'desktop-movie-subscriptions',
              title: (l10n, _) => l10n.routeSubscriptionManagementTitle,
              builder: (_, _) => const MovieSubscriptionsPage(mobile: false),
            ),
          ],
          navigatorContainerBuilder: (context, navigationShell, children) =>
              DesktopBranchCache(
                currentIndex: navigationShell.currentIndex,
                children: children,
              ),
          builder: (context, state, navigationShell) => navigationShell,
          pageBuilder: (context, state, navigationShell) =>
              NoTransitionPage<void>(
                key: state.pageKey,
                name: state.name ?? state.path,
                child: navigationShell,
              ),
        ),

        // 壳内详情/二级页
        _desktopShellRoute(
          path: desktopDiscoverMoviesPath,
          name: 'desktop-discover-movies',
          title: (l10n, _) => l10n.routeRecommendedMoviesTitle,
          backTarget: desktopDiscoverPath,
          builder: (_, _) => const DiscoveryMoviesContent(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopDiscoverMomentsPath,
          name: 'desktop-discover-moments',
          title: (l10n, _) => l10n.routeRecommendedMomentsTitle,
          backTarget: desktopDiscoverPath,
          builder: (_, _) => const DiscoveryMomentsContent(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopHotActressReleasesPath,
          name: 'desktop-hot-actress-releases',
          title: (l10n, _) => l10n.routePopularNewReleasesTitle,
          backTarget: desktopDiscoverPath,
          builder: (_, _) => const HotActressReleasesContent(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopFollowPath,
          name: 'desktop-follow',
          title: (l10n, _) => l10n.routeNewActorReleasesTitle,
          backTarget: desktopDiscoverPath,
          builder: (_, _) => const FollowPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopLatestMoviesPath,
          name: 'desktop-latest-movies',
          title: (l10n, _) => l10n.routeLatestAddedTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const LatestMoviesPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopRecentlySubscribedMoviesPath,
          name: 'desktop-recently-subscribed-movies',
          title: (l10n, _) => l10n.routeRecentlySubscribedTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const RecentlySubscribedMoviesPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopRecentViewsPath,
          name: 'desktop-recent-views',
          title: (l10n, _) => l10n.routeRecentViewsTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const RecentViewsPage(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopFavoritesPath,
          name: 'desktop-favorites',
          title: (l10n, _) => l10n.routeFavoritesTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const SystemPlaylistPage(
            kind: PlaylistKind.favorites,
            mobile: false,
            fallbackPath: desktopFavoritesPath,
          ),
        ),
        _desktopShellRoute(
          path: desktopRecentlyPlayedPath,
          name: 'desktop-recently-played',
          title: (l10n, _) => l10n.routeRecentlyPlayedTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const SystemPlaylistPage(
            kind: PlaylistKind.recentlyPlayed,
            mobile: false,
            fallbackPath: desktopRecentlyPlayedPath,
          ),
        ),
        _desktopShellRoute(
          path: desktopVideoCollectionsPath,
          name: 'desktop-video-collections',
          title: (l10n, _) => l10n.routeVideoCollectionsTitle,
          backTarget: desktopVideosPath,
          builder: (_, _) => const VideoCollectionsContent(mobile: false),
        ),
        _desktopShellRoute(
          path: desktopSystemDiagnosticsPath,
          name: 'desktop-system-diagnostics',
          title: (l10n, _) => l10n.systemDiagnosticsComponentTitle,
          backTarget: desktopOverviewPath,
          builder: (_, _) => const DesktopSystemDiagnosticsPage(),
        ),
        _desktopShellRoute(
          path: desktopSearchPath,
          name: 'desktop-search-empty',
          title: (l10n, _) => l10n.routeSearchTitle,
          backTarget: desktopOverviewPath,
          builder: (_, state) => CatalogSearchPage(
            initialQuery: '',
            mobile: false,
            initialUseOnlineSearch: routeQueryBool(
              state,
              'useOnlineSearch',
              alias: 'use-online-search',
            ),
          ),
        ),
        // 静态路径 /image 必须排在 /:query 之前
        _desktopShellRoute(
          path: desktopImageSearchPath,
          name: 'desktop-image-search',
          title: (l10n, _) => l10n.routeImageSearchTitle,
          backTarget: desktopOverviewPath,
          builder: (_, state) => ImageSearchDraftPage(
            platform: AppPlatform.desktop,
            draftId: routeQueryString(state, 'draftId', alias: 'draft-id'),
            fallbackPath: AppRouteExtra.fallbackPathOf(
              state.extra,
              platform: AppPlatform.desktop,
            ),
            currentMovieNumber: routeQueryString(
              state,
              'currentMovieNumber',
              alias: 'current-movie-number',
            ),
            initialCurrentMovieScope:
                ImageSearchCurrentMovieScope.values
                    .asNameMap()[routeQueryString(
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
        _desktopShellRoute(
          path: '$desktopSearchPath/:query',
          name: 'desktop-search',
          title: (l10n, state) {
            final value = state.pathParameters['query'];
            if (value == null || value.isEmpty) {
              return l10n.routeSearchTitle;
            }
            try {
              return Uri.decodeComponent(value);
            } on ArgumentError {
              return value;
            }
          },
          backTarget: desktopOverviewPath,
          builder: (_, state) => CatalogSearchPage(
            initialQuery: state.pathParameters['query']!,
            mobile: false,
            initialUseOnlineSearch: routeQueryBool(
              state,
              'useOnlineSearch',
              alias: 'use-online-search',
            ),
          ),
        ),
        // /series/:seriesId 必须排在 /:movieNumber 之前
        _desktopShellRoute(
          path: '$desktopMovieSeriesPathPrefix/:seriesId',
          name: 'desktop-movie-series',
          title: (l10n, _) => l10n.routeSeriesMoviesTitle,
          backTarget: desktopMoviesPath,
          builder: (_, state) => SeriesMoviesContent(
            seriesId: int.parse(state.pathParameters['seriesId']!),
            initialSeriesName: routeQueryString(
              state,
              'seriesName',
              alias: 'series-name',
            ),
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
            playlistId: int.parse(state.pathParameters['playlistId']!),
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: desktopClipCollectionsPath,
          name: 'desktop-clip-collections',
          title: (l10n, _) => l10n.routeClipCollectionsTitle,
          backTarget: desktopClipsPath,
          builder: (_, _) => const ClipCollectionsContent(mobile: false),
        ),
        _desktopShellRoute(
          path: '$desktopClipCollectionsPath/:collectionId',
          name: 'desktop-clip-collection-detail',
          title: (l10n, _) => l10n.routeCollectionDetailsTitle,
          backTarget: desktopClipCollectionsPath,
          builder: (_, state) => ClipCollectionDetailContent(
            collectionId: int.parse(state.pathParameters['collectionId']!),
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: desktopMomentCollectionsPath,
          name: 'desktop-moment-collections',
          title: (l10n, _) => l10n.routeMomentCollectionsTitle,
          backTarget: desktopMomentsPath,
          builder: (_, _) => const MomentCollectionsContent(isMobile: false),
        ),
        _desktopShellRoute(
          path: '$desktopMomentCollectionsPath/:collectionId',
          name: 'desktop-moment-collection-detail',
          title: (l10n, _) => l10n.routeCollectionDetailsTitle,
          backTarget: desktopMomentCollectionsPath,
          builder: (_, state) => MomentCollectionDetailContent(
            collectionId: int.parse(state.pathParameters['collectionId']!),
            isMobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopActorsPath/:actorId',
          name: 'desktop-actor-detail',
          title: (l10n, _) => l10n.routeActorDetailsTitle,
          backTarget: desktopActorsPath,
          builder: (_, state) => ActorDetailContent(
            actorId: int.parse(state.pathParameters['actorId']!),
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopTagsPath/:tagId',
          name: 'desktop-tag-movies',
          title: (l10n, _) => l10n.routeTagsTitle,
          backTarget: desktopTagsPath,
          builder: (_, state) => TagsPage(
            mobile: false,
            initialTagId: int.parse(state.pathParameters['tagId']!),
          ),
        ),
        _desktopShellRoute(
          path: '$desktopVideoCollectionsPath/:collectionId',
          name: 'desktop-video-collection-detail',
          title: (l10n, _) => l10n.routeCollectionDetailsTitle,
          backTarget: desktopVideoCollectionsPath,
          builder: (_, state) => VideoCollectionDetailContent(
            collectionId: int.parse(state.pathParameters['collectionId']!),
            mobile: false,
          ),
        ),
        _desktopShellRoute(
          path: '$desktopVideosPath/:videoId/thumbnails',
          name: 'desktop-video-thumbnails',
          title: (l10n, _) => l10n.routeThumbnailsTitle,
          backTarget: desktopVideosPath,
          builder: (_, state) => VideoThumbnailContent(
            videoId: int.parse(state.pathParameters['videoId']!),
            mobile: false,
          ),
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
  required String Function(AppLocalizations l10n, GoRouterState state) title,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  bool showTopBar = true,
}) {
  return StatefulShellBranch(
    routes: <RouteBase>[
      _desktopShellRoute(
        path: path,
        name: name,
        title: title,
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
    final chrome =
        state.topRoute?.metadata?[_desktopChromeKey] as _DesktopRouteChrome?;
    final layout = chrome?.layout ?? AppShellLayout.standard;
    final currentPath = state.uri.path;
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
      topBarActions: TopBarSearchActions(
        currentPath: currentPath,
        glass: topBarGlass,
      ),
      unreadNotificationCount: unreadNotificationCount,
      onLogout: () => context.logOut(),
      versionFooter: SidebarVersionInfo(
        onOpenPluginUpdates: () {
          ref
              .read(configurationTabRequestProvider.notifier)
              .request('configuration-tab-plugins');
          DesktopRoutes.configuration().go(context);
        },
      ),
      child: child,
    );
  }
}
