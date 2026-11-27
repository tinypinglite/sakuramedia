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
    required this.downloads,
    required this.logging,
  });

  final OptionalServicesConfigDto? optionalServices;
  final AdvancedMediaConfigDto media;
  final AdvancedSchedulerConfigDto scheduler;
  final AdvancedDownloadsConfigDto downloads;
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
      downloads: AdvancedDownloadsConfigDto.fromJson(
        _objectAt(values, 'downloads', '/config values'),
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
      restartRequired: List<String>.unmodifiable(
        asStringList(json['restart_required']),
      ),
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

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'allowed_min_video_file_size': allowedMinVideoFileSize,
    };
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
  ];

  final Map<String, String> crons;
  final int workerDefaultConcurrency;

  factory AdvancedSchedulerConfigDto.fromJson(Map<String, dynamic> json) {
    return AdvancedSchedulerConfigDto(
      crons: Map<String, String>.unmodifiable(<String, String>{
        for (final key in cronKeys) key: json['${key}_cron'] as String,
      }),
      workerDefaultConcurrency: asInt(
        json['worker_default_concurrency'],
        fallback: 4,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'worker_default_concurrency': workerDefaultConcurrency,
      for (final entry in crons.entries) '${entry.key}_cron': entry.value,
    };
  }
}

class AdvancedDownloadsConfigDto {
  const AdvancedDownloadsConfigDto({
    required this.subscriptionSearchFreshDays,
    required this.subscriptionSearchStaleAttemptLimit,
  });

  final int subscriptionSearchFreshDays;
  final int subscriptionSearchStaleAttemptLimit;

  factory AdvancedDownloadsConfigDto.fromJson(Map<String, dynamic> json) {
    return AdvancedDownloadsConfigDto(
      subscriptionSearchFreshDays: asInt(
        json['subscription_search_fresh_days'],
      ),
      subscriptionSearchStaleAttemptLimit: asInt(
        json['subscription_search_stale_attempt_limit'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'subscription_search_fresh_days': subscriptionSearchFreshDays,
      'subscription_search_stale_attempt_limit':
          subscriptionSearchStaleAttemptLimit,
    };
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

  Map<String, dynamic> toJson() => <String, dynamic>{'level': level};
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

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'qdrant': <String, dynamic>{
        'enabled': qdrantEnabled,
        'url': qdrantUrl,
        'api_key': qdrantApiKey,
      },
      'image_search': <String, dynamic>{
        'enabled': imageSearchEnabled,
        'inference_base_url': inferenceUrl,
        'inference_api_key': inferenceApiKey,
      },
    };
  }
}

class MetadataSourceDto {
  const MetadataSourceDto({
    required this.pluginId,
    required this.displayName,
    required this.supportsActorMovies,
  });

  final String pluginId;
  final String displayName;

  /// null 表示后端版本还没有下发该能力字段。
  final bool? supportsActorMovies;

  factory MetadataSourceDto.fromJson(Map<String, dynamic> json) {
    return MetadataSourceDto(
      pluginId: asStringOrNull(json['plugin_id'], trim: true) ?? '',
      displayName: asStringOrNull(json['display_name'], trim: true) ?? '',
      supportsActorMovies: json.containsKey('supports_actor_movies')
          ? asBool(json['supports_actor_movies'])
          : null,
    );
  }
}

class MetadataSourcesApi {
  const MetadataSourcesApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<MetadataSourceDto>> list() async {
    final response = await _apiClient.getList('/system/metadata-sources');
    return response.map(MetadataSourceDto.fromJson).toList(growable: false);
  }

  Future<void> reorder(List<String> pluginIds) async {
    await _apiClient.put(
      '/system/metadata-sources/order',
      data: <String, dynamic>{'plugin_ids': pluginIds},
    );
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
