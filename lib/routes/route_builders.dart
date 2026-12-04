import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/clips/pages/clip_collection_detail_page.dart';
import 'package:sakuramedia/features/clips/pages/clip_collections_page.dart';
import 'package:sakuramedia/features/downloads/pages/download_tasks_page.dart';
import 'package:sakuramedia/features/downloads/pages/movie_subscriptions_page.dart';
import 'package:sakuramedia/features/home/pages/discovery_recommendation_page.dart';
import 'package:sakuramedia/features/home/pages/latest_movies_page.dart';
import 'package:sakuramedia/features/moments/pages/moment_collection_detail_page.dart';
import 'package:sakuramedia/features/moments/pages/moment_collections_page.dart';
import 'package:sakuramedia/features/movies/pages/creator_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/recent_views_page.dart';
import 'package:sakuramedia/features/movies/pages/series_movies_page.dart';
import 'package:sakuramedia/features/movies/pages/tags_page.dart';
import 'package:sakuramedia/features/player/pages/cast_remote_page.dart';
import 'package:sakuramedia/features/player/pages/clip_collection_play_page.dart';
import 'package:sakuramedia/features/player/pages/movie_merged_play_page.dart';
import 'package:sakuramedia/features/player/pages/movie_player_page.dart';
import 'package:sakuramedia/features/player/pages/video_collection_play_page.dart';
import 'package:sakuramedia/features/player/pages/video_player_page.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/pages/system_playlist_page.dart';
import 'package:sakuramedia/features/search/pages/catalog_search_page.dart';
import 'package:sakuramedia/features/search/pages/image_search_page.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/videos/pages/video_collection_detail_page.dart';
import 'package:sakuramedia/features/videos/pages/video_collections_page.dart';
import 'package:sakuramedia/features/videos/pages/video_thumbnail_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';

typedef SharedShellRouteBuilder =
    GoRoute Function({
      required String path,
      required String name,
      required String Function(AppLocalizations l10n, GoRouterState state)
      title,
      required Widget Function(BuildContext context, GoRouterState state)
      builder,
      String? backTarget,
    });

int routePathInt(GoRouterState state, String name) =>
    int.parse(state.pathParameters[name]!);

String? routeFallbackPath(Object? extra, {required AppPlatform platform}) {
  if (extra is! String || extra.isEmpty) {
    return null;
  }
  final prefix = switch (platform) {
    AppPlatform.desktop => '/desktop/',
    AppPlatform.mobile => '/mobile/',
  };
  return extra.startsWith(prefix) ? extra : null;
}

String? routeQueryString(GoRouterState state, String name, {String? alias}) {
  final params = state.uri.queryParameters;
  final canonical = params[name];
  if (canonical != null && canonical.isNotEmpty) return canonical;
  final legacy = alias == null ? null : params[alias];
  return legacy != null && legacy.isNotEmpty ? legacy : null;
}

int? routeQueryInt(
  GoRouterState state,
  String name, {
  String? alias,
  int? defaultValue,
}) {
  final raw = routeQueryString(state, name, alias: alias);
  return (raw == null ? null : int.tryParse(raw)) ?? defaultValue;
}

bool routeQueryBool(
  GoRouterState state,
  String name, {
  String? alias,
  bool defaultValue = false,
}) => switch (routeQueryString(state, name, alias: alias)) {
  'true' => true,
  'false' => false,
  _ => defaultValue,
};

List<int>? parseMergedMediaIds(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final values = <int>[];
  for (final part in raw.split(',')) {
    final value = int.tryParse(part.trim());
    if (value == null || value <= 0) {
      return const <int>[];
    }
    values.add(value);
  }
  if (values.length < 2 || values.toSet().length != values.length) {
    return const <int>[];
  }
  return values;
}

List<GoRoute> buildFullscreenPlayerRoutes({
  required bool mobile,
  required GoRoute Function({
    required String path,
    required String name,
    required Widget Function(BuildContext context, GoRouterState state) builder,
  })
  buildRoute,
}) {
  final prefix = mobile ? 'mobile' : 'desktop';
  final moviesPath = mobile ? mobileMoviesPath : desktopMoviesPath;
  final castRemotePath = mobile ? mobileCastRemotePath : desktopCastRemotePath;
  final videosPath = mobile ? mobileVideosPath : desktopVideosPath;
  final clipCollectionsPath = mobile
      ? mobileClipCollectionsPath
      : desktopClipCollectionsPath;
  final videoCollectionsPath = mobile
      ? mobileVideoCollectionsPath
      : desktopVideoCollectionsPath;

  return <GoRoute>[
    buildRoute(
      path: '$moviesPath/:movieNumber/player',
      name: '$prefix-movie-player',
      builder: (_, state) => _buildMoviePlayerPage(state, mobile: mobile),
    ),
    buildRoute(
      path: castRemotePath,
      name: '$prefix-cast-remote',
      builder: (_, _) => const CastRemotePage(),
    ),
    buildRoute(
      path: '$videosPath/:videoId/player',
      name: '$prefix-video-player',
      builder: (_, state) => VideoPlayerPage(
        videoId: routePathInt(state, 'videoId'),
        initialPositionSeconds: routeQueryInt(
          state,
          'positionSeconds',
          alias: 'position-seconds',
        ),
        fallbackPath: mobile
            ? mobilePornboxPath
            : routeFallbackPath(state.extra, platform: AppPlatform.desktop) ??
                  desktopVideosPath,
        mobile: mobile,
      ),
    ),
    buildRoute(
      path: '$clipCollectionsPath/:collectionId/play',
      name: '$prefix-clip-collection-play',
      builder: (_, state) => ClipCollectionPlayPage(
        collectionId: routePathInt(state, 'collectionId'),
        startIndex: routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!,
        mobile: mobile,
      ),
    ),
    buildRoute(
      path: '$videoCollectionsPath/:collectionId/play',
      name: '$prefix-video-collection-play',
      builder: (_, state) => VideoCollectionPlayPage(
        collectionId: routePathInt(state, 'collectionId'),
        startIndex: routeQueryInt(
          state,
          'startIndex',
          alias: 'start-index',
          defaultValue: 0,
        )!,
        sort: routeQueryString(state, 'sort'),
        mobile: mobile,
      ),
    ),
  ];
}

List<GoRoute> buildSharedSearchRoutes({
  required bool mobile,
  required SharedShellRouteBuilder buildRoute,
}) {
  final prefix = mobile ? 'mobile' : 'desktop';
  final searchPath = mobile ? mobileSearchPath : desktopSearchPath;
  final imageSearchPath = mobile
      ? mobileImageSearchPath
      : desktopImageSearchPath;
  final platform = mobile ? AppPlatform.mobile : AppPlatform.desktop;
  final backTarget = mobile ? null : desktopOverviewPath;
  return <GoRoute>[
    buildRoute(
      path: searchPath,
      name: '$prefix-search-empty',
      title: (l10n, _) => l10n.routeSearchTitle,
      backTarget: backTarget,
      builder: (_, state) => buildCatalogSearchPage(state, mobile: mobile),
    ),
    // 静态路径 /image 必须排在 /:query 之前
    buildRoute(
      path: imageSearchPath,
      name: '$prefix-image-search',
      title: (l10n, _) => l10n.routeImageSearchTitle,
      backTarget: backTarget,
      builder: (_, state) => buildImageSearchPage(state, platform: platform),
    ),
    buildRoute(
      path: '$searchPath/:query',
      name: '$prefix-search',
      title: mobile ? (l10n, _) => l10n.routeSearchTitle : _decodeSearchTitle,
      backTarget: backTarget,
      builder: (_, state) => buildCatalogSearchPage(state, mobile: mobile),
    ),
  ];
}

List<GoRoute> buildSharedDiscoveryRoutes({
  required bool mobile,
  required SharedShellRouteBuilder buildRoute,
}) {
  final prefix = mobile ? 'mobile' : 'desktop';
  final backTarget = mobile ? mobileDiscoverPath : desktopDiscoverPath;
  return <GoRoute>[
    buildRoute(
      path: mobile ? 'follow' : desktopFollowPath,
      name: '$prefix-follow',
      title: (l10n, _) => l10n.routeNewActorReleasesTitle,
      backTarget: backTarget,
      builder: (_, _) => FollowPage(mobile: mobile),
    ),
    buildRoute(
      path: mobile ? 'movies' : desktopDiscoverMoviesPath,
      name: '$prefix-discover-movies',
      title: (l10n, _) => l10n.routeRecommendedMoviesTitle,
      backTarget: backTarget,
      builder: (_, _) => DiscoveryMoviesContent(mobile: mobile),
    ),
    buildRoute(
      path: mobile ? 'moments' : desktopDiscoverMomentsPath,
      name: '$prefix-discover-moments',
      title: (l10n, _) => l10n.routeRecommendedMomentsTitle,
      backTarget: backTarget,
      builder: (_, _) => DiscoveryMomentsContent(mobile: mobile),
    ),
    buildRoute(
      path: mobile ? 'hot-actress-releases' : desktopHotActressReleasesPath,
      name: '$prefix-hot-actress-releases',
      title: (l10n, _) => l10n.routePopularNewReleasesTitle,
      backTarget: backTarget,
      builder: (_, _) => HotActressReleasesContent(mobile: mobile),
    ),
  ];
}

List<GoRoute> buildSharedLibraryRoutes({
  required bool mobile,
  required SharedShellRouteBuilder buildRoute,
}) {
  final prefix = mobile ? 'mobile' : 'desktop';
  final overviewPath = mobile ? mobileOverviewPath : desktopOverviewPath;
  final clipCollectionsPath = mobile
      ? mobileClipCollectionsPath
      : desktopClipCollectionsPath;
  final momentCollectionsPath = mobile
      ? mobileMomentCollectionsPath
      : desktopMomentCollectionsPath;
  final videoCollectionsPath = mobile
      ? mobileVideoCollectionsPath
      : desktopVideoCollectionsPath;
  final videosPath = mobile ? mobileVideosPath : desktopVideosPath;
  final tagsPath = mobile ? mobileTagsPath : desktopTagsPath;

  String collectionDetailTitle(AppLocalizations l10n, GoRouterState _) =>
      mobile ? l10n.routeCollectionsTitle : l10n.routeCollectionDetailsTitle;

  return <GoRoute>[
    buildRoute(
      path: mobile ? mobileLatestMoviesPath : desktopLatestMoviesPath,
      name: '$prefix-latest-movies',
      title: (l10n, _) => l10n.routeLatestAddedTitle,
      backTarget: overviewPath,
      builder: (_, _) => LatestMoviesPage(mobile: mobile),
    ),
    buildRoute(
      path: mobile
          ? mobileRecentlySubscribedMoviesPath
          : desktopRecentlySubscribedMoviesPath,
      name: '$prefix-recently-subscribed-movies',
      title: (l10n, _) => l10n.routeRecentlySubscribedTitle,
      backTarget: overviewPath,
      builder: (_, _) => RecentlySubscribedMoviesPage(mobile: mobile),
    ),
    buildRoute(
      path: mobile ? mobileRecentViewsPath : desktopRecentViewsPath,
      name: '$prefix-recent-views',
      title: (l10n, _) => l10n.routeRecentViewsTitle,
      backTarget: overviewPath,
      builder: (_, _) => RecentViewsPage(mobile: mobile),
    ),
    buildRoute(
      path: mobile ? mobileFavoritesPath : desktopFavoritesPath,
      name: '$prefix-favorites',
      title: (l10n, _) => l10n.routeFavoritesTitle,
      backTarget: overviewPath,
      builder: (_, _) => SystemPlaylistPage(
        kind: PlaylistKind.favorites,
        mobile: mobile,
        fallbackPath: mobile ? null : desktopFavoritesPath,
      ),
    ),
    buildRoute(
      path: mobile ? mobileRecentlyPlayedPath : desktopRecentlyPlayedPath,
      name: '$prefix-recently-played',
      title: (l10n, _) => l10n.routeRecentlyPlayedTitle,
      backTarget: overviewPath,
      builder: (_, _) => SystemPlaylistPage(
        kind: PlaylistKind.recentlyPlayed,
        mobile: mobile,
        fallbackPath: mobile ? null : desktopRecentlyPlayedPath,
      ),
    ),
    buildRoute(
      path: clipCollectionsPath,
      name: '$prefix-clip-collections',
      title: (l10n, _) => l10n.routeClipCollectionsTitle,
      backTarget: mobile ? mobileOverviewPath : desktopClipsPath,
      builder: (_, _) => ClipCollectionsContent(mobile: mobile),
    ),
    buildRoute(
      path: '$clipCollectionsPath/:collectionId',
      name: '$prefix-clip-collection-detail',
      title: collectionDetailTitle,
      backTarget: clipCollectionsPath,
      builder: (_, state) => ClipCollectionDetailContent(
        collectionId: routePathInt(state, 'collectionId'),
        mobile: mobile,
      ),
    ),
    buildRoute(
      path: momentCollectionsPath,
      name: '$prefix-moment-collections',
      title: (l10n, _) => l10n.routeMomentCollectionsTitle,
      backTarget: mobile ? mobileOverviewPath : desktopMomentsPath,
      builder: (_, _) => MomentCollectionsContent(isMobile: mobile),
    ),
    buildRoute(
      path: '$momentCollectionsPath/:collectionId',
      name: '$prefix-moment-collection-detail',
      title: collectionDetailTitle,
      backTarget: momentCollectionsPath,
      builder: (_, state) => MomentCollectionDetailContent(
        collectionId: routePathInt(state, 'collectionId'),
        isMobile: mobile,
      ),
    ),
    buildRoute(
      path: videoCollectionsPath,
      name: '$prefix-video-collections',
      title: (l10n, _) => l10n.routeVideoCollectionsTitle,
      backTarget: mobile ? mobilePornboxPath : desktopVideosPath,
      builder: (_, _) => VideoCollectionsContent(mobile: mobile),
    ),
    buildRoute(
      path: '$videoCollectionsPath/:collectionId',
      name: '$prefix-video-collection-detail',
      title: collectionDetailTitle,
      backTarget: videoCollectionsPath,
      builder: (_, state) => VideoCollectionDetailContent(
        collectionId: routePathInt(state, 'collectionId'),
        mobile: mobile,
      ),
    ),
    buildRoute(
      path: '$videosPath/:videoId/thumbnails',
      name: '$prefix-video-thumbnails',
      title: (l10n, _) => l10n.routeThumbnailsTitle,
      backTarget: mobile ? mobilePornboxPath : desktopVideosPath,
      builder: (_, state) => VideoThumbnailContent(
        videoId: routePathInt(state, 'videoId'),
        mobile: mobile,
      ),
    ),
    buildRoute(
      path: '$tagsPath/:tagId',
      name: '$prefix-tag-movies',
      title: (l10n, _) => l10n.routeTagsTitle,
      backTarget: tagsPath,
      builder: (_, state) =>
          TagsPage(mobile: mobile, initialTagId: routePathInt(state, 'tagId')),
    ),
  ];
}

String _decodeSearchTitle(AppLocalizations l10n, GoRouterState state) {
  final value = state.pathParameters['query'];
  if (value == null || value.isEmpty) {
    return l10n.routeSearchTitle;
  }
  try {
    return Uri.decodeComponent(value);
  } on ArgumentError {
    return value;
  }
}

Widget _buildMoviePlayerPage(GoRouterState state, {required bool mobile}) {
  final movieNumber = state.pathParameters['movieNumber']!;
  final fallbackPath = mobile
      ? AppPaths.movieDetail(movieNumber, mobile: true)
      : routeFallbackPath(state.extra, platform: AppPlatform.desktop) ??
            AppPaths.movieDetail(movieNumber);
  final mergedLibraryId = routeQueryInt(
    state,
    'mergedLibraryId',
    alias: 'merged-library-id',
  );
  if (mergedLibraryId != null) {
    return MovieMergedPlayPage(
      movieNumber: movieNumber,
      libraryId: mergedLibraryId,
      mediaIds: parseMergedMediaIds(
        routeQueryString(state, 'mergedMediaIds', alias: 'merged-media-ids'),
      ),
      fallbackPath: fallbackPath,
      mobile: mobile,
    );
  }
  return MoviePlayerPage(
    movieNumber: movieNumber,
    initialMediaId: routeQueryInt(state, 'mediaId', alias: 'media-id'),
    initialPositionSeconds: routeQueryInt(
      state,
      'positionSeconds',
      alias: 'position-seconds',
    ),
    fallbackPath: fallbackPath,
    mobile: mobile,
  );
}

Widget buildDownloadTasksPage(GoRouterState state) => DesktopDownloadTasksPage(
  initialDownloadMovieNumber: routeQueryString(
    state,
    'downloadMovieNumber',
    alias: 'download-movie-number',
  ),
);

Widget buildCatalogSearchPage(GoRouterState state, {required bool mobile}) =>
    CatalogSearchPage(
      initialQuery: state.pathParameters['query'] ?? '',
      mobile: mobile,
      initialUseOnlineSearch: routeQueryBool(
        state,
        'useOnlineSearch',
        alias: 'use-online-search',
      ),
    );

Widget buildImageSearchPage(
  GoRouterState state, {
  required AppPlatform platform,
}) => ImageSearchDraftPage(
  platform: platform,
  draftId: routeQueryString(state, 'draftId', alias: 'draft-id'),
  fallbackPath: platform == AppPlatform.desktop
      ? routeFallbackPath(state.extra, platform: platform)
      : null,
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
);

Widget buildSeriesMoviesPage(GoRouterState state, {required bool mobile}) =>
    SeriesMoviesContent(
      seriesId: routePathInt(state, 'seriesId'),
      initialSeriesName: routeQueryString(
        state,
        'seriesName',
        alias: 'series-name',
      ),
      mobile: mobile,
    );

Widget buildCreatorMoviesPage(
  GoRouterState state, {
  required CreatorMoviesKind kind,
  required bool mobile,
}) => CreatorMoviesContent(
  kind: kind,
  name: routeQueryString(state, 'name') ?? '',
  mobile: mobile,
);
