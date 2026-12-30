import 'package:sakuramedia/core/json/json_parse.dart';

/// 播放列表类型：后端按 `kind` 区分系统列表与用户列表。
abstract final class PlaylistKind {
  static const String custom = 'custom';

  /// 智能列表：成员由保存的筛选条件实时计算，不能手动增删。
  static const String smart = 'smart';

  /// 系统「最近播放」，播放影片时由后端自动触达维护。
  static const String recentlyPlayed = 'recently_played';

  /// 系统「收藏」，成员由用户在影片详情里手动增删。
  static const String favorites = 'favorites';
}

/// 播放列表与影片列表共用的分辨率筛选档位（按影片最高分辨率归入唯一档位）。
enum PlaylistResolutionFilter { k8k, k4k, k2k, f1080p, f720p, f480p, f360p }

extension PlaylistResolutionFilterX on PlaylistResolutionFilter {
  String get apiValue => switch (this) {
    PlaylistResolutionFilter.k8k => '8K',
    PlaylistResolutionFilter.k4k => '4K',
    PlaylistResolutionFilter.k2k => '2K',
    PlaylistResolutionFilter.f1080p => '1080P',
    PlaylistResolutionFilter.f720p => '720P',
    PlaylistResolutionFilter.f480p => '480P',
    PlaylistResolutionFilter.f360p => '360P',
  };

  String get label => apiValue;

  static PlaylistResolutionFilter? fromApiValue(String value) =>
      PlaylistResolutionFilter.values
          .where((filter) => filter.apiValue == value)
          .firstOrNull;
}

/// 智能片单的出演人数档位（不区分性别，按关联演员总数统计）。
enum PlaylistActorCountFilter { one, two, three, fourPlus }

extension PlaylistActorCountFilterX on PlaylistActorCountFilter {
  String get apiValue => switch (this) {
    PlaylistActorCountFilter.one => '1',
    PlaylistActorCountFilter.two => '2',
    PlaylistActorCountFilter.three => '3',
    PlaylistActorCountFilter.fourPlus => '4+',
  };

  static PlaylistActorCountFilter? fromApiValue(String value) =>
      PlaylistActorCountFilter.values
          .where((filter) => filter.apiValue == value)
          .firstOrNull;
}

/// 智能片单的出演女优订阅状态条件。
enum PlaylistActorSubscriptionFilter { all, subscribed, unsubscribed }

extension PlaylistActorSubscriptionFilterX on PlaylistActorSubscriptionFilter {
  String get apiValue => switch (this) {
    PlaylistActorSubscriptionFilter.all => 'all',
    PlaylistActorSubscriptionFilter.subscribed => 'subscribed',
    PlaylistActorSubscriptionFilter.unsubscribed => 'unsubscribed',
  };

  static PlaylistActorSubscriptionFilter fromApiValue(String value) =>
      switch (value) {
        'subscribed' => PlaylistActorSubscriptionFilter.subscribed,
        'unsubscribed' => PlaylistActorSubscriptionFilter.unsubscribed,
        _ => PlaylistActorSubscriptionFilter.all,
      };
}

class PlaylistDto {
  const PlaylistDto({
    required this.id,
    required this.name,
    required this.kind,
    required this.description,
    required this.isSystem,
    required this.isMutable,
    required this.isDeletable,
    required this.isSmart,
    this.smartFilter,
    required this.movieCount,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String kind;
  final String description;
  final bool isSystem;
  final bool isMutable;
  final bool isDeletable;
  final bool isSmart;
  final SmartPlaylistFilterDto? smartFilter;
  final int movieCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PlaylistDto.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] as String? ?? PlaylistKind.custom;
    return PlaylistDto(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      kind: kind,
      description: json['description'] as String? ?? '',
      isSystem: json['is_system'] as bool? ?? false,
      isMutable: json['is_mutable'] as bool? ?? false,
      isDeletable: json['is_deletable'] as bool? ?? false,
      isSmart: json['is_smart'] as bool? ?? kind == PlaylistKind.smart,
      smartFilter: asObjectOrNull(
        json['smart_filter'],
        SmartPlaylistFilterDto.fromJson,
      ),
      movieCount: json['movie_count'] as int? ?? 0,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

/// 智能列表保存的筛选快照（与后端 `smart_filter` 字段一一对应）。
class SmartPlaylistFilterDto {
  const SmartPlaylistFilterDto({
    this.statuses = const <String>[],
    this.statusMatch = 'or',
    this.watchStatuses = const <String>[],
    this.watchMatch = 'or',
    this.subtitleStatus = 'all',
    this.collectionType = 'all',
    this.numberSource = 'all',
    this.sort,
    this.years = const <int>[],
    this.releaseRecentDays,
    this.addedRecentDays,
    this.resolutions = const <String>[],
    this.tagIds = const <int>[],
    this.tagMatch = 'or',
    this.excludeTagIds = const <int>[],
    this.mediaTagIds = const <int>[],
    this.mediaTagMatch = 'or',
    this.actorIds = const <int>[],
    this.actorMatch = 'or',
    this.actorCounts = const <String>[],
    this.actorSubscription = 'all',
    this.makerNames = const <String>[],
    this.seriesIds = const <int>[],
    this.actorAgeMin,
    this.actorAgeMax,
    this.heatMin,
    this.heatMax,
  });

  final List<String> statuses;
  final String statusMatch;
  final List<String> watchStatuses;
  final String watchMatch;
  final String subtitleStatus;
  final String collectionType;
  final String numberSource;
  final String? sort;
  final List<int> years;
  final int? releaseRecentDays;
  final int? addedRecentDays;
  final List<String> resolutions;
  final List<int> tagIds;
  final String tagMatch;
  final List<int> excludeTagIds;
  final List<int> mediaTagIds;
  final String mediaTagMatch;
  final List<int> actorIds;
  final String actorMatch;
  final List<String> actorCounts;
  final String actorSubscription;
  final List<String> makerNames;
  final List<int> seriesIds;
  final int? actorAgeMin;
  final int? actorAgeMax;
  final int? heatMin;
  final int? heatMax;

  factory SmartPlaylistFilterDto.fromJson(Map<String, dynamic> json) {
    return SmartPlaylistFilterDto(
      statuses: _liftLegacyString(
        json['statuses'],
        legacyValue: json['status'],
        legacyAllValue: 'all',
      ),
      statusMatch: json['status_match'] as String? ?? 'or',
      watchStatuses: _liftLegacyString(
        json['watch_statuses'],
        legacyValue: json['watch_status'],
        legacyAllValue: 'all',
      ),
      watchMatch: json['watch_match'] as String? ?? 'or',
      subtitleStatus: json['subtitle_status'] as String? ?? 'all',
      collectionType: json['collection_type'] as String? ?? 'all',
      numberSource: json['number_source'] as String? ?? 'all',
      sort: json['sort'] as String?,
      years: _intListFromJson(json['years']),
      releaseRecentDays: asIntOrNull(json['release_recent_days']),
      addedRecentDays: asIntOrNull(json['added_recent_days']),
      resolutions: _liftLegacyString(
        json['resolutions'],
        legacyValue: json['resolution'],
      ),
      tagIds: _intListFromJson(json['tag_ids']),
      tagMatch: json['tag_match'] as String? ?? 'or',
      excludeTagIds: _intListFromJson(json['exclude_tag_ids']),
      mediaTagIds: _intListFromJson(json['media_tag_ids']),
      mediaTagMatch: json['media_tag_match'] as String? ?? 'or',
      actorIds: _intListFromJson(json['actor_ids']),
      actorMatch: json['actor_match'] as String? ?? 'or',
      actorCounts: asStringList(json['actor_counts']),
      actorSubscription: json['actor_subscription'] as String? ?? 'all',
      makerNames: asStringList(json['maker_names']),
      seriesIds: _intListFromJson(json['series_ids']),
      actorAgeMin: asIntOrNull(json['actor_age_min']),
      actorAgeMax: asIntOrNull(json['actor_age_max']),
      heatMin: asIntOrNull(json['heat_min']),
      heatMax: asIntOrNull(json['heat_max']),
    );
  }
}

class UpdatePlaylistPayload {
  const UpdatePlaylistPayload({this.name, this.description, this.filter});

  final String? name;
  final String? description;
  final Map<String, dynamic>? filter;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (filter != null) 'filter': filter,
    };
  }
}

class PlaylistMovieBatchAddSkippedItemDto {
  const PlaylistMovieBatchAddSkippedItemDto({
    required this.movieNumber,
    required this.reason,
  });

  final String movieNumber;
  final String reason;

  factory PlaylistMovieBatchAddSkippedItemDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return PlaylistMovieBatchAddSkippedItemDto(
      movieNumber: json['movie_number'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
    );
  }
}

class PlaylistMovieBatchAddResultDto {
  const PlaylistMovieBatchAddResultDto({
    required this.requestedCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.skipped,
  });

  final int requestedCount;
  final int updatedCount;
  final int skippedCount;
  final List<PlaylistMovieBatchAddSkippedItemDto> skipped;

  factory PlaylistMovieBatchAddResultDto.fromJson(Map<String, dynamic> json) {
    return PlaylistMovieBatchAddResultDto(
      requestedCount: asInt(json['requested_count']),
      updatedCount: asInt(json['updated_count']),
      skippedCount: asInt(json['skipped_count']),
      skipped: asObjectList(
        json['skipped'],
        PlaylistMovieBatchAddSkippedItemDto.fromJson,
      ),
    );
  }
}

List<int> _intListFromJson(dynamic value) {
  if (value is! List) return const <int>[];
  return [for (final item in value) ?asIntOrNull(item)];
}

/// 优先读新列表字段；旧快照只有单值时回退成单元素列表。
List<String> _liftLegacyString(
  dynamic value, {
  dynamic legacyValue,
  String? legacyAllValue,
}) {
  final list = asStringList(value);
  if (list.isNotEmpty) {
    return list;
  }
  if (legacyValue is String &&
      legacyValue.isNotEmpty &&
      legacyValue != legacyAllValue) {
    return <String>[legacyValue];
  }
  return const <String>[];
}
