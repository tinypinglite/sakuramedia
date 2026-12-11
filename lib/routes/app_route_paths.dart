import 'package:sakuramedia/core/platform/app_platform.dart';

const String desktopOverviewPath = '/desktop/overview';
const String desktopDiscoverPath = '/desktop/library/discover';
const String desktopDiscoverMoviesPath = '$desktopDiscoverPath/movies';
const String desktopDiscoverMomentsPath = '$desktopDiscoverPath/moments';
const String desktopHotActressReleasesPath =
    '$desktopDiscoverPath/hot-actress-releases';
const String desktopFollowPath = '/desktop/library/follow';
const String desktopSearchPath = '/desktop/search';
const String desktopImageSearchPath = '/desktop/search/image';
const String desktopMoviesPath = '/desktop/library/movies';
const String desktopLatestMoviesPath = '/desktop/library/latest';
const String desktopRecentlySubscribedMoviesPath =
    '/desktop/library/recently-subscribed';
const String desktopRecentViewsPath = '/desktop/library/recent-views';
const String desktopMovieSeriesPathPrefix = '$desktopMoviesPath/series';
const String desktopMovieMakerPath = '$desktopMoviesPath/makers';
const String desktopMovieDirectorPath = '$desktopMoviesPath/directors';
const String desktopActorsPath = '/desktop/library/actors';
const String desktopTagsPath = '/desktop/library/tags';
const String desktopMomentsPath = '/desktop/library/moments';
const String desktopMomentCollectionsPath =
    '/desktop/library/moment-collections';
const String desktopPlaylistsPath = '/desktop/library/playlists';
const String desktopFavoritesPath = '/desktop/library/favorites';
const String desktopRecentlyPlayedPath = '/desktop/library/recently-played';
const String desktopRatingsPath = '/desktop/library/ratings';
const String desktopClipsPath = '/desktop/library/clips';
const String desktopClipCollectionsPath = '/desktop/library/clip-collections';
const String desktopVideosPath = '/desktop/library/videos';
const String desktopVideoCollectionsPath = '/desktop/library/video-collections';
const String desktopMediaLibrariesBrowsePath =
    '/desktop/library/media-libraries';
const String desktopRankingsPath = '/desktop/library/rankings';
const String desktopSystemOverviewPath = '/desktop/system/overview';
const String desktopActivityPath = '/desktop/system/activity';
const String desktopDownloadTasksPath = '/desktop/system/download-tasks';
const String desktopMediaPath = '/desktop/system/media';
const String desktopNotificationsPath = '/desktop/system/notifications';
const String desktopAgentConnectPath = '/desktop/system/agent-connect';
const String desktopConfigurationPath = '/desktop/system/configuration';
const String desktopMediaImportPath = '/desktop/system/media-import';
const String desktopMovieSubscriptionsPath =
    '/desktop/system/movie-subscriptions';
const String desktopSystemDiagnosticsPath = '/desktop/system/diagnostics';
const String desktopCastRemotePath = '/desktop/cast/remote';

const String mobileOverviewPath = '/mobile/overview';
const String mobileDiscoverPath = '/mobile/discover';
const String mobileFollowPath = '$mobileDiscoverPath/follow';
const String mobileDiscoverMoviesPath = '$mobileDiscoverPath/movies';
const String mobileDiscoverMomentsPath = '$mobileDiscoverPath/moments';
const String mobileHotActressReleasesPath =
    '$mobileDiscoverPath/hot-actress-releases';
const String mobileSystemOverviewPath = '/mobile/system/overview';
const String mobileActivityPath = '/mobile/system/activity';
const String mobileDownloadTasksPath = '/mobile/system/download-tasks';
const String mobileNotificationsPath = '/mobile/system/notifications';
const String mobileMediaManagementPath = '/mobile/system/media';
const String mobileMediaImportPath = '/mobile/system/media-import';
const String mobileMovieSubscriptionsPath =
    '/mobile/system/movie-subscriptions';
const String mobileSearchPath = '/mobile/search';
const String mobileImageSearchPath = '/mobile/search/image';
const String mobileMoviesPath = '/mobile/library/movies';
const String mobileLatestMoviesPath = '/mobile/library/latest';
const String mobileRecentlySubscribedMoviesPath =
    '/mobile/library/recently-subscribed';
const String mobileRecentViewsPath = '/mobile/library/recent-views';
const String mobileFavoritesPath = '/mobile/library/favorites';
const String mobileRecentlyPlayedPath = '/mobile/library/recently-played';
const String mobileRatingsPath = '/mobile/library/ratings';
const String mobileMovieSeriesPathPrefix = '$mobileMoviesPath/series';
const String mobileMovieMakerPath = '$mobileMoviesPath/makers';
const String mobileMovieDirectorPath = '$mobileMoviesPath/directors';
const String mobileActorsPath = '/mobile/library/actors';
const String mobileTagsPath = '/mobile/library/tags';
const String mobileClipCollectionsPath = '/mobile/library/clip-collections';
const String mobileMomentCollectionsPath = '/mobile/library/moment-collections';
const String mobileVideoCollectionsPath = '/mobile/library/video-collections';
const String mobileRankingsPath = '/mobile/rankings';
const String mobilePornboxPath = '/mobile/pornbox';
const String mobileVideosPath = '/mobile/library/videos';
const String mobileMediaLibrariesBrowsePath = '/mobile/library/media-libraries';
const String mobileSettingsStorageConnectionsPath =
    '/mobile/settings/storage-connections';
const String mobileSettingsMediaLibrariesPath =
    '/mobile/settings/media-libraries';
const String mobileSettingsMediaTagsPath = '/mobile/settings/media-tags';
const String mobileSettingsMetadataSourcesPath =
    '/mobile/settings/metadata-sources';
const String mobileSettingsStrmExportPath = '/mobile/settings/strm-export';
const String mobileSettingsPluginsPath = '/mobile/settings/plugins';
const String mobileSettingsPluginMarketPath = '/mobile/settings/plugins/market';
const String mobileSettingsDownloadersPath = '/mobile/settings/downloaders';
const String mobileSettingsIndexersPath = '/mobile/settings/indexers';
const String mobileSettingsDownloadSelectionPath =
    '/mobile/settings/download-selection';
const String mobileAgentConnectPath = '/mobile/settings/agent-connect';
const String mobileSettingsSystemMaintenancePath =
    '/mobile/settings/system-maintenance';
const String mobileSettingsExternalPlayerPath =
    '/mobile/settings/external-player';
const String mobileSettingsAppearancePath = '/mobile/settings/appearance';
const String mobileSettingsAccountSecurityPath =
    '/mobile/settings/account-security';
const String mobileCastRemotePath = '/mobile/cast/remote';

const String loginPath = '/login';

String overviewPathForPlatform(AppPlatform platform) {
  switch (platform) {
    case AppPlatform.desktop:
      return desktopOverviewPath;
    case AppPlatform.mobile:
      return mobileOverviewPath;
  }
}
