import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/pages/download_tasks_page.dart';
import 'package:sakuramedia/features/movies/pages/series_movies_page.dart';
import 'package:sakuramedia/features/player/pages/cast_remote_page.dart';
import 'package:sakuramedia/features/player/pages/clip_collection_play_page.dart';
import 'package:sakuramedia/features/player/pages/movie_merged_play_page.dart';
import 'package:sakuramedia/features/player/pages/movie_player_page.dart';
import 'package:sakuramedia/features/player/pages/video_collection_play_page.dart';
import 'package:sakuramedia/features/player/pages/video_player_page.dart';
import 'package:sakuramedia/features/search/pages/catalog_search_page.dart';
import 'package:sakuramedia/features/search/pages/image_search_page.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_route_target.dart';
import 'package:sakuramedia/routes/app_routes.dart';

int routePathInt(GoRouterState state, String name) =>
    int.parse(state.pathParameters[name]!);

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
            : AppRouteExtra.fallbackPathOf(
                    state.extra,
                    platform: AppPlatform.desktop,
                  ) ??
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

Widget _buildMoviePlayerPage(GoRouterState state, {required bool mobile}) {
  final movieNumber = state.pathParameters['movieNumber']!;
  final fallbackPath = mobile
      ? MobileRoutes.movieDetail(movieNumber: movieNumber).path
      : AppRouteExtra.fallbackPathOf(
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
      ? AppRouteExtra.fallbackPathOf(state.extra, platform: platform)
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
