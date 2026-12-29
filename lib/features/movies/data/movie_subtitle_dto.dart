import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

class MovieSubtitleListDto {
  const MovieSubtitleListDto({
    required this.movieNumber,
    required this.fetchStatus,
    required this.lastAttemptedAt,
    required this.lastSucceededAt,
    required this.lastError,
    required this.items,
  });

  final String movieNumber;
  final String fetchStatus;
  final DateTime? lastAttemptedAt;
  final DateTime? lastSucceededAt;
  final String? lastError;
  final List<MovieSubtitleItemDto> items;

  factory MovieSubtitleListDto.fromJson(Map<String, dynamic> json) {
    return MovieSubtitleListDto(
      movieNumber: json['movie_number'] as String? ?? '',
      fetchStatus: json['fetch_status'] as String? ?? 'pending',
      lastAttemptedAt: asDateTime(json['last_attempted_at']),
      lastSucceededAt: asDateTime(json['last_succeeded_at']),
      lastError: asStringOrNull(json['last_error'], trim: true),
      items: asObjectList(json['items'], MovieSubtitleItemDto.fromJson),
    );
  }
}

class MovieSubtitleItemDto {
  const MovieSubtitleItemDto({
    required this.subtitleId,
    required this.fileName,
    required this.createdAt,
    required this.url,
    this.sourceKind = 'legacy',
  });

  final int subtitleId;
  final String fileName;
  final DateTime? createdAt;
  final String url;
  final String sourceKind;

  bool get isExternalScan => sourceKind == 'external_scan';
  bool get isDeletable => !isExternalScan;

  String displayName(AppLocalizations l10n) {
    final value = fileName.trim();
    return value.isEmpty ? l10n.movieSubtitleFallbackName(subtitleId) : value;
  }

  factory MovieSubtitleItemDto.fromJson(Map<String, dynamic> json) {
    return MovieSubtitleItemDto(
      subtitleId: asInt(json['subtitle_id']),
      fileName: json['file_name'] as String? ?? '',
      createdAt: asDateTime(json['created_at']),
      url: json['url'] as String? ?? '',
      sourceKind: asStringOrNull(json['source_kind'], trim: true) ?? 'legacy',
    );
  }
}

class MovieMediaThumbnailDto {
  const MovieMediaThumbnailDto({
    required this.thumbnailId,
    required this.mediaId,
    required this.offsetSeconds,
    required this.image,
    this.width,
    this.height,
  });

  final int thumbnailId;
  final int mediaId;
  final int offsetSeconds;
  final MovieImageDto image;

  /// 缩略图像素尺寸 = 所属媒体分辨率；为 null 时按 16:9 占位。
  final int? width;
  final int? height;

  factory MovieMediaThumbnailDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaThumbnailDto(
      thumbnailId: asInt(json['thumbnail_id']),
      mediaId: asInt(json['media_id']),
      offsetSeconds: asInt(json['offset_seconds']),
      image: MovieImageDto.fromJson(asMap(json['image'])),
      width: asIntOrNull(json['width']),
      height: asIntOrNull(json['height']),
    );
  }
}

class MovieReviewDto {
  const MovieReviewDto({
    required this.id,
    required this.score,
    required this.content,
    required this.createdAt,
    required this.username,
    required this.likeCount,
    required this.watchCount,
  });

  final int id;
  final int score;
  final String content;
  final DateTime? createdAt;
  final String username;
  final int likeCount;
  final int watchCount;

  factory MovieReviewDto.fromJson(Map<String, dynamic> json) {
    return MovieReviewDto(
      id: asInt(json['id']),
      score: asInt(json['score']),
      content: json['content'] as String? ?? '',
      createdAt: asDateTime(json['created_at']),
      username: json['username'] as String? ?? '',
      likeCount: asInt(json['like_count']),
      watchCount: asInt(json['watch_count']),
    );
  }
}

enum MovieReviewSort {
  hotly(apiValue: 'hotly'),
  recently(apiValue: 'recently');

  const MovieReviewSort({required this.apiValue});

  final String apiValue;
}

extension MovieReviewSortX on MovieReviewSort {
  String labelWith(AppLocalizations l10n) => switch (this) {
    MovieReviewSort.hotly => l10n.movieReviewSortHotly,
    MovieReviewSort.recently => l10n.movieReviewSortRecently,
  };
}
