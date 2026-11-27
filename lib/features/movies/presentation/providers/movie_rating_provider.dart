import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/rating/movie_rating_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/rating/rating_dimension_dto.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';

/// 单部影片的个人评分；写入/删除后就地更新状态并刷新「我的评分」列表。
final movieRatingProvider = AsyncNotifierProvider.autoDispose
    .family<MovieRating, MovieRatingDto, String>(
      MovieRating.new,
      retry: kNoAsyncNotifierRetry,
    );

class MovieRating extends AsyncNotifier<MovieRatingDto> {
  MovieRating(this.movieNumber);

  final String movieNumber;

  @override
  Future<MovieRatingDto> build() =>
      ref.read(moviesApiProvider).getMovieRating(movieNumber: movieNumber);

  Future<MovieRatingDto> save(Map<int, int> values) async {
    final rating = await ref
        .read(moviesApiProvider)
        .saveMovieRating(movieNumber: movieNumber, values: values);
    state = AsyncData(rating);
    ref.invalidate(movieSummaryProvider(MovieSummaryScope.ratedList));
    return rating;
  }

  Future<void> delete() async {
    await ref.read(moviesApiProvider).deleteMovieRating(movieNumber);
    state = AsyncData(MovieRatingDto(movieNumber: movieNumber, rated: false));
    ref.invalidate(movieSummaryProvider(MovieSummaryScope.ratedList));
  }
}

/// 全局评分维度；维度变更会影响所有影片的总分，写入后重拉并失效已评分列表。
final ratingDimensionsProvider =
    AsyncNotifierProvider.autoDispose<
      RatingDimensions,
      List<RatingDimensionDto>
    >(RatingDimensions.new, retry: kNoAsyncNotifierRetry);

class RatingDimensions extends AsyncNotifier<List<RatingDimensionDto>> {
  @override
  Future<List<RatingDimensionDto>> build() =>
      ref.read(moviesApiProvider).getRatingDimensions();

  Future<void> create({required String name, int maxValue = 5}) async {
    await ref
        .read(moviesApiProvider)
        .createRatingDimension(name: name, maxValue: maxValue);
    await _reload();
  }

  Future<void> edit({
    required int dimensionId,
    required String name,
    required double weight,
    int? maxValue,
  }) async {
    await ref
        .read(moviesApiProvider)
        .updateRatingDimension(
          dimensionId: dimensionId,
          name: name,
          weight: weight,
          maxValue: maxValue,
        );
    await _reload();
  }

  Future<void> delete(int dimensionId) async {
    await ref.read(moviesApiProvider).deleteRatingDimension(dimensionId);
    await _reload();
  }

  Future<void> _reload() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {
      // 列表自身的错误态由页面展示，写入成功后不把失败抛回弹窗。
    }
    ref.invalidate(movieSummaryProvider(MovieSummaryScope.ratedList));
  }
}
