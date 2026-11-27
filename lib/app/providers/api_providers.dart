import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/session/providers/credential_store_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/account/data/account_api.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/actors/data/api/actors_api.dart';
import 'package:sakuramedia/features/announcements/data/announcements_api.dart';
import 'package:sakuramedia/features/auth/data/auth_api.dart';
import 'package:sakuramedia/features/clip_collections/data/api/clip_collections_api.dart';
import 'package:sakuramedia/features/clips/data/api/clips_api.dart';
import 'package:sakuramedia/features/configuration/data/api/config_api.dart';
import 'package:sakuramedia/features/configuration/data/api/download_clients_api.dart';
import 'package:sakuramedia/features/configuration/data/api/download_selection_policy_api.dart';
import 'package:sakuramedia/features/configuration/data/api/indexer_settings_api.dart';
import 'package:sakuramedia/features/configuration/data/api/media_libraries_api.dart';
import 'package:sakuramedia/features/configuration/data/api/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/configuration/data/api/metadata_sources_api.dart';
import 'package:sakuramedia/features/configuration/data/api/provider_login_api.dart';
import 'package:sakuramedia/features/configuration/data/api/system_logs_api.dart';
import 'package:sakuramedia/features/discovery/data/discovery_api.dart';
import 'package:sakuramedia/features/downloads/data/downloads_api.dart';
import 'package:sakuramedia/features/image_search/data/image_search_api.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';
import 'package:sakuramedia/features/media/data/media_tags_api.dart';
import 'package:sakuramedia/features/media_import/data/media_import_api.dart';
import 'package:sakuramedia/features/moment_collections/data/api/moment_collections_api.dart';
import 'package:sakuramedia/features/movies/data/api/movies_api.dart';
import 'package:sakuramedia/features/playlists/data/api/playlists_api.dart';
import 'package:sakuramedia/features/plugins/data/plugins_api.dart';
import 'package:sakuramedia/features/rankings/data/rankings_api.dart';
import 'package:sakuramedia/features/recent_views/data/api/recent_views_api.dart';
import 'package:sakuramedia/features/shared/data/batch_operations_api.dart';
import 'package:sakuramedia/features/status/data/status_api.dart';
import 'package:sakuramedia/features/subscriptions/data/api/movie_subscriptions_api.dart';
import 'package:sakuramedia/features/tags/data/tags_api.dart';
import 'package:sakuramedia/features/videos/data/api/video_collections_api.dart';
import 'package:sakuramedia/features/videos/data/api/videos_api.dart';

/// 全站无状态 API 客户端的统一 Riverpod 依赖入口。
///
/// 纯 DI 装配直接手写 `Provider`（默认 keepAlive），无需代码生成；
/// 测试用 `xxxApiProvider.overrideWithValue(fake)` 替换。

/// 全局 [ApiClient] 的 Riverpod 入口。
///
/// 语言头用回调在每次请求时读取，避免切语言重建 client、中断 SSE/在飞请求。
/// 测试需要替身时用 `overrideWithValue(...)`。
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    sessionStore: ref.watch(sessionStoreProvider),
    languageProvider: () => ref.read(appLanguageControllerProvider).apiTag,
    localizationsProvider: () => ref.read(appLocalizationsProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});

final accountApiProvider = Provider<AccountApi>(
  (ref) => AccountApi(apiClient: ref.watch(apiClientProvider)),
);

final activityApiProvider = Provider<ActivityApi>(
  (ref) => ActivityApi(apiClient: ref.watch(apiClientProvider)),
);

final actorsApiProvider = Provider<ActorsApi>(
  (ref) => ActorsApi(apiClient: ref.watch(apiClientProvider)),
);

final announcementsApiProvider = Provider<AnnouncementsApi>(
  (ref) => AnnouncementsApi(apiClient: ref.watch(apiClientProvider)),
);

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(
    apiClient: ref.watch(apiClientProvider),
    sessionStore: ref.watch(sessionStoreProvider),
    credentialStore: ref.watch(credentialStoreProvider),
    l10n: () => ref.read(appLocalizationsProvider),
  ),
);

final batchOperationsApiProvider = Provider<BatchOperationsApi>(
  (ref) => BatchOperationsApi(apiClient: ref.watch(apiClientProvider)),
);

final clipCollectionsApiProvider = Provider<ClipCollectionsApi>(
  (ref) => ClipCollectionsApi(apiClient: ref.watch(apiClientProvider)),
);

final clipsApiProvider = Provider<ClipsApi>(
  (ref) => ClipsApi(apiClient: ref.watch(apiClientProvider)),
);

final configApiProvider = Provider<ConfigApi>(
  (ref) => ConfigApi(apiClient: ref.watch(apiClientProvider)),
);

final discoveryApiProvider = Provider<DiscoveryApi>(
  (ref) => DiscoveryApi(apiClient: ref.watch(apiClientProvider)),
);

final downloadClientsApiProvider = Provider<DownloadClientsApi>(
  (ref) => DownloadClientsApi(apiClient: ref.watch(apiClientProvider)),
);

final downloadSelectionPolicyApiProvider = Provider<DownloadSelectionPolicyApi>(
  (ref) => DownloadSelectionPolicyApi(apiClient: ref.watch(apiClientProvider)),
);

final downloadsApiProvider = Provider<DownloadsApi>(
  (ref) => DownloadsApi(apiClient: ref.watch(apiClientProvider)),
);

final imageSearchApiProvider = Provider<ImageSearchApi>(
  (ref) => ImageSearchApi(apiClient: ref.watch(apiClientProvider)),
);

final indexerSettingsApiProvider = Provider<IndexerSettingsApi>(
  (ref) => IndexerSettingsApi(apiClient: ref.watch(apiClientProvider)),
);

final mediaApiProvider = Provider<MediaApi>(
  (ref) => MediaApi(apiClient: ref.watch(apiClientProvider)),
);

final mediaImportApiProvider = Provider<MediaImportApi>(
  (ref) => MediaImportApi(apiClient: ref.watch(apiClientProvider)),
);

final mediaLibrariesApiProvider = Provider<MediaLibrariesApi>(
  (ref) => MediaLibrariesApi(apiClient: ref.watch(apiClientProvider)),
);

final mediaProviderCatalogApiProvider = Provider<MediaProviderCatalogApi>(
  (ref) => MediaProviderCatalogApi(apiClient: ref.watch(apiClientProvider)),
);

final mediaTagsApiProvider = Provider<MediaTagsApi>(
  (ref) => MediaTagsApi(apiClient: ref.watch(apiClientProvider)),
);

final metadataSourcesApiProvider = Provider<MetadataSourcesApi>(
  (ref) => MetadataSourcesApi(apiClient: ref.watch(apiClientProvider)),
);

final momentCollectionsApiProvider = Provider<MomentCollectionsApi>(
  (ref) => MomentCollectionsApi(apiClient: ref.watch(apiClientProvider)),
);

final movieSubscriptionsApiProvider = Provider<MovieSubscriptionsApi>(
  (ref) => MovieSubscriptionsApi(apiClient: ref.watch(apiClientProvider)),
);

final moviesApiProvider = Provider<MoviesApi>(
  (ref) => MoviesApi(
    apiClient: ref.watch(apiClientProvider),
    l10n: () => ref.read(appLocalizationsProvider),
  ),
);

final playlistsApiProvider = Provider<PlaylistsApi>(
  (ref) => PlaylistsApi(apiClient: ref.watch(apiClientProvider)),
);

final pluginsApiProvider = Provider<PluginsApi>(
  (ref) => PluginsApi(apiClient: ref.watch(apiClientProvider)),
);

final providerLoginApiProvider = Provider<ProviderLoginApi>(
  (ref) => ProviderLoginApi(apiClient: ref.watch(apiClientProvider)),
);

final rankingsApiProvider = Provider<RankingsApi>(
  (ref) => RankingsApi(apiClient: ref.watch(apiClientProvider)),
);

final recentViewsApiProvider = Provider<RecentViewsApi>(
  (ref) => RecentViewsApi(apiClient: ref.watch(apiClientProvider)),
);

final statusApiProvider = Provider<StatusApi>(
  (ref) => StatusApi(apiClient: ref.watch(apiClientProvider)),
);

final systemLogsApiProvider = Provider<SystemLogsApi>(
  (ref) => SystemLogsApi(apiClient: ref.watch(apiClientProvider)),
);

final tagsApiProvider = Provider<TagsApi>(
  (ref) => TagsApi(apiClient: ref.watch(apiClientProvider)),
);

final videoCollectionsApiProvider = Provider<VideoCollectionsApi>(
  (ref) => VideoCollectionsApi(apiClient: ref.watch(apiClientProvider)),
);

final videosApiProvider = Provider<VideosApi>(
  (ref) => VideosApi(apiClient: ref.watch(apiClientProvider)),
);
