import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/localized_text.dart';
import 'package:sakuramedia/core/json/json_parse.dart';

enum PluginTestCapability {
  metadata,
  stats,
  reviews;

  String get wireValue => switch (this) {
    PluginTestCapability.metadata => 'metadata',
    PluginTestCapability.stats => 'stats',
    PluginTestCapability.reviews => 'reviews',
  };

  static PluginTestCapability? tryParse(String value) {
    return switch (value) {
      'metadata' => PluginTestCapability.metadata,
      'stats' => PluginTestCapability.stats,
      'reviews' => PluginTestCapability.reviews,
      _ => null,
    };
  }
}

enum PluginTestStatus {
  ok,
  empty,
  failed;

  static PluginTestStatus fromWire(String? value) {
    return switch (value) {
      'ok' => PluginTestStatus.ok,
      'empty' => PluginTestStatus.empty,
      _ => PluginTestStatus.failed,
    };
  }
}

/// `GET /system/plugins` 列表项。
class PluginSummaryDto {
  const PluginSummaryDto({
    required this.pluginId,
    required this.displayName,
    required this.version,
    required this.hostApiVersion,
    required this.enabled,
    required this.loadStatus,
    this.loadError,
    this.releaseApiUrl,
    this.testCapabilities = const <PluginTestCapability>[],
    this.testMovieNumber,
  });

  final String pluginId;
  final String displayName;
  final String version;
  final int hostApiVersion;
  final bool enabled;
  final String loadStatus;
  final String? loadError;
  final String? releaseApiUrl;
  final List<PluginTestCapability> testCapabilities;
  final String? testMovieNumber;

  factory PluginSummaryDto.fromJson(Map<String, dynamic> json) {
    return PluginSummaryDto(
      pluginId: asStringOrNull(json['plugin_id']) ?? '',
      displayName: asStringOrNull(json['display_name']) ?? '',
      version: asStringOrNull(json['version']) ?? '',
      hostApiVersion: asInt(json['host_api_version']),
      enabled: json['enabled'] == true,
      loadStatus: asStringOrNull(json['load_status']) ?? 'ok',
      loadError: asStringOrNull(json['load_error']),
      releaseApiUrl: asStringOrNull(json['release_api_url'], trim: true),
      testCapabilities: <PluginTestCapability>[
        for (final value in asStringList(json['test_capabilities']))
          ?PluginTestCapability.tryParse(value),
      ],
      testMovieNumber: asStringOrNull(json['test_movie_number'], trim: true),
    );
  }

  PluginSummaryDto copyWith({String? version}) {
    return PluginSummaryDto(
      pluginId: pluginId,
      displayName: displayName,
      version: version ?? this.version,
      hostApiVersion: hostApiVersion,
      enabled: enabled,
      loadStatus: loadStatus,
      loadError: loadError,
      releaseApiUrl: releaseApiUrl,
      testCapabilities: testCapabilities,
      testMovieNumber: testMovieNumber,
    );
  }
}

/// GitHub Release 中可供安装的插件更新。
class PluginReleaseUpdate {
  const PluginReleaseUpdate({
    required this.version,
    required this.notes,
    required this.assetUrl,
    required this.assetFileName,
    this.sha256,
  });

  final String version;
  final String notes;
  final String assetUrl;
  final String assetFileName;
  final String? sha256;
}

/// 插件私有配置接口的响应（`plugins.settings.<plugin_id>`）。
class PluginSettingsDto {
  const PluginSettingsDto({
    required this.settings,
    this.schema,
    this.defaults = const {},
  });

  final Map<String, dynamic> settings;
  final Map<String, dynamic>? schema;
  final Map<String, dynamic> defaults;

  factory PluginSettingsDto.fromJson(Map<String, dynamic> json) {
    return PluginSettingsDto(
      settings: asMap(json['settings']),
      schema: asMapOrNull(json['schema']),
      defaults: asMap(json['defaults']),
    );
  }
}

class PluginTestMetadataSummaryDto {
  const PluginTestMetadataSummaryDto({
    required this.movieNumber,
    required this.title,
    required this.releaseDate,
    required this.durationMinutes,
    required this.actorCount,
    required this.tagCount,
    required this.imageCount,
    this.sourceUrl,
  });

  final String movieNumber;
  final String title;
  final DateTime? releaseDate;
  final int durationMinutes;
  final int actorCount;
  final int tagCount;
  final int imageCount;
  final String? sourceUrl;

  factory PluginTestMetadataSummaryDto.fromJson(Map<String, dynamic> json) {
    return PluginTestMetadataSummaryDto(
      movieNumber: asStringOrNull(json['movie_number']) ?? '',
      title: asStringOrNull(json['title']) ?? '',
      releaseDate: DateTime.tryParse(
        asStringOrNull(json['release_date'], trim: true) ?? '',
      ),
      durationMinutes: asIntOrNull(json['duration_minutes']) ?? 0,
      actorCount: asIntOrNull(json['actor_count']) ?? 0,
      tagCount: asIntOrNull(json['tag_count']) ?? 0,
      imageCount: asIntOrNull(json['image_count']) ?? 0,
      sourceUrl: asStringOrNull(json['source_url'], trim: true),
    );
  }
}

class PluginTestStatsSummaryDto {
  const PluginTestStatsSummaryDto({
    required this.heat,
    required this.fieldCount,
    required this.values,
  });

  final int heat;
  final int fieldCount;
  final Map<String, dynamic> values;

  factory PluginTestStatsSummaryDto.fromJson(Map<String, dynamic> json) {
    return PluginTestStatsSummaryDto(
      heat: asIntOrNull(json['heat']) ?? 0,
      fieldCount: asIntOrNull(json['field_count']) ?? 0,
      values: asMap(json['values']),
    );
  }
}

class PluginTestReviewsSummaryDto {
  const PluginTestReviewsSummaryDto({
    required this.itemCount,
    this.firstUsername,
    this.firstExcerpt,
  });

  final int itemCount;
  final String? firstUsername;
  final String? firstExcerpt;

  factory PluginTestReviewsSummaryDto.fromJson(Map<String, dynamic> json) {
    return PluginTestReviewsSummaryDto(
      itemCount: asIntOrNull(json['item_count']) ?? 0,
      firstUsername: asStringOrNull(json['first_username'], trim: true),
      firstExcerpt: asStringOrNull(json['first_excerpt'], trim: true),
    );
  }
}

class PluginTestResultDto {
  const PluginTestResultDto({
    required this.capability,
    required this.status,
    required this.movieNumber,
    required this.durationMs,
    this.metadata,
    this.stats,
    this.reviews,
    this.errorType,
    this.errorMessage,
  });

  final PluginTestCapability capability;
  final PluginTestStatus status;
  final String movieNumber;
  final int durationMs;
  final PluginTestMetadataSummaryDto? metadata;
  final PluginTestStatsSummaryDto? stats;
  final PluginTestReviewsSummaryDto? reviews;
  final String? errorType;
  final String? errorMessage;

  factory PluginTestResultDto.fromJson(Map<String, dynamic> json) {
    final capability =
        PluginTestCapability.tryParse(
          asStringOrNull(json['capability'], trim: true) ?? '',
        ) ??
        PluginTestCapability.metadata;
    return PluginTestResultDto(
      capability: capability,
      status: PluginTestStatus.fromWire(
        asStringOrNull(json['status'], trim: true),
      ),
      movieNumber: asStringOrNull(json['movie_number']) ?? '',
      durationMs: asIntOrNull(json['duration_ms']) ?? 0,
      metadata: asObjectOrNull(
        json['metadata'],
        PluginTestMetadataSummaryDto.fromJson,
      ),
      stats: asObjectOrNull(json['stats'], PluginTestStatsSummaryDto.fromJson),
      reviews: asObjectOrNull(
        json['reviews'],
        PluginTestReviewsSummaryDto.fromJson,
      ),
      errorType: asStringOrNull(json['error_type'], trim: true),
      errorMessage: asStringOrNull(json['error_message'], trim: true),
    );
  }
}

/// `/system/plugins/bindings` 中的互动数字段描述。
class PluginStatsFieldDto {
  const PluginStatsFieldDto({
    required this.key,
    required this.label,
    required this.valueType,
    this.min = 0,
    this.max,
    this.unit,
  });

  final String key;
  final String label;
  final String valueType;
  final num min;
  final num? max;
  final String? unit;

  factory PluginStatsFieldDto.fromJson(Map<String, dynamic> json) {
    return PluginStatsFieldDto(
      key: asStringOrNull(json['key'], trim: true) ?? '',
      label: asStringOrNull(json['label'], trim: true) ?? '',
      valueType: asStringOrNull(json['value_type'], trim: true) ?? 'int',
      min: asDoubleOrNull(json['min']) ?? 0,
      max: asDoubleOrNull(json['max']),
      unit: asStringOrNull(json['unit'], trim: true),
    );
  }
}

class PluginBindingSourceDto {
  const PluginBindingSourceDto({
    required this.pluginId,
    required this.displayName,
  });

  final String pluginId;
  final String displayName;

  factory PluginBindingSourceDto.fromJson(Map<String, dynamic> json) {
    return PluginBindingSourceDto(
      pluginId: asStringOrNull(json['plugin_id'], trim: true) ?? '',
      displayName: asStringOrNull(json['display_name'], trim: true) ?? '',
    );
  }
}

class PluginBindingsDto {
  const PluginBindingsDto({
    this.statsSource,
    this.reviewSource,
    this.statsSourceAvailable = false,
    this.reviewSourceAvailable = false,
    this.statsSourceDisplayName,
    this.reviewSourceDisplayName,
    this.statsFields = const <PluginStatsFieldDto>[],
    this.heatVersion,
    this.availableStatsSources = const <PluginBindingSourceDto>[],
    this.availableReviewSources = const <PluginBindingSourceDto>[],
    this.pendingRestart = const <String>[],
  });

  final String? statsSource;
  final String? reviewSource;
  final bool statsSourceAvailable;
  final bool reviewSourceAvailable;
  final String? statsSourceDisplayName;
  final String? reviewSourceDisplayName;
  final List<PluginStatsFieldDto> statsFields;
  final String? heatVersion;
  final List<PluginBindingSourceDto> availableStatsSources;
  final List<PluginBindingSourceDto> availableReviewSources;
  final List<String> pendingRestart;

  PluginStatsFieldDto? fieldForKey(String key) {
    for (final field in statsFields) {
      if (field.key == key) {
        return field;
      }
    }
    return null;
  }

  factory PluginBindingsDto.fromJson(Map<String, dynamic> json) {
    return PluginBindingsDto(
      statsSource: asStringOrNull(json['stats_source'], trim: true),
      reviewSource: asStringOrNull(json['review_source'], trim: true),
      statsSourceAvailable: json['stats_source_available'] == true,
      reviewSourceAvailable: json['review_source_available'] == true,
      statsSourceDisplayName: asStringOrNull(
        json['stats_source_display_name'],
        trim: true,
      ),
      reviewSourceDisplayName: asStringOrNull(
        json['review_source_display_name'],
        trim: true,
      ),
      statsFields: asObjectList(
        json['stats_fields'],
        PluginStatsFieldDto.fromJson,
      ),
      heatVersion: asStringOrNull(json['heat_version'], trim: true),
      availableStatsSources: asObjectList(
        json['available_stats_sources'],
        PluginBindingSourceDto.fromJson,
      ),
      availableReviewSources: asObjectList(
        json['available_review_sources'],
        PluginBindingSourceDto.fromJson,
      ),
      pendingRestart: asStringList(json['pending_restart']),
    );
  }
}

/// 插件市场索引（`index.json`）整体结构。
class PluginMarketCatalogDto {
  const PluginMarketCatalogDto({
    required this.schemaVersion,
    this.updatedAt,
    required this.plugins,
  });

  final int schemaVersion;
  final DateTime? updatedAt;
  final List<PluginMarketItemDto> plugins;

  factory PluginMarketCatalogDto.fromJson(Map<String, dynamic> json) {
    return PluginMarketCatalogDto(
      schemaVersion: asInt(json['schema_version']),
      updatedAt: asDateTime(json['updated_at']),
      plugins: asObjectList(json['plugins'], PluginMarketItemDto.fromJson),
    );
  }
}

/// 插件市场索引中的单个插件条目。
class PluginMarketItemDto {
  const PluginMarketItemDto({
    required this.pluginId,
    required this.displayName,
    required this.description,
    required this.author,
    required this.repo,
    this.homepage,
    this.iconUrl,
    this.categories = const <String>[],
    this.official = false,
    this.latest,
    this.displayNameI18n = const <String, String>{},
    this.descriptionI18n = const <String, String>{},
  });

  final String pluginId;
  final String displayName;
  final String description;
  final String author;
  final String repo;
  final String? homepage;
  final String? iconUrl;
  final List<String> categories;
  final bool official;
  final PluginMarketReleaseDto? latest;

  /// 展示名的多语言翻译（键为语言标签）；缺失时回退 [displayName]。
  final Map<String, String> displayNameI18n;

  /// 简介的多语言翻译（键为语言标签）；缺失时回退 [description]。
  final Map<String, String> descriptionI18n;

  /// 项目主页地址：`homepage` 合法时优先，否则回退 GitHub 仓库地址。
  ///
  /// 两者都不可用时返回 `null`，调用方据此隐藏入口。
  String? get homepageUrl {
    final home = homepage;
    if (home != null && _isHttpUrl(home)) {
      return home;
    }
    if (repo.isEmpty) {
      return null;
    }
    return 'https://github.com/$repo';
  }

  factory PluginMarketItemDto.fromJson(Map<String, dynamic> json) {
    return PluginMarketItemDto(
      pluginId: asStringOrNull(json['plugin_id'], trim: true) ?? '',
      displayName: asStringOrNull(json['display_name'], trim: true) ?? '',
      description: asStringOrNull(json['description'], trim: true) ?? '',
      author: asStringOrNull(json['author'], trim: true) ?? '',
      repo: asStringOrNull(json['repo'], trim: true) ?? '',
      homepage: asStringOrNull(json['homepage'], trim: true),
      iconUrl: asStringOrNull(json['icon'], trim: true),
      categories: asStringList(json['categories'], trim: true),
      official: json['official'] == true,
      displayNameI18n: asStringMap(json['display_name_i18n'], trim: true),
      descriptionI18n: asStringMap(json['description_i18n'], trim: true),
      latest: asObjectOrNull(json['latest'], PluginMarketReleaseDto.fromJson),
    );
  }
}

/// 市场条目的展示文案：按当前语言解析名称与简介，缺失时回退索引里的原文。
extension PluginMarketItemDisplay on PluginMarketItemDto {
  /// 当前语言下的插件名。
  String localizedDisplayName(AppLanguage language) => resolveLocalizedText(
    translations: displayNameI18n,
    fallback: displayName,
    language: language,
  );

  /// 当前语言下的插件简介。
  String localizedDescription(AppLanguage language) => resolveLocalizedText(
    translations: descriptionI18n,
    fallback: description,
    language: language,
  );

  /// 搜索可命中的全部文案变体：各语言的名称与简介。
  ///
  /// 关键词过滤不依赖当前语言，切换界面语言后无需重新拉取索引也能搜到。
  Iterable<String> get searchTexts => <String>[
    displayName,
    description,
    ...displayNameI18n.values,
    ...descriptionI18n.values,
  ];
}

/// 市场索引中插件的最新 Release 信息（由索引仓库自动同步）。
class PluginMarketReleaseDto {
  const PluginMarketReleaseDto({
    required this.version,
    required this.hostApiVersion,
    required this.downloadUrl,
    this.sha256,
    this.publishedAt,
  });

  final String version;
  final int hostApiVersion;
  final String downloadUrl;
  final String? sha256;
  final DateTime? publishedAt;

  factory PluginMarketReleaseDto.fromJson(Map<String, dynamic> json) {
    return PluginMarketReleaseDto(
      version: asStringOrNull(json['version'], trim: true) ?? '',
      hostApiVersion: asInt(json['host_api_version']),
      downloadUrl: asStringOrNull(json['download_url'], trim: true) ?? '',
      sha256: asStringOrNull(json['sha256'], trim: true),
      publishedAt: asDateTime(json['published_at']),
    );
  }
}

bool _isHttpUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
}
