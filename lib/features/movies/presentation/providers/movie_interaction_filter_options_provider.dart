import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_interaction_filter_options_dto.dart';

/// 互动数滑块上限跟随库内数据变化，面板每次打开时按需拉取，不做全局常驻缓存。
final movieInteractionFilterOptionsProvider =
    FutureProvider.autoDispose<MovieInteractionFilterOptionsDto>((ref) {
      return ref.read(moviesApiProvider).getInteractionFilterOptions();
    });
