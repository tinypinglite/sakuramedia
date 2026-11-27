import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';

/// 最近浏览的实体类型：与后端 `view_history.entity_type` 一一对应。
enum RecentViewEntityType {
  movie,
  actor;

  String get apiValue => switch (this) {
    RecentViewEntityType.movie => 'movie',
    RecentViewEntityType.actor => 'actor',
  };

  static RecentViewEntityType? tryParse(String? value) => switch (value) {
    'movie' => RecentViewEntityType.movie,
    'actor' => RecentViewEntityType.actor,
    _ => null,
  };
}

/// 一条浏览记录：直接复用影片/女优的标准列表资源，卡片组件无需另建模型。
class RecentViewEntryDto {
  const RecentViewEntryDto({
    required this.entityType,
    required this.viewedAt,
    this.movie,
    this.actor,
  });

  final RecentViewEntityType entityType;
  final DateTime viewedAt;
  final MovieListItemDto? movie;
  final ActorListItemDto? actor;

  RecentViewEntryDto copyWith({
    MovieListItemDto? movie,
    ActorListItemDto? actor,
  }) {
    return RecentViewEntryDto(
      entityType: entityType,
      viewedAt: viewedAt,
      movie: movie ?? this.movie,
      actor: actor ?? this.actor,
    );
  }

  /// 类型未知、时间非法或与类型不匹配的主体缺失时丢弃，避免污染列表。
  static RecentViewEntryDto? tryFromJson(Map<String, dynamic> json) {
    final entityType = RecentViewEntityType.tryParse(
      json['entity_type'] as String?,
    );
    final viewedAt = DateTime.tryParse(json['viewed_at'] as String? ?? '');
    if (entityType == null || viewedAt == null) {
      return null;
    }
    return switch (entityType) {
      RecentViewEntityType.movie => switch (json['movie']) {
        final Map<String, dynamic> movieJson => RecentViewEntryDto(
          entityType: entityType,
          viewedAt: viewedAt,
          movie: MovieListItemDto.fromJson(movieJson),
        ),
        _ => null,
      },
      RecentViewEntityType.actor => switch (json['actor']) {
        final Map<String, dynamic> actorJson => RecentViewEntryDto(
          entityType: entityType,
          viewedAt: viewedAt,
          actor: ActorListItemDto.fromJson(actorJson),
        ),
        _ => null,
      },
    };
  }
}

class RecentViewsApi {
  const RecentViewsApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// 后端保留上限；一次拉全量，区块取前几条、更多页列全。
  static const int _listLimit = 200;

  Future<void> record({
    required RecentViewEntityType entityType,
    required int entityId,
  }) {
    return _apiClient.postNoContent(
      '/view-history',
      data: <String, dynamic>{
        'entity_type': entityType.apiValue,
        'entity_id': entityId,
      },
    );
  }

  Future<List<RecentViewEntryDto>> list() async {
    final response = await _apiClient.get(
      '/view-history',
      queryParameters: <String, dynamic>{'limit': _listLimit},
    );
    final items = response['items'];
    if (items is! List) {
      return const <RecentViewEntryDto>[];
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(RecentViewEntryDto.tryFromJson)
        .whereType<RecentViewEntryDto>()
        .toList(growable: false);
  }
}
