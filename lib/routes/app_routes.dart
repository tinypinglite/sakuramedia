import 'package:sakuramedia/routes/app_route_paths.dart';

abstract final class AppPaths {
  static String downloadTasks({String? movieNumber, bool mobile = false}) =>
      buildRouteLocation(
        mobile ? mobileDownloadTasksPath : desktopDownloadTasksPath,
        {'downloadMovieNumber': movieNumber},
      );

  static String downloadSubscriptions({bool mobile = false}) =>
      mobile ? mobileMovieSubscriptionsPath : desktopMovieSubscriptionsPath;

  static String mediaImport({bool mobile = false}) => mobile
      ? mobileMediaImportPath
      : buildRouteLocation(desktopMediaPath, {'tab': 'import'});

  static String desktopConfiguration({String? tab}) =>
      buildRouteLocation(desktopConfigurationPath, {'tab': tab});

  static String search({
    String query = '',
    bool useOnlineSearch = false,
    bool mobile = false,
  }) {
    final basePath = mobile ? mobileSearchPath : desktopSearchPath;
    final trimmed = query.trim();
    final path = trimmed.isEmpty
        ? basePath
        : '$basePath/${Uri.encodeComponent(trimmed)}';
    return buildRouteLocation(path, {
      'useOnlineSearch': useOnlineSearch ? 'true' : null,
    });
  }

  static String imageSearch({
    String? draftId,
    String? currentMovieNumber,
    String currentMovieScope = 'all',
    String mode = 'image',
    bool mobile = false,
  }) => buildRouteLocation(
    mobile ? mobileImageSearchPath : desktopImageSearchPath,
    {
      'draftId': draftId,
      'currentMovieNumber': currentMovieNumber,
      'currentMovieScope': currentMovieScope == 'all'
          ? null
          : currentMovieScope,
      'mode': mode == 'image' ? null : mode,
    },
  );

  static String movieSeries({
    required int seriesId,
    String? seriesName,
    bool mobile = false,
  }) => buildRouteLocation(
    '${mobile ? mobileMovieSeriesPathPrefix : desktopMovieSeriesPathPrefix}/$seriesId',
    {'seriesName': seriesName?.trim()},
  );

  static String movieMaker({required String makerName, bool mobile = false}) =>
      buildRouteLocation(
        mobile ? mobileMovieMakerPath : desktopMovieMakerPath,
        {'name': makerName.trim()},
      );

  static String movieDirector({
    required String directorName,
    bool mobile = false,
  }) => buildRouteLocation(
    mobile ? mobileMovieDirectorPath : desktopMovieDirectorPath,
    {'name': directorName.trim()},
  );

  static String movieDetail(String movieNumber, {bool mobile = false}) =>
      '${mobile ? mobileMoviesPath : desktopMoviesPath}/${Uri.encodeComponent(movieNumber)}';

  static String moviePlayer({
    required String movieNumber,
    int? mediaId,
    int? mergedLibraryId,
    List<int>? mergedMediaIds,
    int? positionSeconds,
    bool mobile = false,
  }) => buildRouteLocation(
    '${mobile ? mobileMoviesPath : desktopMoviesPath}/${Uri.encodeComponent(movieNumber)}/player',
    {
      'mediaId': mediaId?.toString(),
      'mergedLibraryId': mergedLibraryId?.toString(),
      'mergedMediaIds': mergedMediaIds?.join(','),
      'positionSeconds': positionSeconds?.toString(),
    },
  );

  static String playlistDetail(int playlistId, {bool mobile = false}) =>
      '${mobile ? '$mobileOverviewPath/playlists' : desktopPlaylistsPath}/$playlistId';

  static String clipCollectionDetail(int collectionId, {bool mobile = false}) =>
      '${mobile ? mobileClipCollectionsPath : desktopClipCollectionsPath}/$collectionId';

  static String clipCollectionPlay({
    required int collectionId,
    int startIndex = 0,
    bool mobile = false,
  }) => _collectionPlayPath(
    mobile ? mobileClipCollectionsPath : desktopClipCollectionsPath,
    collectionId,
    startIndex,
  );

  static String momentCollectionDetail(
    int collectionId, {
    bool mobile = false,
  }) =>
      '${mobile ? mobileMomentCollectionsPath : desktopMomentCollectionsPath}/$collectionId';

  static String actorDetail(int actorId, {bool mobile = false}) =>
      '${mobile ? mobileActorsPath : desktopActorsPath}/$actorId';

  static String tagMovies(int tagId, {bool mobile = false}) =>
      '${mobile ? mobileTagsPath : desktopTagsPath}/$tagId';

  static String videoCollectionDetail(
    int collectionId, {
    bool mobile = false,
  }) =>
      '${mobile ? mobileVideoCollectionsPath : desktopVideoCollectionsPath}/$collectionId';

  static String videoCollectionPlay({
    required int collectionId,
    int startIndex = 0,
    String? sort,
    bool mobile = false,
  }) => _collectionPlayPath(
    mobile ? mobileVideoCollectionsPath : desktopVideoCollectionsPath,
    collectionId,
    startIndex,
    sort,
  );

  static String videoThumbnail(int videoId, {bool mobile = false}) =>
      '${mobile ? mobileVideosPath : desktopVideosPath}/$videoId/thumbnails';

  static String videoPlayer({
    required int videoId,
    int? positionSeconds,
    bool mobile = false,
  }) => buildRouteLocation(
    '${mobile ? mobileVideosPath : desktopVideosPath}/$videoId/player',
    {'positionSeconds': positionSeconds?.toString()},
  );

  static String clipCollections({bool mobile = false}) =>
      mobile ? mobileClipCollectionsPath : desktopClipCollectionsPath;

  static String momentCollections({bool mobile = false}) =>
      mobile ? mobileMomentCollectionsPath : desktopMomentCollectionsPath;

  static String videoCollections({bool mobile = false}) =>
      mobile ? mobileVideoCollectionsPath : desktopVideoCollectionsPath;

  static String mediaLibrariesBrowse({bool mobile = false}) =>
      mobile ? mobileMediaLibrariesBrowsePath : desktopMediaLibrariesBrowsePath;

  static String mediaLibraryDetail(
    int libraryId, {
    String? tab,
    bool mobile = false,
  }) => buildRouteLocation(
    '${mobile ? mobileMediaLibrariesBrowsePath : desktopMediaLibrariesBrowsePath}/$libraryId',
    {'tab': tab},
  );

  static String latestMovies({bool mobile = false}) =>
      mobile ? mobileLatestMoviesPath : desktopLatestMoviesPath;

  static String recentlySubscribedMovies({bool mobile = false}) => mobile
      ? mobileRecentlySubscribedMoviesPath
      : desktopRecentlySubscribedMoviesPath;

  static String recentViews({bool mobile = false}) =>
      mobile ? mobileRecentViewsPath : desktopRecentViewsPath;

  static String castRemote({bool mobile = false}) =>
      mobile ? mobileCastRemotePath : desktopCastRemotePath;
}

String _collectionPlayPath(
  String basePath,
  int collectionId,
  int startIndex, [
  String? sort,
]) => buildRouteLocation('$basePath/$collectionId/play', {
  'startIndex': startIndex == 0 ? null : '$startIndex',
  'sort': sort,
});

String buildRouteLocation(
  String path, [
  Map<String, String?> queryParameters = const <String, String?>{},
]) {
  final effective = <String, String>{
    for (final MapEntry(:key, :value) in queryParameters.entries)
      if (value != null && value.isNotEmpty) key: value,
  };
  return effective.isEmpty
      ? path
      : '$path?${Uri(queryParameters: effective).query}';
}
