import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/player/movie_subtitle_dto.dart';

final movieSubtitlesProvider = FutureProvider.autoDispose
    .family<MovieSubtitleListDto, String>((ref, movieNumber) {
      return ref
          .watch(moviesApiProvider)
          .getMovieSubtitles(movieNumber: movieNumber);
    });
