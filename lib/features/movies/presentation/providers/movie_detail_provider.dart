import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/player/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';

/// 影片详情页当前展示的预览图（封面或占位）。
@immutable
class MovieDetailPreview {
  const MovieDetailPreview({required this.key, required this.url});

  const MovieDetailPreview.cover({required String url})
    : this(key: 'cover', url: url);

  const MovieDetailPreview.placeholder() : this(key: 'placeholder', url: null);

  final String key;
  final String? url;
}

/// 影片详情 provider 状态。
@immutable
class MovieDetailState {
  const MovieDetailState({
    this.movie,
    this.isLoading = true,
    this.errorMessage,
    this.similarMovies = const <MovieListItemDto>[],
    this.isSimilarMoviesLoading = false,
    this.similarMoviesErrorMessage,
    this.selectedPreview = const MovieDetailPreview.placeholder(),
  });

  static const MovieDetailState initial = MovieDetailState();

  final MovieDetailDto? movie;
  final bool isLoading;
  final String? errorMessage;
  final List<MovieListItemDto> similarMovies;
  final bool isSimilarMoviesLoading;
  final String? similarMoviesErrorMessage;
  final MovieDetailPreview selectedPreview;

  String? get selectedPreviewUrl => selectedPreview.url;
  String get selectedPreviewKey => selectedPreview.key;

  MovieDetailState copyWith({
    Object? movie = _sentinel,
    bool? isLoading,
    Object? errorMessage = _sentinel,
    List<MovieListItemDto>? similarMovies,
    bool? isSimilarMoviesLoading,
    Object? similarMoviesErrorMessage = _sentinel,
    MovieDetailPreview? selectedPreview,
  }) {
    return MovieDetailState(
      movie: identical(movie, _sentinel)
          ? this.movie
          : movie as MovieDetailDto?,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      similarMovies: similarMovies ?? this.similarMovies,
      isSimilarMoviesLoading:
          isSimilarMoviesLoading ?? this.isSimilarMoviesLoading,
      similarMoviesErrorMessage: identical(similarMoviesErrorMessage, _sentinel)
          ? this.similarMoviesErrorMessage
          : similarMoviesErrorMessage as String?,
      selectedPreview: selectedPreview ?? this.selectedPreview,
    );
  }
}

const Object _sentinel = Object();

/// 影片字幕列表 provider（autoDispose family，按 movieNumber 隔离）。
final movieSubtitlesProvider = FutureProvider.autoDispose
    .family<MovieSubtitleListDto, String>((ref, movieNumber) {
      return ref
          .watch(moviesApiProvider)
          .getMovieSubtitles(movieNumber: movieNumber);
    });

/// 影片详情 provider（autoDispose family，按 movieNumber 隔离）。
///
/// 页面进入时显式调用 [load]，并行加载影片详情和相似影片；[refresh] 保留当前
/// 详情内容并重新请求；[applyMovie] 用外部拿到的新 DTO 就地更新影片信息。
final movieDetailProvider = NotifierProvider.autoDispose
    .family<MovieDetail, MovieDetailState, String>(MovieDetail.new);

class MovieDetail extends Notifier<MovieDetailState> {
  MovieDetail(this.movieNumber);

  final String movieNumber;

  Future<void>? _refreshInFlight;

  @override
  MovieDetailState build() {
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null) {
        _applySimilarMovieSubscriptionChanges(changes);
      }
    });
    // 组件 mount 后由页面显式调 [load]；provider 自身不预取，避免 hover / watch
    // 即请求。
    return MovieDetailState.initial;
  }

  /// 页面进入时调用：冷启动走骨架加载；已有影片数据时走静默刷新——不置
  /// `isLoading`、不清空已展示的相似影片，失败时保留旧内容。
  Future<void> load() async {
    if (!ref.mounted) return;
    if (state.movie != null) {
      try {
        await refresh();
      } catch (_) {
        // 暖重进的后台同步失败：保留旧内容，不打扰用户。
        return;
      }
      // 与过去每次进入都上报保持一致：静默刷新成功也计一次浏览。
      reportView();
      return;
    }
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      similarMoviesErrorMessage: null,
      isSimilarMoviesLoading: true,
      similarMovies: const <MovieListItemDto>[],
    );

    final similarFuture = _loadSimilarMovies(clearExisting: true);

    try {
      final movie = await ref
          .read(moviesApiProvider)
          .getMovieDetail(movieNumber: movieNumber);
      if (!ref.mounted) return;
      reportRecentView(
        ref,
        entityType: RecentViewEntityType.movie,
        entityId: movie.id,
      );
      state = state.copyWith(
        movie: movie,
        selectedPreview: _defaultPreviewFor(movie),
        errorMessage: null,
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        movie: null,
        selectedPreview: const MovieDetailPreview.placeholder(),
        errorMessage: _messageForError(error),
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isLoading: false);
      }
    }

    await similarFuture;
  }

  /// 并发去重：暖重进 [load] 与其他显式刷新（如删媒体后同步）可能同时触发；
  /// 共享在途 Future，避免两个请求乱序返回时旧响应覆盖新响应。
  Future<void> refresh() => _refreshInFlight ??= _refresh().whenComplete(
    () => _refreshInFlight = null,
  );

  Future<void> _refresh() async {
    if (!ref.mounted || state.isLoading) return;
    final similarFuture = _loadSimilarMovies();
    final movie = await ref
        .read(moviesApiProvider)
        .getMovieDetail(movieNumber: movieNumber);
    if (!ref.mounted) return;
    state = state.copyWith(
      movie: movie,
      selectedPreview: _defaultPreviewFor(movie),
      errorMessage: null,
    );
    await similarFuture;
  }

  /// 详情内删媒体等同步动作在 [refresh] 成功后显式调用。
  ///
  /// [refresh] 自身不上报：媒体管理页删版本等后台同步也走它，若在内部上报，
  /// 用户没打开的影片会被顶进「最近浏览」。
  void reportView() {
    if (!ref.mounted) return;
    final movie = state.movie;
    if (movie == null) return;
    reportRecentView(
      ref,
      entityType: RecentViewEntityType.movie,
      entityId: movie.id,
    );
  }

  /// 外部拿到新 DTO 后就地写入，避免重新请求详情。
  void applyMovie(MovieDetailDto movie, {bool resetPreview = false}) {
    if (!ref.mounted) return;
    state = state.copyWith(
      movie: movie,
      selectedPreview: resetPreview
          ? _defaultPreviewFor(movie)
          : _resolveUpdatedPreview(movie),
      errorMessage: null,
    );
  }

  Future<void> retryLoadSimilarMovies() =>
      _loadSimilarMovies(clearExisting: false);

  void _applySimilarMovieSubscriptionChanges(
    List<MovieSubscriptionChange> changes,
  ) {
    final statuses = <String, bool>{
      for (final change in changes) change.movieNumber: change.isSubscribed,
    };
    var changed = false;
    final similarMovies = state.similarMovies
        .map((movie) {
          final isSubscribed = statuses[movie.movieNumber];
          if (isSubscribed == null || isSubscribed == movie.isSubscribed) {
            return movie;
          }
          changed = true;
          return movie.copyWithSubscriptionStatus(isSubscribed);
        })
        .toList(growable: false);
    if (changed) {
      state = state.copyWith(similarMovies: similarMovies);
    }
  }

  Future<void> _loadSimilarMovies({bool clearExisting = false}) async {
    if (!ref.mounted) return;
    state = state.copyWith(
      isSimilarMoviesLoading: true,
      similarMoviesErrorMessage: null,
      similarMovies: clearExisting
          ? const <MovieListItemDto>[]
          : state.similarMovies,
    );

    try {
      final capabilities = await ref.read(serverCapabilitiesProvider.future);
      if (!ref.mounted) return;
      if (!capabilities.movieSimilarity) {
        state = state.copyWith(similarMovies: const <MovieListItemDto>[]);
        return;
      }
      final movies = await ref
          .read(moviesApiProvider)
          .getSimilarMovies(movieNumber: movieNumber, limit: 15);
      if (!ref.mounted) return;
      state = state.copyWith(
        similarMovies: movies.take(15).toList(growable: false),
        similarMoviesErrorMessage: null,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        similarMoviesErrorMessage: ref
            .read(appLocalizationsProvider)
            .movieProviderSimilarMoviesLoadFailed,
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSimilarMoviesLoading: false);
      }
    }
  }

  MovieDetailPreview _defaultPreviewFor(MovieDetailDto movie) {
    final coverUrl = movie.coverImage?.origin ?? '';
    return coverUrl.isNotEmpty
        ? MovieDetailPreview.cover(url: coverUrl)
        : const MovieDetailPreview.placeholder();
  }

  MovieDetailPreview _resolveUpdatedPreview(MovieDetailDto movie) {
    if (state.selectedPreview.key == 'cover') {
      final coverUrl = movie.coverImage?.origin ?? '';
      if (coverUrl.isNotEmpty) {
        return MovieDetailPreview.cover(url: coverUrl);
      }
    }
    return _defaultPreviewFor(movie);
  }

  String _messageForError(Object error) {
    final l10n = ref.read(appLocalizationsProvider);
    if (error is ApiException &&
        (error.statusCode == 404 || error.error?.code == 'movie_not_found')) {
      return l10n.movieProviderMovieNotFound;
    }
    return l10n.movieProviderMovieDetailLoadFailed;
  }
}
