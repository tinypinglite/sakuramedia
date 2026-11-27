import 'package:sakuramedia/core/json/json_parse.dart';

class RatingDimensionDto {
  const RatingDimensionDto({
    required this.id,
    required this.name,
    required this.minValue,
    required this.maxValue,
    this.weight = 1,
    this.hasScores = false,
  });

  final int id;
  final String name;
  final int minValue;
  final int maxValue;

  /// 初版界面不开放权重编辑，保留字段以便与后端约定一致。
  final double weight;
  final bool hasScores;

  factory RatingDimensionDto.fromJson(Map<String, dynamic> json) {
    return RatingDimensionDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      minValue: asInt(json['min_value'], fallback: 1),
      maxValue: asInt(json['max_value'], fallback: 5),
      weight: asDoubleOrNull(json['weight']) ?? 1,
      hasScores: asBool(json['has_scores']),
    );
  }
}

class MovieRatingValueDto {
  const MovieRatingValueDto({
    required this.dimensionId,
    required this.name,
    required this.value,
    required this.minValue,
    required this.maxValue,
  });

  final int dimensionId;
  final String name;
  final int value;
  final int minValue;
  final int maxValue;

  factory MovieRatingValueDto.fromJson(Map<String, dynamic> json) {
    return MovieRatingValueDto(
      dimensionId: asInt(json['dimension_id']),
      name: json['name'] as String? ?? '',
      value: asInt(json['value']),
      minValue: asInt(json['min_value'], fallback: 1),
      maxValue: asInt(json['max_value'], fallback: 5),
    );
  }
}

class MovieRatingDto {
  const MovieRatingDto({
    required this.movieNumber,
    required this.rated,
    this.totalScore,
    this.values = const <MovieRatingValueDto>[],
    this.updatedAt,
  });

  final String movieNumber;
  final bool rated;

  /// 总分固定 1-5，保留一位小数。
  final double? totalScore;
  final List<MovieRatingValueDto> values;
  final DateTime? updatedAt;

  factory MovieRatingDto.fromJson(Map<String, dynamic> json) {
    return MovieRatingDto(
      movieNumber: json['movie_number'] as String? ?? '',
      rated: asBool(json['rated']),
      totalScore: asDoubleOrNull(json['total_score']),
      values: asObjectList(json['values'], MovieRatingValueDto.fromJson),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}
