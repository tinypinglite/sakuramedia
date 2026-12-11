import 'dart:typed_data';

import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

class ConfigApi {
  const ConfigApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<ConfigResourceDto> get() async {
    final response = await _apiClient.get('/config');
    return ConfigResourceDto.fromJson(response);
  }

  Future<ConfigUpdateResultDto> patch(Map<String, dynamic> partial) async {
    final response = await _apiClient.patch('/config', data: partial);
    return ConfigUpdateResultDto.fromJson(response);
  }
}

/// `GET /config` 返回的整包配置快照。
class ConfigResourceDto {
  const ConfigResourceDto({
    this.optionalServices,
    required this.media,
    required this.scheduler,
    required this.logging,
  });

  final OptionalServicesConfigDto? optionalServices;
  final AdvancedMediaConfigDto media;
  final AdvancedSchedulerConfigDto scheduler;
  final AdvancedLoggingConfigDto logging;

  factory ConfigResourceDto.fromJson(Map<String, dynamic> json) {
    final values = _objectAt(json, 'values', '/config response');
    return ConfigResourceDto(
      optionalServices: OptionalServicesConfigDto.fromJsonOrNull(values),
      media: AdvancedMediaConfigDto.fromJson(
        _objectAt(values, 'media', '/config values'),
      ),
      scheduler: AdvancedSchedulerConfigDto.fromJson(
        _objectAt(values, 'scheduler', '/config values'),
      ),
      logging: AdvancedLoggingConfigDto.fromJson(
        _objectAt(values, 'logging', '/config values'),
      ),
    );
  }
}

class ConfigUpdateResultDto {
  const ConfigUpdateResultDto({
    required this.values,
    required this.restartRequired,
  });

  final ConfigResourceDto values;
  final List<String> restartRequired;

  factory ConfigUpdateResultDto.fromJson(Map<String, dynamic> json) {
    return ConfigUpdateResultDto(
      values: ConfigResourceDto.fromJson(json),
      restartRequired: asStringList(json['restart_required']),
    );
  }
}

class AdvancedMediaConfigDto {
  const AdvancedMediaConfigDto({required this.allowedMinVideoFileSize});

  final int allowedMinVideoFileSize;

  factory AdvancedMediaConfigDto.fromJson(Map<String, dynamic> json) {
    return AdvancedMediaConfigDto(
      allowedMinVideoFileSize: asInt(json['allowed_min_video_file_size']),
    );
  }
}

class AdvancedSchedulerConfigDto {
  const AdvancedSchedulerConfigDto({
    required this.crons,
    required this.workerDefaultConcurrency,
  });

  static const List<String> cronKeys = <String>[
    'actor_subscription_sync',
    'subscribed_movie_auto_download',
    'download_task_sync',
    'download_task_auto_import',
    'movie_stats_sync',
    'media_file_hash_backfill',
    'media_file_scan',
    'media_thumbnail',
    'image_search_index',
    'movie_similarity_recompute',
    'moment_recommendation_generate',
    'daily_recommendation_generate',
    'activity_cleanup',
    'gfriends_filetree_refresh',
    'strm_export_sync',
    'movie_summary_backfill',
    'movie_translation',
  ];

  /// 较晚新增、旧版后端可能不下发的 Cron 键；解析缺失时回退为空串。
  static const Set<String> optionalCronKeys = <String>{
    'strm_export_sync',
    'movie_summary_backfill',
    'movie_translation',
  };

  final Map<String, String> crons;
  final int workerDefaultConcurrency;

  factory AdvancedSchedulerConfigDto.fromJson(Map<String, dynamic> json) {
    return AdvancedSchedulerConfigDto(
      crons: <String, String>{
        for (final key in cronKeys)
          key: optionalCronKeys.contains(key)
              ? (asStringOrNull(json['${key}_cron']) ?? '')
              : json['${key}_cron'] as String,
      },
      workerDefaultConcurrency: asInt(
        json['worker_default_concurrency'],
        fallback: 4,
      ),
    );
  }
}

class AdvancedLoggingConfigDto {
  const AdvancedLoggingConfigDto({required this.level});

  final String level;

  factory AdvancedLoggingConfigDto.fromJson(Map<String, dynamic> json) {
    return AdvancedLoggingConfigDto(
      level: asStringOrNull(json['level']) ?? 'INFO',
    );
  }
}

class OptionalServicesConfigDto {
  const OptionalServicesConfigDto({
    required this.qdrantEnabled,
    required this.imageSearchEnabled,
    required this.qdrantUrl,
    required this.qdrantApiKey,
    required this.inferenceUrl,
    required this.inferenceApiKey,
  });

  final bool qdrantEnabled;
  final bool imageSearchEnabled;
  final String qdrantUrl;
  final String qdrantApiKey;
  final String inferenceUrl;
  final String inferenceApiKey;

  /// 旧版后端不返回这两个 `enabled` 键，此时不展示可选服务配置卡片。
  static OptionalServicesConfigDto? fromJsonOrNull(
    Map<String, dynamic> values,
  ) {
    final qdrant = asMapOrNull(values['qdrant']);
    final image = asMapOrNull(values['image_search']);
    if (qdrant == null ||
        image == null ||
        !qdrant.containsKey('enabled') ||
        !image.containsKey('enabled')) {
      return null;
    }
    return OptionalServicesConfigDto.fromJson(values);
  }

  factory OptionalServicesConfigDto.fromJson(Map<String, dynamic> values) {
    final qdrant = asMap(values['qdrant']);
    final image = asMap(values['image_search']);
    return OptionalServicesConfigDto(
      qdrantEnabled: qdrant['enabled'] as bool,
      imageSearchEnabled: image['enabled'] as bool,
      qdrantUrl: asStringOrNull(qdrant['url']) ?? '',
      qdrantApiKey: asStringOrNull(qdrant['api_key']) ?? '',
      inferenceUrl: asStringOrNull(image['inference_base_url']) ?? '',
      inferenceApiKey: asStringOrNull(image['inference_api_key']) ?? '',
    );
  }
}

/// 元数据字段优先源的 6 个槽位及各自覆盖的后端字段声明。
enum MetadataFieldGroup {
  base('base', <String>{
    'release_date',
    'duration_minutes',
    'maker_name',
    'director_name',
    'series_name',
  }),
  title('title', <String>{'title'}),
  summary('summary', <String>{'summary'}),
  images('images', <String>{'cover_image', 'plot_images'}),
  actors('actors', <String>{'actors'}),
  tags('tags', <String>{'tags'});

  const MetadataFieldGroup(this.apiKey, this.fields);

  final String apiKey;
  final Set<String> fields;
}

class MetadataSourceDto {
  const MetadataSourceDto({
    required this.pluginId,
    required this.displayName,
    required this.supportsActorMovies,
    this.supportedNumberKinds,
    this.supportedPrefixes = const <String>[],
    this.excludedPrefixes = const <String>[],
    this.providedFields = allProvidedFields,
  });

  static const List<String> allProvidedFields = <String>[
    'title',
    'release_date',
    'duration_minutes',
    'cover_image',
    'summary',
    'maker_name',
    'director_name',
    'series_name',
    'actors',
    'tags',
    'plot_images',
  ];

  final String pluginId;
  final String displayName;

  /// null 表示后端版本还没有下发该能力字段。
  final bool? supportsActorMovies;

  /// null 表示不限制番号类别。
  final List<String>? supportedNumberKinds;
  final List<String> supportedPrefixes;
  final List<String> excludedPrefixes;
  final List<String> providedFields;

  bool supportsFieldGroup(MetadataFieldGroup group) {
    return providedFields.any(group.fields.contains);
  }

  factory MetadataSourceDto.fromJson(Map<String, dynamic> json) {
    final rawKinds = json['supported_number_kinds'];
    final rawProvidedFields = json['provided_fields'];
    return MetadataSourceDto(
      pluginId: asStringOrNull(json['plugin_id'], trim: true) ?? '',
      displayName: asStringOrNull(json['display_name'], trim: true) ?? '',
      supportsActorMovies: json.containsKey('supports_actor_movies')
          ? asBool(json['supports_actor_movies'])
          : null,
      supportedNumberKinds: rawKinds is List
          ? asStringList(rawKinds, trim: true)
          : null,
      supportedPrefixes: asStringList(json['supported_prefixes'], trim: true),
      excludedPrefixes: asStringList(json['excluded_prefixes'], trim: true),
      // 旧版后端缺失 provided_fields 时按全字段兼容。
      providedFields: rawProvidedFields is List
          ? asStringList(rawProvidedFields, trim: true)
          : allProvidedFields,
    );
  }
}

/// `GET/PUT /system/metadata-sources/field-priorities` 对应的 6 槽位优先源配置。
class MetadataFieldPrioritiesDto {
  const MetadataFieldPrioritiesDto({
    this.priorities = const <MetadataFieldGroup, List<String>>{},
  });

  final Map<MetadataFieldGroup, List<String>> priorities;

  List<String> pluginIdsFor(MetadataFieldGroup group) {
    return priorities[group] ?? const <String>[];
  }

  String? preferredPluginIdFor(MetadataFieldGroup group) {
    final ids = pluginIdsFor(group);
    return ids.isEmpty ? null : ids.first;
  }

  factory MetadataFieldPrioritiesDto.fromJson(Map<String, dynamic> json) {
    final raw = asMap(json['field_priorities']);
    return MetadataFieldPrioritiesDto(
      priorities: <MetadataFieldGroup, List<String>>{
        for (final group in MetadataFieldGroup.values)
          group: asStringList(raw[group.apiKey], trim: true),
      },
    );
  }

  Map<String, dynamic> toRequestJson() {
    return <String, dynamic>{
      'field_priorities': <String, List<String>>{
        for (final group in MetadataFieldGroup.values)
          group.apiKey: pluginIdsFor(group),
      },
    };
  }
}

class MetadataSourcesApi {
  const MetadataSourcesApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<MetadataSourceDto>> list() async {
    final response = await _apiClient.getList('/system/metadata-sources');
    return response.map(MetadataSourceDto.fromJson).toList();
  }

  Future<void> reorder(List<String> pluginIds) async {
    await _apiClient.put(
      '/system/metadata-sources/order',
      data: <String, dynamic>{'plugin_ids': pluginIds},
    );
  }

  Future<MetadataFieldPrioritiesDto> getFieldPriorities() async {
    final response = await _apiClient.get(
      '/system/metadata-sources/field-priorities',
    );
    return MetadataFieldPrioritiesDto.fromJson(response);
  }

  Future<MetadataFieldPrioritiesDto> updateFieldPriorities(
    MetadataFieldPrioritiesDto priorities,
  ) async {
    final response = await _apiClient.put(
      '/system/metadata-sources/field-priorities',
      data: priorities.toRequestJson(),
    );
    return MetadataFieldPrioritiesDto.fromJson(response);
  }
}

enum SystemLogRange {
  lastHour('1h'),
  last24Hours('24h'),
  last7Days('7d'),
  last30Days('30d');

  const SystemLogRange(this.apiValue);

  final String apiValue;
}

class SystemLogsApi {
  const SystemLogsApi({required ApiClient apiClient}) : _apiClient = apiClient;

  static const _downloadTimeout = Duration(minutes: 2);

  final ApiClient _apiClient;

  Future<Uint8List> downloadArchive({
    required SystemLogRange range,
    required bool redactSensitive,
  }) {
    return _apiClient.getBytes(
      '/system/logs/archive',
      queryParameters: <String, dynamic>{
        'range': range.apiValue,
        'redact_sensitive': redactSensitive,
      },
      receiveTimeout: _downloadTimeout,
    );
  }
}

Map<String, dynamic> _objectAt(
  Map<String, dynamic> json,
  String key, [
  String path = 'object',
]) {
  final value = json[key];
  if (value is! Map) {
    throw FormatException('$path missing "$key" object');
  }
  return Map<String, dynamic>.from(value);
}
