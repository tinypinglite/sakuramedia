import 'package:sakuramedia/core/json/json_parse.dart';

class ActorMovieYearDto {
  const ActorMovieYearDto({required this.year, required this.movieCount});

  final int year;
  final int movieCount;

  factory ActorMovieYearDto.fromJson(Map<String, dynamic> json) {
    return ActorMovieYearDto(
      year: asInt(json['year']),
      movieCount: asInt(json['movie_count']),
    );
  }
}
