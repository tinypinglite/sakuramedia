import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/app_platform.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_detail_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_merged_play_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_player_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/rated_movies_page.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/series_movies_content.dart';
import 'package:sakuramedia/routes/app_route.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/definitions/query_params.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/domain/movies/player/landscape_player_system_ui.dart';

final AppRouteDefinition desktopMoviesRoute = AppRouteDefinition(
  id: AppRouteId.desktopMovies,
  name: 'desktop-movies',
  platform: AppPlatform.desktop,
  path: desktopMoviesPath,
  scope: AppRouteScope.branchRoot,
  pageBuilder: (context, state) => const MoviesPage(mobile: false),
  title: (l10n, [_]) => l10n.routeMoviesTitle,
  nav: AppNavDestination(
    groupId: 'movies',
    order: 2,
    icon: Icons.movie_creation_outlined,
    description: (l10n) => l10n.routeNavMoviesDescription,
    sectionId: 'browse',
  ),
);

final AppRouteDefinition desktopRatedMoviesRoute = AppRouteDefinition(
  id: AppRouteId.desktopRatedMovies,
  name: 'desktop-rated-movies',
  platform: AppPlatform.desktop,
  path: desktopRatingsPath,
  scope: AppRouteScope.branchRoot,
  pageBuilder: (context, state) => const RatedMoviesPage(mobile: false),
  title: (l10n, [_]) => l10n.routeRatingsTitle,
  nav: AppNavDestination(
    groupId: 'ratings',
    order: 11,
    icon: Icons.star_outline_rounded,
    activeIcon: Icons.star_rounded,
    description: (l10n) => l10n.routeNavRatingsDescription,
    sectionId: 'browse',
  ),
);

final AppRouteDefinition desktopMovieSeriesRoute = AppRouteDefinition(
  id: AppRouteId.desktopMovieSeries,
  name: 'desktop-movie-series',
  platform: AppPlatform.desktop,
  path: '$desktopMovieSeriesPathPrefix/:seriesId',
  scope: AppRouteScope.shellLevel,
  queryParameters: seriesQueryParameters,
  pageBuilder: (context, state) {
    final query = AppQueryValues(seriesQueryParameters, state);
    return SeriesMoviesContent(
      seriesId: int.parse(state.pathParameters['seriesId']!),
      initialSeriesName: query.string('seriesName'),
      mobile: false,
    );
  },
  title: (l10n, [_]) => l10n.routeSeriesMoviesTitle,
  backTarget: (state) => desktopMoviesPath,
);

final AppRouteDefinition desktopMovieDetailRoute = AppRouteDefinition(
  id: AppRouteId.desktopMovieDetail,
  name: 'desktop-movie-detail',
  platform: AppPlatform.desktop,
  path: '$desktopMoviesPath/:movieNumber',
  scope: AppRouteScope.shellLevel,
  layout: AppShellLayout.immersive,
  pageBuilder: (context, state) => MovieDetailPage(
    movieNumber: state.pathParameters['movieNumber']!,
    mobile: false,
  ),
  title: (l10n, [_]) => l10n.routeMovieDetailsTitle,
  backTarget: (state) => desktopMoviesPath,
);

final AppRouteDefinition desktopMoviePlayerRoute = AppRouteDefinition(
  id: AppRouteId.desktopMoviePlayer,
  name: 'desktop-movie-player',
  platform: AppPlatform.desktop,
  path: '$desktopMoviesPath/:movieNumber/player',
  scope: AppRouteScope.outsideShell,
  queryParameters: moviePlaybackQueryParameters,
  pageBuilder: (context, state) {
    final movieNumber = state.pathParameters['movieNumber']!;
    final query = AppQueryValues(moviePlaybackQueryParameters, state);
    return _buildMoviePlayerPage(
      mobile: false,
      movieNumber: movieNumber,
      mergedLibraryId: query.integer('mergedLibraryId'),
      mergedMediaIds: parseMergedMediaIds(query.string('mergedMediaIds')),
      fallbackPath:
          AppRouteExtra.fallbackPathOf(
            state.extra,
            platform: AppPlatform.desktop,
          ) ??
          _desktopMovieDetailLocation(movieNumber),
      initialMediaId: query.integer('mediaId'),
      initialPositionSeconds: query.integer('positionSeconds'),
    );
  },
  title: (l10n, [_]) => l10n.routeMovieDetailsTitle,
);

final AppRouteDefinition mobileMoviesRoute = AppRouteDefinition(
  id: AppRouteId.mobileMovies,
  name: 'mobile-movies',
  platform: AppPlatform.mobile,
  path: mobileMoviesPath,
  scope: AppRouteScope.branchRoot,
  pageBuilder: (context, state) => const MoviesPage(mobile: true),
  title: (l10n, [_]) => l10n.routeMoviesTitle,
  nav: AppNavDestination(
    groupId: 'movies',
    order: 1,
    icon: Icons.movie_outlined,
    activeIcon: Icons.movie,
    description: (l10n) => l10n.routeNavMobileMoviesDescription,
  ),
);

final AppRouteDefinition mobileRatedMoviesRoute = AppRouteDefinition(
  id: AppRouteId.mobileRatedMovies,
  name: 'mobile-rated-movies',
  platform: AppPlatform.mobile,
  path: mobileRatingsPath,
  scope: AppRouteScope.outsideShell,
  transition: AppRouteTransition.cupertino,
  subpageChrome: const AppSubpageChrome(glassChrome: true),
  pageBuilder: (context, state) => const RatedMoviesPage(mobile: true),
  title: (l10n, [_]) => l10n.routeRatingsTitle,
  backTarget: (state) => mobileOverviewPath,
);

final AppRouteDefinition mobileMovieSeriesRoute = AppRouteDefinition(
  id: AppRouteId.mobileMovieSeries,
  name: 'mobile-movie-series',
  platform: AppPlatform.mobile,
  path: '$mobileMovieSeriesPathPrefix/:seriesId',
  scope: AppRouteScope.branchChild,
  parentId: AppRouteId.mobileMovies,
  useRootNavigator: true,
  transition: AppRouteTransition.cupertino,
  subpageChrome: const AppSubpageChrome(glassChrome: true),
  queryParameters: seriesQueryParameters,
  pageBuilder: (context, state) {
    final query = AppQueryValues(seriesQueryParameters, state);
    return SeriesMoviesContent(
      seriesId: int.parse(state.pathParameters['seriesId']!),
      initialSeriesName: query.string('seriesName'),
      mobile: true,
    );
  },
  title: (l10n, [_]) => l10n.routeSeriesMoviesTitle,
  backTarget: (state) => mobileMoviesPath,
);

final AppRouteDefinition mobileMovieDetailRoute = AppRouteDefinition(
  id: AppRouteId.mobileMovieDetail,
  name: 'mobile-movie-detail',
  platform: AppPlatform.mobile,
  path: '$mobileMoviesPath/:movieNumber',
  scope: AppRouteScope.branchChild,
  parentId: AppRouteId.mobileMovies,
  useRootNavigator: true,
  transition: AppRouteTransition.cupertino,
  subpageChrome: const AppSubpageChrome(
    bodyPadding: AppPageInsets.zero,
    immersive: true,
  ),
  pageBuilder: (context, state) => MovieDetailPage(
    movieNumber: state.pathParameters['movieNumber']!,
    mobile: true,
  ),
  title: (l10n, [_]) => l10n.routeMovieDetailsTitle,
  backTarget: (state) => mobileMoviesPath,
);

final AppRouteDefinition mobileMoviePlayerRoute = AppRouteDefinition(
  id: AppRouteId.mobileMoviePlayer,
  name: 'mobile-movie-player',
  platform: AppPlatform.mobile,
  path: '$mobileMoviesPath/:movieNumber/player',
  scope: AppRouteScope.outsideShell,
  transition: AppRouteTransition.cupertino,
  queryParameters: moviePlaybackQueryParameters,
  pageBuilder: (context, state) {
    final movieNumber = state.pathParameters['movieNumber']!;
    final query = AppQueryValues(moviePlaybackQueryParameters, state);
    return MobileLandscapePlayerShell(
      builder: (orientationLock) => _buildMoviePlayerPage(
        mobile: true,
        movieNumber: movieNumber,
        mergedLibraryId: query.integer('mergedLibraryId'),
        mergedMediaIds: parseMergedMediaIds(query.string('mergedMediaIds')),
        fallbackPath: _mobileMovieDetailLocation(movieNumber),
        initialMediaId: query.integer('mediaId'),
        initialPositionSeconds: query.integer('positionSeconds'),
        orientationLock: orientationLock,
      ),
    );
  },
  title: (l10n, [_]) => l10n.routeMovieDetailsTitle,
);

const double _mobilePlayerDividerHandleBuffer = 12;

Widget _buildMoviePlayerPage({
  required bool mobile,
  required String movieNumber,
  required String fallbackPath,
  int? initialMediaId,
  int? mergedLibraryId,
  List<int>? mergedMediaIds,
  int? initialPositionSeconds,
  PlayerOrientationLock? orientationLock,
}) {
  final imageSearchPath = mobile
      ? mobileImageSearchPath
      : desktopImageSearchPath;
  if (mergedLibraryId != null) {
    return MovieMergedPlayContent(
      movieNumber: movieNumber,
      libraryId: mergedLibraryId,
      mediaIds: mergedMediaIds,
      fallbackPath: fallbackPath,
      useTouchOptimizedControls: mobile,
      imageSearchRoutePath: imageSearchPath,
      orientationLock: orientationLock,
    );
  }
  return MoviePlayerContent(
    movieNumber: movieNumber,
    initialMediaId: initialMediaId,
    initialPositionSeconds: initialPositionSeconds,
    fallbackPath: fallbackPath,
    imageSearchRoutePath: imageSearchPath,
    useTouchOptimizedControls: mobile,
    dividerHandleBuffer: mobile ? _mobilePlayerDividerHandleBuffer : 0,
    orientationLock: orientationLock,
  );
}

String _desktopMovieDetailLocation(String movieNumber) {
  return '$desktopMoviesPath/${Uri.encodeComponent(movieNumber)}';
}

String _mobileMovieDetailLocation(String movieNumber) {
  return '$mobileMoviesPath/${Uri.encodeComponent(movieNumber)}';
}
