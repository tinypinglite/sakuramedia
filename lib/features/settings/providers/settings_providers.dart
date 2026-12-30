import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/activity/data/status_api.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/settings/data/agent_connect_api.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/data/movie_translation_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 「去修复」等入口请求配置页选中某个分类的一次性信号。
///
/// 配置页是主路由分支里的常驻页面，普通跳转不会重建它；用这个信号让它在收到
/// 请求时切换分类，并在应用后立即清空，避免后续进入配置页时被旧请求带偏。
class ConfigurationTabRequest extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String tabKey) => state = tabKey;

  void clear() {
    if (state != null) {
      state = null;
    }
  }
}

final configurationTabRequestProvider =
    NotifierProvider<ConfigurationTabRequest, String?>(
      ConfigurationTabRequest.new,
    );

/// 当前账号可用的媒体 Provider Bundle 目录。
final mediaProviderCatalogProvider =
    AsyncNotifierProvider<MediaProviderCatalog, List<MediaProviderDto>>(
      MediaProviderCatalog.new,
      retry: kNoAsyncNotifierRetry,
    );

class MediaProviderCatalog extends AsyncNotifier<List<MediaProviderDto>> {
  MediaProviderCatalogApi get _api => ref.read(mediaProviderCatalogApiProvider);

  @override
  Future<List<MediaProviderDto>> build() async {
    // 目录里的 display_name / 配置字段 label 由后端按请求语言解析（读时文案），
    // 语言一变这份快照就过期，必须跟着重拉。
    ref.watch(appLanguageControllerProvider);
    invalidateOnSessionChange(ref);
    return _api.getProviders();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<MediaProviderDto>>();
    final next = await AsyncValue.guard(_api.getProviders);
    if (ref.mounted) {
      state = next;
    }
  }
}

final agentSkillsApiProvider = Provider<AgentSkillsApi>((ref) {
  return AgentSkillsApi(ref.watch(apiClientProvider));
});

final agentSkillsCatalogProvider =
    FutureProvider.autoDispose<AgentSkillsCatalogDto>((ref) {
      return ref.watch(agentSkillsApiProvider).getCatalog();
    });

/// 元数据来源优先级列表。
final metadataSourcesProvider =
    AsyncNotifierProvider.autoDispose<MetadataSources, List<MetadataSourceDto>>(
      MetadataSources.new,
      retry: kNoAsyncNotifierRetry,
    );

class MetadataSources extends AsyncNotifier<List<MetadataSourceDto>> {
  MetadataSourcesApi get _api => ref.read(metadataSourcesApiProvider);

  @override
  Future<List<MetadataSourceDto>> build() {
    invalidateOnSessionChange(ref);
    return _api.list();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<MetadataSourceDto>>();
    final next = await AsyncValue.guard(_api.list);
    if (ref.mounted) state = next;
  }

  Future<void> reorder(List<MetadataSourceDto> ordered) async {
    await _api.reorder(ordered.map((item) => item.pluginId).toList());
    if (ref.mounted) state = AsyncData(ordered);
  }
}

/// 元数据 6 槽位字段优先源配置。
final metadataFieldPrioritiesProvider =
    AsyncNotifierProvider.autoDispose<
      MetadataFieldPriorities,
      MetadataFieldPrioritiesDto
    >(MetadataFieldPriorities.new, retry: kNoAsyncNotifierRetry);

class MetadataFieldPriorities
    extends AsyncNotifier<MetadataFieldPrioritiesDto> {
  MetadataSourcesApi get _api => ref.read(metadataSourcesApiProvider);

  @override
  Future<MetadataFieldPrioritiesDto> build() {
    invalidateOnSessionChange(ref);
    return _api.getFieldPriorities();
  }

  Future<void> reload() async {
    state = const AsyncLoading<MetadataFieldPrioritiesDto>();
    final next = await AsyncValue.guard(_api.getFieldPriorities);
    if (ref.mounted) state = next;
  }

  Future<MetadataFieldPrioritiesDto> save(
    MetadataFieldPrioritiesDto priorities,
  ) async {
    final updated = await _api.updateFieldPriorities(priorities);
    if (ref.mounted) state = AsyncData(updated);
    return updated;
  }
}

/// 内置影片标题与简介翻译配置。
final movieTranslationSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      MovieTranslationSettings,
      MovieTranslationSettingsDto
    >(MovieTranslationSettings.new, retry: kNoAsyncNotifierRetry);

class MovieTranslationSettings
    extends AsyncNotifier<MovieTranslationSettingsDto> {
  MovieTranslationApi get _api => ref.read(movieTranslationApiProvider);

  @override
  Future<MovieTranslationSettingsDto> build() {
    invalidateOnSessionChange(ref);
    return _api.getSettings();
  }

  Future<void> reload() async {
    state = const AsyncLoading<MovieTranslationSettingsDto>();
    final next = await AsyncValue.guard(_api.getSettings);
    if (ref.mounted) state = next;
  }

  Future<MovieTranslationSettingsDto> save(Map<String, dynamic> payload) async {
    final updated = await _api.updateSettings(payload);
    if (ref.mounted) state = AsyncData(updated);
    return updated;
  }

  Future<MovieTranslationTestResultDto> testConnection([
    Map<String, dynamic>? payload,
  ]) {
    return _api.testConnection(payload);
  }

  Future<int> resetTranslations() {
    return _api.resetTranslations();
  }
}

/// 内置合集影片判定规则配置。
final movieCollectionRulesProvider =
    AsyncNotifierProvider.autoDispose<
      MovieCollectionRules,
      MovieCollectionRulesDto
    >(MovieCollectionRules.new, retry: kNoAsyncNotifierRetry);

class MovieCollectionRules extends AsyncNotifier<MovieCollectionRulesDto> {
  MoviesApi get _api => ref.read(moviesApiProvider);

  @override
  Future<MovieCollectionRulesDto> build() {
    invalidateOnSessionChange(ref);
    return _api.getMovieCollectionRules();
  }

  Future<void> reload() async {
    state = const AsyncLoading<MovieCollectionRulesDto>();
    final next = await AsyncValue.guard(_api.getMovieCollectionRules);
    if (ref.mounted) state = next;
  }

  Future<MovieCollectionRulesDto> save(Map<String, dynamic> payload) async {
    final updated = await _api.updateMovieCollectionRules(payload);
    if (ref.mounted) state = AsyncData(updated);
    return updated;
  }
}

/// 系统维护页展示的以图搜图索引空间状态。
final imageSearchStatusProvider =
    AsyncNotifierProvider.autoDispose<ImageSearchStatus, StatusImageSearchDto>(
      ImageSearchStatus.new,
      retry: kNoAsyncNotifierRetry,
    );

class ImageSearchStatus extends AsyncNotifier<StatusImageSearchDto> {
  StatusApi get _api => ref.read(statusApiProvider);

  @override
  Future<StatusImageSearchDto> build() {
    invalidateOnSessionChange(ref);
    return _api.getImageSearchStatus();
  }

  Future<void> reload() async {
    state = const AsyncLoading<StatusImageSearchDto>();
    final next = await AsyncValue.guard(_api.getImageSearchStatus);
    if (ref.mounted) state = next;
  }
}

/// 高级设置远端配置资源（媒体阈值、调度 Cron、日志级别、可选服务）。
final advancedConfigProvider =
    AsyncNotifierProvider.autoDispose<AdvancedConfig, ConfigResourceDto>(
      AdvancedConfig.new,
      retry: kNoAsyncNotifierRetry,
    );

class AdvancedConfig extends AsyncNotifier<ConfigResourceDto> {
  ConfigApi get _api => ref.read(configApiProvider);

  @override
  Future<ConfigResourceDto> build() {
    invalidateOnSessionChange(ref);
    return _api.get();
  }

  Future<void> reload() async {
    state = const AsyncLoading<ConfigResourceDto>();
    final next = await AsyncValue.guard(_api.get);
    if (ref.mounted) state = next;
  }

  Future<ConfigUpdateResultDto> patch(Map<String, dynamic> payload) async {
    final result = await _api.patch(payload);
    if (ref.mounted) state = AsyncData(result.values);
    return result;
  }
}
