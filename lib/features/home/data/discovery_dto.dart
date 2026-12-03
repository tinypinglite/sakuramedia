import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';

class DailyRecommendationMovieDto {
  const DailyRecommendationMovieDto({
    required this.movie,
    required this.rank,
    this.reasonTexts = const <String>[],
    this.reasonCodes = const <String>[],
  });

  final MovieListItemDto movie;
  final int rank;
  final List<String> reasonTexts;
  final List<String> reasonCodes;

  factory DailyRecommendationMovieDto.fromJson(Map<String, dynamic> json) {
    return DailyRecommendationMovieDto(
      movie: MovieListItemDto.fromJson(json),
      rank: asInt(json['rank']),
      reasonTexts: asStringList(json['reason_texts'], trim: true),
      reasonCodes: asStringList(json['reason_codes'], trim: true),
    );
  }
}

enum RoamScope {
  all('all'),
  playable('playable');

  const RoamScope(this.apiValue);
  final String apiValue;

  static RoamScope fromApiValue(String? value) => switch (value) {
    'playable' => RoamScope.playable,
    _ => RoamScope.all,
  };
}

class RoamShelfDto {
  const RoamShelfDto({
    required this.shelfKey,
    required this.shelfType,
    required this.title,
    required this.subtitle,
    this.anchorType,
    this.anchorId,
    this.anchorLabel,
    required this.items,
  });

  final String shelfKey;
  final String shelfType;
  final String title;
  final String subtitle;
  final String? anchorType;
  final int? anchorId;
  final String? anchorLabel;
  final List<MovieListItemDto> items;

  RoamShelfDto copyWith({List<MovieListItemDto>? items}) {
    return RoamShelfDto(
      shelfKey: shelfKey,
      shelfType: shelfType,
      title: title,
      subtitle: subtitle,
      anchorType: anchorType,
      anchorId: anchorId,
      anchorLabel: anchorLabel,
      items: items ?? this.items,
    );
  }

  factory RoamShelfDto.fromJson(Map<String, dynamic> json) {
    return RoamShelfDto(
      shelfKey: asStringOrNull(json['shelf_key']) ?? '',
      shelfType: asStringOrNull(json['shelf_type']) ?? '',
      title: asStringOrNull(json['title'], trim: true) ?? '',
      subtitle: asStringOrNull(json['subtitle'], trim: true) ?? '',
      anchorType: asStringOrNull(json['anchor_type'], trim: true),
      anchorId: asIntOrNull(json['anchor_id']),
      anchorLabel: asStringOrNull(json['anchor_label'], trim: true),
      items: asObjectList(json['items'], MovieListItemDto.fromJson),
    );
  }
}

class RoamResponseDto {
  const RoamResponseDto({
    required this.seed,
    required this.scope,
    required this.excludeWatched,
    required this.preferNewFaces,
    required this.shelves,
  });

  final int seed;
  final RoamScope scope;
  final bool excludeWatched;
  final bool preferNewFaces;
  final List<RoamShelfDto> shelves;

  factory RoamResponseDto.fromJson(Map<String, dynamic> json) {
    return RoamResponseDto(
      seed: asInt(json['seed']),
      scope: RoamScope.fromApiValue(asStringOrNull(json['scope'])),
      excludeWatched: asBool(json['exclude_watched']),
      preferNewFaces: asBool(json['prefer_new_faces']),
      shelves: asObjectList(json['shelves'], RoamShelfDto.fromJson),
    );
  }
}

/// 热门女优的新片推荐；影片卡片字段直接复用 [MovieListItemDto]。
class HotActressReleaseMovieDto {
  const HotActressReleaseMovieDto({
    required this.movie,
    required this.hotActressName,
  });

  final MovieListItemDto movie;
  final String hotActressName;

  HotActressReleaseMovieDto copyWith({MovieListItemDto? movie}) {
    return HotActressReleaseMovieDto(
      movie: movie ?? this.movie,
      hotActressName: hotActressName,
    );
  }

  factory HotActressReleaseMovieDto.fromJson(Map<String, dynamic> json) {
    final hotActress = asMapOrNull(json['hot_actress']);
    return HotActressReleaseMovieDto(
      movie: MovieListItemDto.fromJson(json),
      hotActressName:
          hotActress?['display_name'] as String? ??
          hotActress?['name'] as String? ??
          '',
    );
  }
}

class MomentRecommendationPageDto {
  const MomentRecommendationPageDto({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<MomentRecommendationDto> items;
  final int page;
  final int pageSize;
  final int total;

  factory MomentRecommendationPageDto.fromJson(Map<String, dynamic> json) {
    final page = PaginatedResponseDto<MomentRecommendationDto>.fromJson(
      json,
      MomentRecommendationDto.fromJson,
    );
    return MomentRecommendationPageDto(
      items: page.items,
      page: page.page,
      pageSize: page.pageSize,
      total: page.total,
    );
  }
}

class MomentRecommendationDto {
  const MomentRecommendationDto({
    required this.recommendationId,
    required this.rank,
    required this.score,
    required this.reason,
    required this.mediaId,
    required this.thumbnailId,
    required this.offsetSeconds,
    required this.image,
    required this.movie,
  });

  final int recommendationId;
  final int rank;
  final double score;
  final String reason;
  final int mediaId;
  final int thumbnailId;
  final int offsetSeconds;
  final MovieImageDto? image;
  final MovieListItemDto movie;

  factory MomentRecommendationDto.fromJson(Map<String, dynamic> json) {
    return MomentRecommendationDto(
      recommendationId: asInt(json['recommendation_id']),
      rank: asInt(json['rank']),
      score: asDoubleOrNull(json['score']) ?? 0,
      reason: json['reason'] as String? ?? '',
      mediaId: asInt(json['media_id']),
      thumbnailId: asInt(json['thumbnail_id']),
      offsetSeconds: asInt(json['offset_seconds']),
      image: movieImageFromJson(json['image']),
      movie: MovieListItemDto.fromJson(asMap(json['movie'])),
    );
  }
}

/// 推荐时刻 DTO → 时刻列表项 ViewModel（供预览浮层 / 播放跳转复用）。
extension MomentRecommendationMomentItem on MomentRecommendationDto {
  MomentListItem toMomentListItem() {
    return MomentListItem(
      pointId: recommendationId,
      mediaId: mediaId,
      movieNumber: movie.movieNumber,
      thumbnailId: thumbnailId,
      offsetSeconds: offsetSeconds,
      image: image,
    );
  }
}

/// 口味画像里的女优条目：复用女优列表 DTO，并带上命中影片数。
class TasteProfileActressDto {
  const TasteProfileActressDto({
    required this.actor,
    required this.matchedMovieCount,
  });

  final ActorListItemDto actor;
  final int matchedMovieCount;

  TasteProfileActressDto copyWith({ActorListItemDto? actor}) {
    return TasteProfileActressDto(
      actor: actor ?? this.actor,
      matchedMovieCount: matchedMovieCount,
    );
  }

  factory TasteProfileActressDto.fromJson(Map<String, dynamic> json) {
    return TasteProfileActressDto(
      actor: ActorListItemDto.fromJson(asMap(json['actor'])),
      matchedMovieCount: asInt(json['matched_movie_count']),
    );
  }
}

/// 口味画像里的标签条目。
class TasteProfileTagDto {
  const TasteProfileTagDto({
    required this.tagId,
    required this.name,
    required this.matchedMovieCount,
  });

  final int tagId;
  final String name;
  final int matchedMovieCount;

  factory TasteProfileTagDto.fromJson(Map<String, dynamic> json) {
    return TasteProfileTagDto(
      tagId: asInt(json['tag_id']),
      name: asStringOrNull(json['name'], trim: true) ?? '',
      matchedMovieCount: asInt(json['matched_movie_count']),
    );
  }
}

/// 后端 `GET /taste-profile` 的响应：分组在解析时冻结，订阅变更只原地翻状态。
class TasteProfileDto {
  const TasteProfileDto({
    required this.sampleMovieCount,
    required this.subscribedActresses,
    required this.unsubscribedActresses,
    required this.tags,
  });

  final int sampleMovieCount;
  final List<TasteProfileActressDto> subscribedActresses;
  final List<TasteProfileActressDto> unsubscribedActresses;
  final List<TasteProfileTagDto> tags;

  bool get hasContent =>
      subscribedActresses.isNotEmpty ||
      unsubscribedActresses.isNotEmpty ||
      tags.isNotEmpty;

  TasteProfileDto applySubscription({
    required int actorId,
    required bool isSubscribed,
  }) {
    return TasteProfileDto(
      sampleMovieCount: sampleMovieCount,
      subscribedActresses: _withSubscription(
        subscribedActresses,
        actorId: actorId,
        isSubscribed: isSubscribed,
      ),
      unsubscribedActresses: _withSubscription(
        unsubscribedActresses,
        actorId: actorId,
        isSubscribed: isSubscribed,
      ),
      tags: tags,
    );
  }

  factory TasteProfileDto.fromJson(Map<String, dynamic> json) {
    final ranked = asObjectList(
      json['actresses'],
      TasteProfileActressDto.fromJson,
    );
    return TasteProfileDto(
      sampleMovieCount: asInt(json['sample_movie_count']),
      subscribedActresses: ranked
          .where((item) => item.actor.isSubscribed)
          .toList(),
      unsubscribedActresses: asObjectList(
        json['unsubscribed_actresses'],
        TasteProfileActressDto.fromJson,
      ),
      tags: asObjectList(json['tags'], TasteProfileTagDto.fromJson),
    );
  }
}

List<TasteProfileActressDto> _withSubscription(
  List<TasteProfileActressDto> items, {
  required int actorId,
  required bool isSubscribed,
}) {
  return [
    for (final item in items)
      if (item.actor.id == actorId)
        item.copyWith(actor: item.actor.copyWith(isSubscribed: isSubscribed))
      else
        item,
  ];
}
