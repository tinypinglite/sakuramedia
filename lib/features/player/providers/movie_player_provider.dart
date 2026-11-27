import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_playback_progress_controller.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';

typedef FetchMovieDetail =
    Future<MovieDetailDto> Function({required String movieNumber});
typedef FetchMediaThumbnails =
    Future<List<MovieMediaThumbnailDto>> Function({required int mediaId});
typedef FetchMovieSubtitles =
    Future<MovieSubtitleListDto> Function({required String movieNumber});
typedef UpdateMediaProgress =
    Future<MovieMediaProgressDto> Function({
      required int mediaId,
      required int positionSeconds,
    });

/// 一次播放器路由实例的稳定身份与启动参数。
@immutable
class MoviePlayerScope {
  const MoviePlayerScope({
    required this.movieNumber,
    required this.baseUrl,
    this.initialMediaId,
    this.initialPositionSeconds,
    this.progressReportInterval = const Duration(seconds: 5),
  });

  final String movieNumber;
  final String baseUrl;
  final int? initialMediaId;
  final int? initialPositionSeconds;
  final Duration progressReportInterval;

  @override
  bool operator ==(Object other) =>
      other is MoviePlayerScope &&
      other.movieNumber == movieNumber &&
      other.baseUrl == baseUrl &&
      other.initialMediaId == initialMediaId &&
      other.initialPositionSeconds == initialPositionSeconds &&
      other.progressReportInterval == progressReportInterval;

  @override
  int get hashCode => Object.hash(
    movieNumber,
    baseUrl,
    initialMediaId,
    initialPositionSeconds,
    progressReportInterval,
  );
}

class MoviePlayerSubtitleOption {
  const MoviePlayerSubtitleOption({
    required this.subtitleId,
    required this.label,
    required this.resolvedUrl,
    this.title,
    this.language,
  });

  final int subtitleId;
  final String label;
  final String resolvedUrl;
  final String? title;
  final String? language;
}

class MoviePlayerSubtitleState {
  const MoviePlayerSubtitleState({
    required this.options,
    required this.selectedSubtitleId,
    required this.isLoading,
    required this.fetchStatus,
    required this.errorMessage,
  });

  static const MoviePlayerSubtitleState empty = MoviePlayerSubtitleState(
    options: <MoviePlayerSubtitleOption>[],
    selectedSubtitleId: null,
    isLoading: false,
    fetchStatus: 'pending',
    errorMessage: null,
  );

  final List<MoviePlayerSubtitleOption> options;
  final int? selectedSubtitleId;
  final bool isLoading;
  final String fetchStatus;
  final String? errorMessage;
}

const Object _unset = Object();

@immutable
class MoviePlayerState {
  const MoviePlayerState({
    this.movie,
    this.selectedMedia,
    this.thumbnails = const <MovieMediaThumbnailDto>[],
    this.isLoading = true,
    this.isThumbnailLoading = false,
    this.isThumbnailScrollLocked = true,
    this.thumbnailColumns,
    this.hasManualThumbnailColumnOverride = false,
    this.clipSelectionMode = false,
    this.clipStartIndex,
    this.clipEndIndex,
    this.errorMessage,
    this.thumbnailErrorMessage,
    this.subtitleState = MoviePlayerSubtitleState.empty,
    this.startupPlaybackPosition,
    this.resumePlaybackPosition,
    this.isResumeDecisionPending = false,
  });

  final MovieDetailDto? movie;
  final MovieMediaItemDto? selectedMedia;
  final List<MovieMediaThumbnailDto> thumbnails;
  final bool isLoading;
  final bool isThumbnailLoading;
  final bool isThumbnailScrollLocked;
  final int? thumbnailColumns;
  final bool hasManualThumbnailColumnOverride;
  final bool clipSelectionMode;
  final int? clipStartIndex;
  final int? clipEndIndex;
  final String? errorMessage;
  final String? thumbnailErrorMessage;
  final MoviePlayerSubtitleState subtitleState;
  final Duration? startupPlaybackPosition;
  final Duration? resumePlaybackPosition;
  final bool isResumeDecisionPending;

  bool get isSubtitleLoading => subtitleState.isLoading;
  String? get subtitleErrorMessage => subtitleState.errorMessage;
  String get subtitleFetchStatus => subtitleState.fetchStatus;
  List<MoviePlayerSubtitleOption> get subtitleOptions => subtitleState.options;
  int? get selectedSubtitleId => subtitleState.selectedSubtitleId;

  bool get usesAutoThumbnailColumns => !hasManualThumbnailColumnOverride;
  MovieMediaThumbnailDto? get clipStartThumbnail =>
      _thumbnailAt(clipStartIndex);
  MovieMediaThumbnailDto? get clipEndThumbnail => _thumbnailAt(clipEndIndex);

  bool get canCreateClip =>
      clipStartIndex != null &&
      clipEndIndex != null &&
      clipStartIndex != clipEndIndex;

  int? get clipSelectionDurationSeconds {
    final start = clipStartThumbnail;
    final end = clipEndThumbnail;
    return (start == null || end == null)
        ? null
        : (end.offsetSeconds - start.offsetSeconds).abs();
  }

  String? resolvedPlayUrl(String baseUrl) =>
      resolveMediaUrl(rawUrl: selectedMedia?.playUrl, baseUrl: baseUrl);

  MovieMediaThumbnailDto? _thumbnailAt(int? index) =>
      (index == null || index < 0 || index >= thumbnails.length)
      ? null
      : thumbnails[index];

  MoviePlayerState _copyWith({
    List<MovieMediaThumbnailDto>? thumbnails,
    bool? isLoading,
    bool? isThumbnailLoading,
    bool? isThumbnailScrollLocked,
    int? thumbnailColumns,
    bool? hasManualThumbnailColumnOverride,
    bool? clipSelectionMode,
    Object? clipStartIndex = _unset,
    Object? clipEndIndex = _unset,
    Object? errorMessage = _unset,
    Object? thumbnailErrorMessage = _unset,
    MoviePlayerSubtitleState? subtitleState,
    Object? resumePlaybackPosition = _unset,
    bool? isResumeDecisionPending,
  }) {
    return MoviePlayerState(
      movie: movie,
      selectedMedia: selectedMedia,
      thumbnails: thumbnails ?? this.thumbnails,
      isLoading: isLoading ?? this.isLoading,
      isThumbnailLoading: isThumbnailLoading ?? this.isThumbnailLoading,
      isThumbnailScrollLocked:
          isThumbnailScrollLocked ?? this.isThumbnailScrollLocked,
      thumbnailColumns: thumbnailColumns ?? this.thumbnailColumns,
      hasManualThumbnailColumnOverride:
          hasManualThumbnailColumnOverride ??
          this.hasManualThumbnailColumnOverride,
      clipSelectionMode: clipSelectionMode ?? this.clipSelectionMode,
      clipStartIndex: identical(clipStartIndex, _unset)
          ? this.clipStartIndex
          : clipStartIndex as int?,
      clipEndIndex: identical(clipEndIndex, _unset)
          ? this.clipEndIndex
          : clipEndIndex as int?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      thumbnailErrorMessage: identical(thumbnailErrorMessage, _unset)
          ? this.thumbnailErrorMessage
          : thumbnailErrorMessage as String?,
      subtitleState: subtitleState ?? this.subtitleState,
      startupPlaybackPosition: startupPlaybackPosition,
      resumePlaybackPosition: identical(resumePlaybackPosition, _unset)
          ? this.resumePlaybackPosition
          : resumePlaybackPosition as Duration?,
      isResumeDecisionPending:
          isResumeDecisionPending ?? this.isResumeDecisionPending,
    );
  }
}

@immutable
class MoviePlayerDependencies {
  const MoviePlayerDependencies({
    required this.fetchMovieDetail,
    required this.fetchMediaThumbnails,
    required this.fetchMovieSubtitles,
    required this.updateMediaProgress,
  });

  final FetchMovieDetail fetchMovieDetail;
  final FetchMediaThumbnails fetchMediaThumbnails;
  final FetchMovieSubtitles? fetchMovieSubtitles;
  final UpdateMediaProgress updateMediaProgress;
}

/// 生产依赖装配与播放器状态机解耦，测试可直接 override 这一层。
final moviePlayerDependenciesProvider = Provider<MoviePlayerDependencies>((
  ref,
) {
  final moviesApi = ref.watch(moviesApiProvider);
  final mediaApi = ref.watch(mediaApiProvider);
  return MoviePlayerDependencies(
    fetchMovieDetail: moviesApi.getMovieDetail,
    fetchMediaThumbnails: mediaApi.getMediaThumbnails,
    fetchMovieSubtitles: moviesApi.getMovieSubtitles,
    updateMediaProgress: mediaApi.updateMediaProgress,
  );
});

/// 单个播放器路由的业务状态；页面离开后自动销毁并停止定时上报。
final moviePlayerProvider = NotifierProvider.autoDispose
    .family<MoviePlayer, MoviePlayerState, MoviePlayerScope>(MoviePlayer.new);

class MoviePlayer extends Notifier<MoviePlayerState> {
  MoviePlayer(this.scope);

  final MoviePlayerScope scope;

  late MoviePlayerDependencies _dependencies;
  late final MediaPlaybackProgressController _progressController;
  final ValueNotifier<int?> _activeThumbnailIndexNotifier = ValueNotifier<int?>(
    null,
  );
  int _loadVersion = 0;
  int _thumbnailVersion = 0;
  int _subtitleVersion = 0;

  @override
  MoviePlayerState build() {
    _dependencies = ref.read(moviePlayerDependenciesProvider);
    _progressController = MediaPlaybackProgressController(
      reportProgress: ({required mediaId, required positionSeconds}) async {
        await _dependencies.updateMediaProgress(
          mediaId: mediaId,
          positionSeconds: positionSeconds,
        );
      },
      resolveMediaId: () => state.selectedMedia?.mediaId,
      shouldDeferReport: () => state.isResumeDecisionPending,
      reportInterval: scope.progressReportInterval,
    );
    ref.onDispose(() {
      // 页面 dispose 会先显式 flush；这里不再重复：ref 生命周期回调中读 state 会
      // 触发 riverpod 3.x 的 `_debugCallbackStack` 断言。
      _progressController.dispose();
      _activeThumbnailIndexNotifier.dispose();
    });
    return const MoviePlayerState();
  }

  int get currentPlaybackSeconds => _progressController.currentPlaybackSeconds;
  int? get activeThumbnailIndex => _activeThumbnailIndexNotifier.value;
  ValueListenable<int?> get activeThumbnailIndexListenable =>
      _activeThumbnailIndexNotifier;

  Future<void> load({Duration? startupPosition}) async {
    final requestVersion = ++_loadVersion;
    _thumbnailVersion += 1;
    _subtitleVersion += 1;
    _progressController.reset();
    state = state._copyWith(
      isLoading: true,
      errorMessage: null,
      isResumeDecisionPending: false,
      resumePlaybackPosition: null,
    );

    try {
      final movie = await _dependencies.fetchMovieDetail(
        movieNumber: scope.movieNumber,
      );
      if (!_isCurrentLoad(requestVersion)) return;
      final selectedMedia = _resolveInitialMedia(movie.mediaItems);
      final initialSeconds = scope.initialPositionSeconds;
      final resolvedStartupPosition =
          startupPosition ??
          (initialSeconds != null && initialSeconds > 0
              ? Duration(seconds: initialSeconds)
              : null);
      final resumePosition = resolvedStartupPosition == null
          ? resolvePlaybackResumePosition(
              storedPositionSeconds:
                  selectedMedia?.progress?.lastPositionSeconds ?? 0,
              durationSeconds: selectedMedia?.durationSeconds ?? 0,
            )
          : null;
      state = MoviePlayerState(
        movie: movie,
        selectedMedia: selectedMedia,
        isLoading: state.isLoading,
        isThumbnailScrollLocked: state.isThumbnailScrollLocked,
        thumbnailColumns: state.thumbnailColumns,
        hasManualThumbnailColumnOverride:
            state.hasManualThumbnailColumnOverride,
        clipSelectionMode: state.clipSelectionMode,
        startupPlaybackPosition: resolvedStartupPosition,
        resumePlaybackPosition: resumePosition,
        isResumeDecisionPending: resumePosition != null,
      );
      _progressController.reset(
        currentPlaybackSeconds: resolvedStartupPosition?.inSeconds ?? 0,
        lastReportedPositionSeconds: resolvedStartupPosition?.inSeconds,
      );
      _activeThumbnailIndexNotifier.value = null;
      await Future.wait<void>(<Future<void>>[
        if (selectedMedia != null) loadThumbnails(),
        loadSubtitles(),
      ]);
    } catch (error) {
      if (!_isCurrentLoad(requestVersion)) return;
      state = MoviePlayerState(
        isLoading: false,
        isThumbnailScrollLocked: state.isThumbnailScrollLocked,
        thumbnailColumns: state.thumbnailColumns,
        hasManualThumbnailColumnOverride:
            state.hasManualThumbnailColumnOverride,
        clipSelectionMode: state.clipSelectionMode,
        errorMessage: _messageForError(error),
      );
      _activeThumbnailIndexNotifier.value = null;
    } finally {
      if (_isCurrentLoad(requestVersion) && state.isLoading) {
        state = state._copyWith(isLoading: false);
      }
    }
  }

  Future<void> loadThumbnails() async {
    final media = state.selectedMedia;
    if (media == null) {
      state = state._copyWith(
        thumbnails: const <MovieMediaThumbnailDto>[],
        thumbnailErrorMessage: null,
      );
      _activeThumbnailIndexNotifier.value = null;
      return;
    }
    final requestVersion = ++_thumbnailVersion;
    state = state._copyWith(
      isThumbnailLoading: true,
      thumbnailErrorMessage: null,
      clipStartIndex: null,
      clipEndIndex: null,
    );
    try {
      final thumbnails = await _dependencies.fetchMediaThumbnails(
        mediaId: media.mediaId,
      );
      if (!_isCurrentThumbnail(requestVersion, media.mediaId)) return;
      state = state._copyWith(thumbnails: thumbnails);
      _updateActiveThumbnailIndex();
    } catch (_) {
      if (!_isCurrentThumbnail(requestVersion, media.mediaId)) return;
      state = state._copyWith(
        thumbnails: const <MovieMediaThumbnailDto>[],
        thumbnailErrorMessage: ref
            .read(appLocalizationsProvider)
            .movieProviderRetryLater,
      );
      _activeThumbnailIndexNotifier.value = null;
    } finally {
      if (_isCurrentThumbnail(requestVersion, media.mediaId)) {
        state = state._copyWith(isThumbnailLoading: false);
      }
    }
  }

  /// 重新拉取字幕列表，并保留用户已有的选择。
  Future<void> loadSubtitles() async {
    final fetch = _dependencies.fetchMovieSubtitles;
    if (fetch == null) {
      state = state._copyWith(
        subtitleState: const MoviePlayerSubtitleState(
          options: <MoviePlayerSubtitleOption>[],
          selectedSubtitleId: null,
          isLoading: false,
          fetchStatus: 'unsupported',
          errorMessage: null,
        ),
      );
      return;
    }
    final requestVersion = ++_subtitleVersion;
    final previous = state.subtitleState;
    state = state._copyWith(
      subtitleState: MoviePlayerSubtitleState(
        options: previous.options,
        selectedSubtitleId: previous.selectedSubtitleId,
        isLoading: true,
        fetchStatus: previous.fetchStatus,
        errorMessage: null,
      ),
    );
    try {
      final result = await fetch(movieNumber: scope.movieNumber);
      if (!_isCurrentSubtitle(requestVersion)) return;
      final options = result.items
          .map(_buildSubtitleOption)
          .whereType<MoviePlayerSubtitleOption>()
          .toList();
      final keepsPrevious = options.any(
        (item) => item.subtitleId == previous.selectedSubtitleId,
      );
      final fetchStatus = result.fetchStatus.trim();
      state = state._copyWith(
        subtitleState: MoviePlayerSubtitleState(
          options: options,
          selectedSubtitleId: keepsPrevious
              ? previous.selectedSubtitleId
              : null,
          isLoading: false,
          fetchStatus: fetchStatus.isEmpty ? 'pending' : fetchStatus,
          errorMessage: _subtitleErrorMessageFromResult(result),
        ),
      );
    } catch (_) {
      if (!_isCurrentSubtitle(requestVersion)) return;
      state = state._copyWith(
        subtitleState: MoviePlayerSubtitleState(
          options: const <MoviePlayerSubtitleOption>[],
          selectedSubtitleId: null,
          isLoading: false,
          fetchStatus: 'failed',
          errorMessage: ref
              .read(appLocalizationsProvider)
              .movieProviderRetryLater,
        ),
      );
    }
  }

  void applyAutoThumbnailColumns(int count) {
    if (state.hasManualThumbnailColumnOverride ||
        state.thumbnailColumns == count) {
      return;
    }
    state = state._copyWith(thumbnailColumns: count);
  }

  void setThumbnailColumns(int count) {
    if (state.thumbnailColumns == count &&
        state.hasManualThumbnailColumnOverride) {
      return;
    }
    state = state._copyWith(
      thumbnailColumns: count,
      hasManualThumbnailColumnOverride: true,
    );
  }

  void toggleThumbnailScrollLock() {
    state = state._copyWith(
      isThumbnailScrollLocked: !state.isThumbnailScrollLocked,
    );
  }

  void toggleClipSelectionMode() {
    final entering = !state.clipSelectionMode;
    state = state._copyWith(
      clipSelectionMode: entering,
      clipStartIndex: null,
      clipEndIndex: null,
      isThumbnailScrollLocked: entering ? false : state.isThumbnailScrollLocked,
    );
  }

  void handleClipSelectionTap(int index) {
    if (index < 0 || index >= state.thumbnails.length) return;
    if (state.clipStartIndex == null || state.clipEndIndex != null) {
      state = state._copyWith(clipStartIndex: index, clipEndIndex: null);
    } else if (index != state.clipStartIndex) {
      state = state._copyWith(clipEndIndex: index);
    }
  }

  void clearClipSelection() {
    if (state.clipStartIndex == null && state.clipEndIndex == null) return;
    state = state._copyWith(clipStartIndex: null, clipEndIndex: null);
  }

  void setSelectedSubtitleId(int? subtitleId) {
    final current = state.subtitleState;
    if (subtitleId != null &&
        !current.options.any((item) => item.subtitleId == subtitleId)) {
      return;
    }
    if (current.selectedSubtitleId == subtitleId) return;
    state = state._copyWith(
      subtitleState: MoviePlayerSubtitleState(
        options: current.options,
        selectedSubtitleId: subtitleId,
        isLoading: current.isLoading,
        fetchStatus: current.fetchStatus,
        errorMessage: current.errorMessage,
      ),
    );
  }

  void handleThumbnailTap(int index) {
    if (index < 0 || index >= state.thumbnails.length) return;
    _progressController.setCurrentPlaybackSeconds(
      state.thumbnails[index].offsetSeconds,
    );
    _activeThumbnailIndexNotifier.value = index;
  }

  void handlePlaybackPosition(Duration position) {
    final previousSeconds = _progressController.currentPlaybackSeconds;
    _progressController.handlePlaybackPosition(position);
    if (previousSeconds != _progressController.currentPlaybackSeconds) {
      _updateActiveThumbnailIndex();
    }
  }

  void handlePlaybackPlayingChanged(bool isPlaying) {
    _progressController.handlePlaybackPlayingChanged(isPlaying);
  }

  void resolveResumePrompt() {
    if (!state.isResumeDecisionPending) return;
    state = state._copyWith(
      isResumeDecisionPending: false,
      resumePlaybackPosition: null,
    );
  }

  Future<void> flushPlaybackProgress() => _progressController.flush();

  MovieMediaItemDto? _resolveInitialMedia(List<MovieMediaItemDto> items) {
    final initialMediaId = scope.initialMediaId;
    MovieMediaItemDto? fallback;
    for (final item in items) {
      if (!item.hasPlayableUrl) continue;
      if (initialMediaId != null && item.mediaId == initialMediaId) {
        return item;
      }
      fallback ??= item;
    }
    return fallback;
  }

  MoviePlayerSubtitleOption? _buildSubtitleOption(MovieSubtitleItemDto item) {
    final resolvedUrl = resolveMediaUrl(
      rawUrl: item.url,
      baseUrl: scope.baseUrl,
    );
    if (resolvedUrl == null || resolvedUrl.isEmpty) return null;
    final label = item.displayName(ref.read(appLocalizationsProvider));
    return MoviePlayerSubtitleOption(
      subtitleId: item.subtitleId,
      label: label,
      resolvedUrl: resolvedUrl,
      title: label,
    );
  }

  String? _subtitleErrorMessageFromResult(MovieSubtitleListDto result) {
    final lastError = result.lastError?.trim();
    if (lastError != null && lastError.isNotEmpty) return lastError;
    return result.fetchStatus == 'failed'
        ? ref.read(appLocalizationsProvider).movieProviderSubtitleFetchFailed
        : null;
  }

  void _updateActiveThumbnailIndex() {
    final thumbnails = state.thumbnails;
    if (thumbnails.isEmpty) {
      _activeThumbnailIndexNotifier.value = null;
      return;
    }
    var candidate = 0;
    for (var index = 0; index < thumbnails.length; index++) {
      if (thumbnails[index].offsetSeconds <=
          _progressController.currentPlaybackSeconds) {
        candidate = index;
      } else {
        break;
      }
    }
    _activeThumbnailIndexNotifier.value = candidate;
  }

  String _messageForError(Object error) {
    final l10n = ref.read(appLocalizationsProvider);
    if (error is ApiException &&
        (error.statusCode == 404 || error.error?.code == 'movie_not_found')) {
      return l10n.movieProviderMovieNotFound;
    }
    return l10n.movieProviderPlayerLoadFailed;
  }

  bool _isCurrentLoad(int requestVersion) =>
      ref.mounted && requestVersion == _loadVersion;

  bool _isCurrentThumbnail(int requestVersion, int mediaId) =>
      ref.mounted &&
      requestVersion == _thumbnailVersion &&
      state.selectedMedia?.mediaId == mediaId;

  bool _isCurrentSubtitle(int requestVersion) =>
      ref.mounted && requestVersion == _subtitleVersion;
}
