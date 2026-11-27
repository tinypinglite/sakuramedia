import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_route_target.dart';

abstract final class DesktopRoutes {
  static AppRouteTarget login() => const AppRouteTarget(loginPath);

  static AppRouteTarget overview() => const AppRouteTarget(desktopOverviewPath);

  static AppRouteTarget discover() => const AppRouteTarget(desktopDiscoverPath);

  static AppRouteTarget movies() => const AppRouteTarget(desktopMoviesPath);

  static AppRouteTarget actors() => const AppRouteTarget(desktopActorsPath);

  static AppRouteTarget tags() => const AppRouteTarget(desktopTagsPath);

  static AppRouteTarget moments() => const AppRouteTarget(desktopMomentsPath);

  static AppRouteTarget playlists() =>
      const AppRouteTarget(desktopPlaylistsPath);

  static AppRouteTarget favorites() =>
      const AppRouteTarget(desktopFavoritesPath);

  static AppRouteTarget recentlyPlayed() =>
      const AppRouteTarget(desktopRecentlyPlayedPath);

  static AppRouteTarget recentViews() =>
      const AppRouteTarget(desktopRecentViewsPath);

  static AppRouteTarget ratedMovies() =>
      const AppRouteTarget(desktopRatingsPath);

  static AppRouteTarget clips() => const AppRouteTarget(desktopClipsPath);

  static AppRouteTarget videos() => const AppRouteTarget(desktopVideosPath);

  static AppRouteTarget rankings() => const AppRouteTarget(desktopRankingsPath);

  static AppRouteTarget activity() => const AppRouteTarget(desktopActivityPath);

  static AppRouteTarget downloadTasks({String? movieNumber}) => AppRouteTarget(
    buildRouteLocation(desktopDownloadTasksPath, {
      'downloadMovieNumber': movieNumber,
    }),
  );

  static AppRouteTarget media() => const AppRouteTarget(desktopMediaPath);

  static AppRouteTarget notifications() =>
      const AppRouteTarget(desktopNotificationsPath);

  static AppRouteTarget agentConnect() =>
      const AppRouteTarget(desktopAgentConnectPath);

  static AppRouteTarget configuration() =>
      const AppRouteTarget(desktopConfigurationPath);

  static AppRouteTarget mediaImport() =>
      const AppRouteTarget(desktopMediaImportPath);

  static AppRouteTarget movieSubscriptions() =>
      const AppRouteTarget(desktopMovieSubscriptionsPath);

  static AppRouteTarget discoverMovies() =>
      const AppRouteTarget(desktopDiscoverMoviesPath);

  static AppRouteTarget discoverMoments() =>
      const AppRouteTarget(desktopDiscoverMomentsPath);

  static AppRouteTarget hotActressReleases() =>
      const AppRouteTarget(desktopHotActressReleasesPath);

  static AppRouteTarget follow() => const AppRouteTarget(desktopFollowPath);

  static AppRouteTarget latestMovies() =>
      const AppRouteTarget(desktopLatestMoviesPath);

  static AppRouteTarget recentlySubscribedMovies() =>
      const AppRouteTarget(desktopRecentlySubscribedMoviesPath);

  static AppRouteTarget videoCollections() =>
      const AppRouteTarget(desktopVideoCollectionsPath);

  static AppRouteTarget systemDiagnostics() =>
      const AppRouteTarget(desktopSystemDiagnosticsPath);

  static AppRouteTarget search({
    String query = '',
    bool useOnlineSearch = false,
    String? fallbackPath,
  }) => _searchTarget(
    desktopSearchPath,
    query: query,
    useOnlineSearch: useOnlineSearch,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget imageSearch({
    String? draftId,
    String? currentMovieNumber,
    String currentMovieScope = 'all',
    String mode = 'image',
    String? fallbackPath,
  }) => _imageSearchTarget(
    desktopImageSearchPath,
    draftId: draftId,
    currentMovieNumber: currentMovieNumber,
    currentMovieScope: currentMovieScope,
    mode: mode,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget movieSeries({
    required int seriesId,
    String? seriesName,
    String? fallbackPath,
  }) => _movieSeriesTarget(
    desktopMovieSeriesPathPrefix,
    seriesId: seriesId,
    seriesName: seriesName,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget movieDetail({
    required String movieNumber,
    String? fallbackPath,
  }) => AppRouteTarget(
    '$desktopMoviesPath/${Uri.encodeComponent(movieNumber)}',
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget moviePlayer({
    required String movieNumber,
    int? mediaId,
    int? mergedLibraryId,
    List<int>? mergedMediaIds,
    int? positionSeconds,
    String? fallbackPath,
  }) => _moviePlayerTarget(
    desktopMoviesPath,
    movieNumber: movieNumber,
    mediaId: mediaId,
    mergedLibraryId: mergedLibraryId,
    mergedMediaIds: mergedMediaIds,
    positionSeconds: positionSeconds,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget playlistDetail({
    required int playlistId,
    String? fallbackPath,
  }) => AppRouteTarget(
    '$desktopPlaylistsPath/$playlistId',
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget clipCollections() =>
      const AppRouteTarget(desktopClipCollectionsPath);

  static AppRouteTarget clipCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$desktopClipCollectionsPath/$collectionId');

  static AppRouteTarget clipCollectionPlay({
    required int collectionId,
    int startIndex = 0,
  }) => AppRouteTarget(
    buildRouteLocation('$desktopClipCollectionsPath/$collectionId/play', {
      'startIndex': startIndex == 0 ? null : '$startIndex',
    }),
  );

  static AppRouteTarget momentCollections() =>
      const AppRouteTarget(desktopMomentCollectionsPath);

  static AppRouteTarget momentCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$desktopMomentCollectionsPath/$collectionId');

  static AppRouteTarget actorDetail({
    required int actorId,
    String? fallbackPath,
  }) =>
      AppRouteTarget('$desktopActorsPath/$actorId', fallbackPath: fallbackPath);

  static AppRouteTarget tagMovies({required int tagId}) =>
      AppRouteTarget('$desktopTagsPath/$tagId');

  static AppRouteTarget videoCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$desktopVideoCollectionsPath/$collectionId');

  static AppRouteTarget videoCollectionPlay({
    required int collectionId,
    int startIndex = 0,
    String? sort,
  }) => AppRouteTarget(
    buildRouteLocation('$desktopVideoCollectionsPath/$collectionId/play', {
      'startIndex': startIndex == 0 ? null : '$startIndex',
      'sort': sort,
    }),
  );

  static AppRouteTarget videoThumbnail({required int videoId}) =>
      AppRouteTarget('$desktopVideosPath/$videoId/thumbnails');

  static AppRouteTarget videoPlayer({
    required int videoId,
    int? positionSeconds,
    String? fallbackPath,
  }) => AppRouteTarget(
    buildRouteLocation('$desktopVideosPath/$videoId/player', {
      'positionSeconds': positionSeconds?.toString(),
    }),
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget castRemote() =>
      const AppRouteTarget(desktopCastRemotePath);
}

abstract final class MobileRoutes {
  static AppRouteTarget login() => const AppRouteTarget(loginPath);

  static AppRouteTarget overview() => const AppRouteTarget(mobileOverviewPath);

  static AppRouteTarget movies() => const AppRouteTarget(mobileMoviesPath);

  static AppRouteTarget actors() => const AppRouteTarget(mobileActorsPath);

  static AppRouteTarget rankings() => const AppRouteTarget(mobileRankingsPath);

  static AppRouteTarget pornbox() => const AppRouteTarget(mobilePornboxPath);

  static AppRouteTarget search({
    String query = '',
    bool useOnlineSearch = false,
    String? fallbackPath,
  }) => _searchTarget(
    mobileSearchPath,
    query: query,
    useOnlineSearch: useOnlineSearch,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget imageSearch({
    String? draftId,
    String? currentMovieNumber,
    String currentMovieScope = 'all',
    String mode = 'image',
    String? fallbackPath,
  }) => _imageSearchTarget(
    mobileImageSearchPath,
    draftId: draftId,
    currentMovieNumber: currentMovieNumber,
    currentMovieScope: currentMovieScope,
    mode: mode,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget settingsMediaLibraries() =>
      const AppRouteTarget(mobileSettingsMediaLibrariesPath);

  static AppRouteTarget settingsMediaTags() =>
      const AppRouteTarget(mobileSettingsMediaTagsPath);

  static AppRouteTarget settingsMetadataSources() =>
      const AppRouteTarget(mobileSettingsMetadataSourcesPath);

  static AppRouteTarget settingsPlugins() =>
      const AppRouteTarget(mobileSettingsPluginsPath);

  static AppRouteTarget settingsPluginMarket() =>
      const AppRouteTarget(mobileSettingsPluginMarketPath);

  static AppRouteTarget latestMovies() =>
      const AppRouteTarget(mobileLatestMoviesPath);

  static AppRouteTarget recentlySubscribedMovies() =>
      const AppRouteTarget(mobileRecentlySubscribedMoviesPath);

  static AppRouteTarget recentViews() =>
      const AppRouteTarget(mobileRecentViewsPath);

  static AppRouteTarget favorites() =>
      const AppRouteTarget(mobileFavoritesPath);

  static AppRouteTarget recentlyPlayed() =>
      const AppRouteTarget(mobileRecentlyPlayedPath);

  static AppRouteTarget ratedMovies() =>
      const AppRouteTarget(mobileRatingsPath);

  static AppRouteTarget systemOverview() =>
      const AppRouteTarget(mobileSystemOverviewPath);

  static AppRouteTarget mediaImport() =>
      const AppRouteTarget(mobileMediaImportPath);

  static AppRouteTarget activity() => const AppRouteTarget(mobileActivityPath);

  static AppRouteTarget downloadTasks({String? movieNumber}) => AppRouteTarget(
    buildRouteLocation(mobileDownloadTasksPath, {
      'downloadMovieNumber': movieNumber,
    }),
  );

  static AppRouteTarget notifications() =>
      const AppRouteTarget(mobileNotificationsPath);

  static AppRouteTarget mediaManagement() =>
      const AppRouteTarget(mobileMediaManagementPath);

  static AppRouteTarget movieSubscriptions() =>
      const AppRouteTarget(mobileMovieSubscriptionsPath);

  static AppRouteTarget settingsDownloaders() =>
      const AppRouteTarget(mobileSettingsDownloadersPath);

  static AppRouteTarget settingsIndexers() =>
      const AppRouteTarget(mobileSettingsIndexersPath);

  static AppRouteTarget settingsDownloadSelection() =>
      const AppRouteTarget(mobileSettingsDownloadSelectionPath);

  static AppRouteTarget agentConnect() =>
      const AppRouteTarget(mobileAgentConnectPath);

  static AppRouteTarget settingsSystemMaintenance() =>
      const AppRouteTarget(mobileSettingsSystemMaintenancePath);

  static AppRouteTarget settingsExternalPlayer() =>
      const AppRouteTarget(mobileSettingsExternalPlayerPath);

  static AppRouteTarget settingsAppearance() =>
      const AppRouteTarget(mobileSettingsAppearancePath);

  static AppRouteTarget settingsAccountSecurity() =>
      const AppRouteTarget(mobileSettingsAccountSecurityPath);

  static AppRouteTarget moviePlayer({
    required String movieNumber,
    int? mediaId,
    int? mergedLibraryId,
    List<int>? mergedMediaIds,
    int? positionSeconds,
  }) => _moviePlayerTarget(
    mobileMoviesPath,
    movieNumber: movieNumber,
    mediaId: mediaId,
    mergedLibraryId: mergedLibraryId,
    mergedMediaIds: mergedMediaIds,
    positionSeconds: positionSeconds,
  );

  static AppRouteTarget castRemote() =>
      const AppRouteTarget(mobileCastRemotePath);

  static AppRouteTarget videoPlayer({
    required int videoId,
    int? positionSeconds,
  }) => AppRouteTarget(
    buildRouteLocation('$mobileVideosPath/$videoId/player', {
      'positionSeconds': positionSeconds?.toString(),
    }),
  );

  static AppRouteTarget videoThumbnail({required int videoId}) =>
      AppRouteTarget('$mobileVideosPath/$videoId/thumbnails');

  static AppRouteTarget tags() => const AppRouteTarget(mobileTagsPath);

  static AppRouteTarget tagMovies({required int tagId}) =>
      AppRouteTarget('$mobileTagsPath/$tagId');

  static AppRouteTarget clipCollections() =>
      const AppRouteTarget(mobileClipCollectionsPath);

  static AppRouteTarget clipCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$mobileClipCollectionsPath/$collectionId');

  static AppRouteTarget clipCollectionPlay({
    required int collectionId,
    int startIndex = 0,
  }) => AppRouteTarget(
    buildRouteLocation('$mobileClipCollectionsPath/$collectionId/play', {
      'startIndex': startIndex == 0 ? null : '$startIndex',
    }),
  );

  static AppRouteTarget momentCollections() =>
      const AppRouteTarget(mobileMomentCollectionsPath);

  static AppRouteTarget momentCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$mobileMomentCollectionsPath/$collectionId');

  static AppRouteTarget videoCollections() =>
      const AppRouteTarget(mobileVideoCollectionsPath);

  static AppRouteTarget videoCollectionDetail({required int collectionId}) =>
      AppRouteTarget('$mobileVideoCollectionsPath/$collectionId');

  static AppRouteTarget videoCollectionPlay({
    required int collectionId,
    int startIndex = 0,
    String? sort,
  }) => AppRouteTarget(
    buildRouteLocation('$mobileVideoCollectionsPath/$collectionId/play', {
      'startIndex': startIndex == 0 ? null : '$startIndex',
      'sort': sort,
    }),
  );

  static AppRouteTarget follow() => const AppRouteTarget(mobileFollowPath);

  static AppRouteTarget discoverMovies() =>
      const AppRouteTarget(mobileDiscoverMoviesPath);

  static AppRouteTarget discoverMoments() =>
      const AppRouteTarget(mobileDiscoverMomentsPath);

  static AppRouteTarget hotActressReleases() =>
      const AppRouteTarget(mobileHotActressReleasesPath);

  static AppRouteTarget playlistDetail({required int playlistId}) =>
      AppRouteTarget('$mobileOverviewPath/playlists/$playlistId');

  static AppRouteTarget movieSeries({
    required int seriesId,
    String? seriesName,
    String? fallbackPath,
  }) => _movieSeriesTarget(
    mobileMovieSeriesPathPrefix,
    seriesId: seriesId,
    seriesName: seriesName,
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget movieDetail({
    required String movieNumber,
    String? fallbackPath,
  }) => AppRouteTarget(
    '$mobileMoviesPath/${Uri.encodeComponent(movieNumber)}',
    fallbackPath: fallbackPath,
  );

  static AppRouteTarget actorDetail({
    required int actorId,
    String? fallbackPath,
  }) =>
      AppRouteTarget('$mobileActorsPath/$actorId', fallbackPath: fallbackPath);
}

AppRouteTarget _searchTarget(
  String basePath, {
  required String query,
  required bool useOnlineSearch,
  String? fallbackPath,
}) {
  final trimmed = query.trim();
  final path = trimmed.isEmpty
      ? basePath
      : '$basePath/${Uri.encodeComponent(trimmed)}';
  return AppRouteTarget(
    buildRouteLocation(path, {
      'useOnlineSearch': useOnlineSearch ? 'true' : null,
    }),
    fallbackPath: fallbackPath,
  );
}

AppRouteTarget _imageSearchTarget(
  String basePath, {
  String? draftId,
  String? currentMovieNumber,
  required String currentMovieScope,
  required String mode,
  String? fallbackPath,
}) {
  return AppRouteTarget(
    buildRouteLocation(basePath, {
      'draftId': draftId,
      'currentMovieNumber': currentMovieNumber,
      'currentMovieScope': currentMovieScope == 'all'
          ? null
          : currentMovieScope,
      'mode': mode == 'image' ? null : mode,
    }),
    fallbackPath: fallbackPath,
  );
}

AppRouteTarget _movieSeriesTarget(
  String basePath, {
  required int seriesId,
  String? seriesName,
  String? fallbackPath,
}) {
  final trimmedName = seriesName?.trim();
  return AppRouteTarget(
    buildRouteLocation('$basePath/$seriesId', {
      'seriesName': trimmedName != null && trimmedName.isNotEmpty
          ? trimmedName
          : null,
    }),
    fallbackPath: fallbackPath,
  );
}

AppRouteTarget _moviePlayerTarget(
  String moviesBasePath, {
  required String movieNumber,
  int? mediaId,
  int? mergedLibraryId,
  List<int>? mergedMediaIds,
  int? positionSeconds,
  String? fallbackPath,
}) {
  return AppRouteTarget(
    buildRouteLocation(
      '$moviesBasePath/${Uri.encodeComponent(movieNumber)}/player',
      {
        'mediaId': mediaId?.toString(),
        'mergedLibraryId': mergedLibraryId?.toString(),
        'mergedMediaIds': mergedMediaIds?.join(','),
        'positionSeconds': positionSeconds?.toString(),
      },
    ),
    fallbackPath: fallbackPath,
  );
}
