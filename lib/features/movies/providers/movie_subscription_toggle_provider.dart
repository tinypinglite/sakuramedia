import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';

/// 取消订阅是否被后端以「该影片存在本地 media」为由拒绝。
bool isMovieSubscriptionBlockedByMedia(Object error) {
  return error is ApiException &&
      error.error?.code == 'movie_subscription_has_media';
}

enum MovieSubscriptionToggleStatus {
  subscribed,
  unsubscribed,
  blockedByMedia,
  failed,
  ignored,
}

class MovieSubscriptionToggleResult {
  const MovieSubscriptionToggleResult({required this.status, this.message});

  const MovieSubscriptionToggleResult.subscribed()
    : this(status: MovieSubscriptionToggleStatus.subscribed);

  const MovieSubscriptionToggleResult.unsubscribed()
    : this(status: MovieSubscriptionToggleStatus.unsubscribed);

  const MovieSubscriptionToggleResult.blockedByMedia()
    : this(status: MovieSubscriptionToggleStatus.blockedByMedia);

  const MovieSubscriptionToggleResult.failed({required String message})
    : this(status: MovieSubscriptionToggleStatus.failed, message: message);

  const MovieSubscriptionToggleResult.ignored()
    : this(status: MovieSubscriptionToggleStatus.ignored);

  final MovieSubscriptionToggleStatus status;
  final String? message;
}

/// 批量订阅或取消订阅的最终结果。
class MovieSubscriptionBatchToggleResult {
  const MovieSubscriptionBatchToggleResult({
    required this.requestedCount,
    required this.updatedCount,
    required this.skippedMovieNotFoundNumbers,
    required this.skippedHasMediaNumbers,
    this.errorMessage,
  });

  const MovieSubscriptionBatchToggleResult.failed({
    required this.requestedCount,
    required String message,
  }) : updatedCount = 0,
       skippedMovieNotFoundNumbers = const <String>[],
       skippedHasMediaNumbers = const <String>[],
       errorMessage = message;

  final int requestedCount;
  final int updatedCount;
  final List<String> skippedMovieNotFoundNumbers;
  final List<String> skippedHasMediaNumbers;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
  int get skippedCount =>
      skippedMovieNotFoundNumbers.length + skippedHasMediaNumbers.length;

  Iterable<String> get allSkippedNumbers sync* {
    yield* skippedMovieNotFoundNumbers;
    yield* skippedHasMediaNumbers;
  }
}

typedef MovieForceUnsubscribeProgress = ({double? value, String message});

/// 单部影片订阅切换请求，统一 API 调用、媒体阻断判断与失败文案映射。
Future<MovieSubscriptionToggleResult> toggleMovieSubscriptionRequest(
  Ref ref, {
  required String movieNumber,
  required bool isSubscribed,
  String? subscribeFailureMessage,
  String? unsubscribeFailureMessage,
}) async {
  final subscribe = !isSubscribed;
  try {
    final api = ref.read(moviesApiProvider);
    if (subscribe) {
      await api.subscribeMovie(movieNumber: movieNumber);
    } else {
      await api.unsubscribeMovie(movieNumber: movieNumber, deleteMedia: false);
    }
    if (!ref.mounted) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    return subscribe
        ? const MovieSubscriptionToggleResult.subscribed()
        : const MovieSubscriptionToggleResult.unsubscribed();
  } catch (error) {
    if (!ref.mounted) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    if (isMovieSubscriptionBlockedByMedia(error)) {
      return const MovieSubscriptionToggleResult.blockedByMedia();
    }
    final l10n = ref.read(appLocalizationsProvider);
    return MovieSubscriptionToggleResult.failed(
      message: ref.apiErrorMessage(
        error,
        fallback: subscribe
            ? (subscribeFailureMessage ??
                  l10n.movieProviderSubscribeMovieFailed)
            : (unsubscribeFailureMessage ?? l10n.errorUnsubscribeMovieFailed),
      ),
    );
  }
}

/// 跨影片列表复用的单片订阅动作：统一请求、行级 busy 状态和变更广播。
///
/// 列表数据仍由各自的 Provider 持有；它们收到 [movieSubscriptionEventsProvider]
/// 后负责按自己的 DTO 结构更新订阅态，避免把数据源耦合进展示组件。
final movieSubscriptionToggleProvider =
    NotifierProvider<MovieSubscriptionToggle, Set<String>>(
      MovieSubscriptionToggle.new,
    );

class MovieSubscriptionToggle extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// 前端串行删除媒体，全部成功后仅发送一次批量取消订阅请求。
  Future<MovieSubscriptionBatchToggleResult> forceUnsubscribeBatch(
    Iterable<String> movieNumbers, {
    void Function(MovieForceUnsubscribeProgress progress)? onProgress,
  }) async {
    final numbers = movieNumbers.where((number) => number.isNotEmpty).toSet();
    if (numbers.isEmpty) {
      return const MovieSubscriptionBatchToggleResult(
        requestedCount: 0,
        updatedCount: 0,
        skippedMovieNotFoundNumbers: [],
        skippedHasMediaNumbers: [],
      );
    }
    final l10n = ref.read(appLocalizationsProvider);
    if (numbers.any(state.contains)) {
      return MovieSubscriptionBatchToggleResult.failed(
        requestedCount: numbers.length,
        message: l10n.movieProviderForceUnsubscribeBusy,
      );
    }
    state = {...state, ...numbers};
    var deletedCount = 0;
    var step = l10n.movieProviderReadMovieMediaFailed;
    try {
      final api = ref.read(moviesApiProvider);
      final mediaApi = ref.read(mediaApiProvider);
      final movies = <MovieDetailDto>[];
      for (final number in numbers) {
        step = l10n.movieProviderReadMovieMediaForFailed(number);
        onProgress?.call((
          value: null,
          message: l10n.movieProviderReadingMediaList(
            movies.length + 1,
            numbers.length,
          ),
        ));
        movies.add(await api.getMovieDetail(movieNumber: number));
      }
      final total = movies.fold<int>(
        0,
        (count, movie) => count + movie.mediaItems.length,
      );
      for (final movie in movies) {
        final number = movie.movieNumber;
        try {
          for (final media in movie.mediaItems) {
            step = l10n.movieProviderDeleteMovieMediaFailed(
              number,
              media.mediaId,
            );
            onProgress?.call((
              value: deletedCount / total,
              message: l10n.movieProviderMediaDeletedProgress(
                deletedCount,
                total,
                number,
              ),
            ));
            await mediaApi.deleteMedia(mediaId: media.mediaId);
            deletedCount++;
            onProgress?.call((
              value: deletedCount / total,
              message: l10n.movieProviderMediaDeletedProgress(
                deletedCount,
                total,
                number,
              ),
            ));
          }
        } catch (_) {
          // 已删除的媒体不能回滚，尽力同步这一部影片的实际状态。
          try {
            await _reportMediaState(number);
          } catch (_) {
            // 同步状态失败不掩盖原始删除异常。
          }
          rethrow;
        }
        step = l10n.movieProviderRefreshMovieMediaFailed(number);
        await _reportMediaState(number);
      }
      step = l10n.movieProviderMediaClearedUnsubscribeFailed;
      onProgress?.call((
        value: 1,
        message: l10n.movieProviderMediaDeletedUnsubscribing(
          deletedCount,
          total,
        ),
      ));
      final response = await api.batchUnsubscribeMovies(
        movieNumbers: numbers.toList(),
      );
      final skipped = response.skipped.map((item) => item.movieNumber).toSet();
      ref.read(movieSubscriptionEventsProvider.notifier).reportBatch([
        for (final number in numbers)
          if (!skipped.contains(number))
            MovieSubscriptionChange(
              movieNumber: number,
              isSubscribed: false,
              fromBatch: true,
            ),
      ]);
      return MovieSubscriptionBatchToggleResult(
        requestedCount: response.requestedCount,
        updatedCount: response.updatedCount,
        skippedMovieNotFoundNumbers: response.movieNumbersSkippedBecause(
          MovieSubscriptionSkipReason.movieNotFound,
        ),
        skippedHasMediaNumbers: response.movieNumbersSkippedBecause(
          MovieSubscriptionSkipReason.hasMedia,
        ),
      );
    } catch (error) {
      final reason = ref.apiErrorMessage(
        error,
        fallback: ref.read(appLocalizationsProvider).errorRetryLater,
      );
      return MovieSubscriptionBatchToggleResult.failed(
        requestedCount: numbers.length,
        message: l10n.movieProviderForceUnsubscribeStopped(
          step,
          reason,
          deletedCount,
        ),
      );
    } finally {
      if (ref.mounted) {
        state = state.difference(numbers);
      }
    }
  }

  Future<void> _reportMediaState(String movieNumber) async {
    final movie = await ref
        .read(moviesApiProvider)
        .getMovieDetail(movieNumber: movieNumber);
    ref
        .read(movieMediaEventsProvider.notifier)
        .reportChange(
          MovieMediaChange(
            movieNumber: movieNumber,
            canPlay: movie.canPlay,
            isSubscribed: movie.isSubscribed,
          ),
        );
  }

  Future<MovieSubscriptionToggleResult> toggle({
    required String movieNumber,
    required bool isSubscribed,
  }) async {
    final normalizedMovieNumber = movieNumber.trim();
    if (normalizedMovieNumber.isEmpty ||
        state.contains(normalizedMovieNumber)) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    state = <String>{...state, normalizedMovieNumber};
    try {
      final result = await toggleMovieSubscriptionRequest(
        ref,
        movieNumber: normalizedMovieNumber,
        isSubscribed: isSubscribed,
      );
      if (ref.mounted &&
          (result.status == MovieSubscriptionToggleStatus.subscribed ||
              result.status == MovieSubscriptionToggleStatus.unsubscribed)) {
        ref
            .read(movieSubscriptionEventsProvider.notifier)
            .reportChange(
              movieNumber: normalizedMovieNumber,
              isSubscribed:
                  result.status == MovieSubscriptionToggleStatus.subscribed,
            );
      }
      return result;
    } finally {
      if (ref.mounted) {
        state = state
            .where((number) => number != normalizedMovieNumber)
            .toSet();
      }
    }
  }
}
