import 'package:sakuramedia/core/format/image_file_extension.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';

enum ImageSearchTarget { thumbnail, plot, cover }

class ImageSearchResultItemDto {
  const ImageSearchResultItemDto({
    required this.thumbnailId,
    required this.mediaId,
    required this.movieId,
    required this.movieNumber,
    required this.offsetSeconds,
    required this.score,
    required this.image,
    this.plotImageId,
  });

  final int thumbnailId;
  final int mediaId;
  final int movieId;
  final String movieNumber;
  final int offsetSeconds;
  final double score;
  final MovieImageDto image;
  final int? plotImageId;

  int get resultImageId =>
      plotImageId ?? (thumbnailId > 0 ? thumbnailId : movieId);

  String get imageUrl => image.origin.trim();

  String get defaultFileName =>
      'image_search_${movieNumber}_$resultImageId.${guessImageFileExtension(imageUrl)}';

  factory ImageSearchResultItemDto.fromJson(Map<String, dynamic> json) {
    return ImageSearchResultItemDto(
      thumbnailId: json['thumbnail_id'] as int? ?? 0,
      mediaId: json['media_id'] as int? ?? 0,
      movieId: json['movie_id'] as int? ?? 0,
      movieNumber: json['movie_number'] as String? ?? '',
      offsetSeconds: json['offset_seconds'] as int? ?? 0,
      score: (json['score'] as num?)?.toDouble() ?? 0,
      image: MovieImageDto.fromJson(asMap(json['image'])),
    );
  }

  factory ImageSearchResultItemDto.fromPlotImageJson(
    Map<String, dynamic> json,
  ) {
    return ImageSearchResultItemDto(
      thumbnailId: 0,
      mediaId: 0,
      movieId: json['movie_id'] as int? ?? 0,
      movieNumber: json['movie_number'] as String? ?? '',
      offsetSeconds: 0,
      score: (json['score'] as num?)?.toDouble() ?? 0,
      image: MovieImageDto.fromJson(asMap(json['image'])),
      plotImageId: json['plot_image_id'] as int? ?? 0,
    );
  }

  factory ImageSearchResultItemDto.fromCoverImageJson(
    Map<String, dynamic> json,
  ) {
    return ImageSearchResultItemDto(
      thumbnailId: 0,
      mediaId: 0,
      movieId: json['movie_id'] as int? ?? 0,
      movieNumber: json['movie_number'] as String? ?? '',
      offsetSeconds: 0,
      score: (json['score'] as num?)?.toDouble() ?? 0,
      image: MovieImageDto.fromJson(asMap(json['image'])),
    );
  }
}

class ImageSearchSessionDto {
  const ImageSearchSessionDto({
    required this.sessionId,
    required this.status,
    required this.pageSize,
    required this.nextCursor,
    required this.expiresAt,
    required this.items,
  });

  final String sessionId;
  final String status;
  final int pageSize;
  final String? nextCursor;
  final DateTime? expiresAt;
  final List<ImageSearchResultItemDto> items;

  factory ImageSearchSessionDto.fromJson(
    Map<String, dynamic> json, {
    ImageSearchTarget target = ImageSearchTarget.thumbnail,
  }) {
    final itemsValue = json['items'];
    final itemParser = switch (target) {
      ImageSearchTarget.thumbnail => ImageSearchResultItemDto.fromJson,
      ImageSearchTarget.plot => ImageSearchResultItemDto.fromPlotImageJson,
      ImageSearchTarget.cover => ImageSearchResultItemDto.fromCoverImageJson,
    };
    return ImageSearchSessionDto(
      sessionId: json['session_id'] as String? ?? '',
      status: json['status'] as String? ?? '',
      pageSize: json['page_size'] as int? ?? 0,
      nextCursor: asStringOrNull(json['next_cursor'], trim: true),
      expiresAt: asDateTime(json['expires_at']),
      items: itemsValue is List
          ? itemsValue.map((Object? item) => itemParser(asMap(item))).toList()
          : const <ImageSearchResultItemDto>[],
    );
  }
}
