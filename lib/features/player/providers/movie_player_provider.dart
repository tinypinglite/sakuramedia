import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_playback_progress_controller.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/player/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';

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

const Object _unsetMoviePlayerValue = Object();

@immutable
class MoviePlayerState {
  MoviePlayerState({
    this.movie,
    this.selectedMedia,
    List<MovieMediaThumbnailDto> thumbnails = const <MovieMediaThumbnailDto>[],
    this.isLoading = true,
    this.isThumbnailLoading = false,
    this.isSubtitleLoading = false,
    this.isThumbnailScrollLocked = true,
    this.thumbnailColumns,
    this.hasManualThumbnailColumnOverride = false,
    this.clipSelectionMode = false,
    this.clipStartIndex,
    this.clipEndIndex,
    this.errorMessage,
    this.thumbnailErrorMessage,
    this.subtitleErrorMessage,
    this.subtitleFetchStatus = 'pending',
    List<MoviePlayerSubtitleOption> subtitleOptions =
        const <MoviePlayerSubtitleOption>[],
    this.selectedSubtitleId,
    this.startupPlaybackPosition,
    this.resumePlaybackPosition,
    this.isResumeDecisionPending = false,
  }) : thumbnails = List<MovieMediaThumbnailDto>.unmodifiable(thumbnails),
       subtitleOptions = List<MoviePlayerSubtitleOption>.unmodifiable(
         subtitleOptions,
       );

  final MovieDetailDto? movie;
  final MovieMediaItemDto? selectedMedia;
  final List<MovieMediaThumbnailDto> thumbnails;
  final bool isLoading;
  final bool isThumbnailLoading;
  final bool isSubtitleLoading;
  final bool isThumbnailScrollLocked;
  final int? thumbnailColumns;
  final bool hasManualThumbnailColumnOverride;
  final bool clipSelectionMode;
  final int? clipStartIndex;
  final int? clipEndIndex;
  final String? errorMessage;
  final String? thumbnailErrorMessage;
  final String? subtitleErrorMessage;
  final String subtitleFetchStatus;
  final List<MoviePlayerSubtitleOption> subtitleOptions;
  final int? selectedSubtitleId;
  final Duration? startupPlaybackPosition;
  final Duration? resumePlaybackPosition;
  final bool isResumeDecisionPending;

  bool get usesAutoThumbnailColumns => !hasManualThumbnailColumnOverride;

  MovieMediaThumbnailDto? get clipStartThumbnail =>
      _thumbnailAt(clipStartIndex);

  MovieMediaThumbnailDto? get clipEndThumbnail => _thumbnailAt(clipEndIndex);

  bool get canCreateClip {
    final start = clipStartIndex;
    final end = clipEndIndex;
    return start != null && end != null && start != end;
  }

  int? get clipSelectionDurationSeconds {
    final start = clipStartThumbnail;
    final end = clipEndThumbnail;
    if (start == null || end == null) {
      return null;
    }
    return (end.offsetSeconds - start.offsetSeconds).abs();
  }

  MoviePlayerSubtitleState get subtitleState => MoviePlayerSubtitleState(
    options: subtitleOptions,
    selectedSubtitleId: selectedSubtitleId,
    isLoading: isSubtitleLoading,
    fetchStatus: subtitleFetchStatus,
    errorMessage: subtitleErrorMessage,
  );

  String? resolvedPlayUrl(String baseUrl) =>
      resolveMediaUrl(rawUrl: selectedMedia?.playUrl, baseUrl: baseUrl);

  MovieMediaThumbnailDto? _thumbnailAt(int? index) {
    if (index == null || index < 0 || index >= thumbnails.length) {
      return null;
    }
    return thumbnails[index];
  }

  MoviePlayerState copyWith({
    Object? movie = _unsetMoviePlayerValue,
    Object? selectedMedia = _unsetMoviePlayerValue,
    List<MovieMediaThumbnailDto>? thumbnails,
    bool? isLoading,
    bool? isThumbnailLoading,
    bool? isSubtitleLoading,
    bool? isThumbnailScrollLocked,
    Object? thumbnailColumns = _unsetMoviePlayerValue,
    bool? hasManualThumbnailColumnOverride,
    bool? clipSelectionMode,
    Object? clipStartIndex = _unsetMoviePlayerValue,
    Object? clipEndIndex = _unsetMoviePlayerValue,
    Object? errorMessage = _unsetMoviePlayerValue,
    Object? thumbnailErrorMessage = _unsetMoviePlayerValue,
    Object? subtitleErrorMessage = _unsetMoviePlayerValue,
    String? subtitleFetchStatus,
    List<MoviePlayerSubtitleOption>? subtitleOptions,
    Object? selectedSubtitleId = _unsetMoviePlayerValue,
    Object? startupPlaybackPosition = _unsetMoviePlayerValue,
    Object? resumePlaybackPosition = _unsetMoviePlayerValue,
    bool? isResumeDecisionPending,
  }) {
    return MoviePlayerState(
      movie: identical(movie, _unsetMoviePlayerValue)
          ? this.movie
          : movie as MovieDetailDto?,
      selectedMedia: identical(selectedMedia, _unsetMoviePlayerValue)
          ? this.selectedMedia
          : selectedMedia as MovieMediaItemDto?,
      thumbnails: thumbnails ?? this.thumbnails,
      isLoading: isLoading ?? this.isLoading,
      isThumbnailLoading: isThumbnailLoading ?? this.isThumbnailLoading,
      isSubtitleLoading: isSubtitleLoading ?? this.isSubtitleLoading,
      isThumbnailScrollLocked:
          isThumbnailScrollLocked ?? this.isThumbnailScrollLocked,
      thumbnailColumns: identical(thumbnailColumns, _unsetMoviePlayerValue)
          ? this.thumbnailColumns
          : thumbnailColumns as int?,
      hasManualThumbnailColumnOverride:
          hasManualThumbnailColumnOverride ??
          this.hasManualThumbnailColumnOverride,
      clipSelectionMode: clipSelectionMode ?? this.clipSelectionMode,
      clipStartIndex: identical(clipStartIndex, _unsetMoviePlayerValue)
          ? this.clipStartIndex
          : clipStartIndex as int?,
      clipEndIndex: identical(clipEndIndex, _unsetMoviePlayerValue)
          ? this.clipEndIndex
          : clipEndIndex as int?,
      errorMessage: identical(errorMessage, _unsetMoviePlayerValue)
          ? this.errorMessage
          : errorMessage as String?,
      thumbnailErrorMessage:
          identical(thumbnailErrorMessage, _unsetMoviePlayerValue)
          ? this.thumbnailErrorMessage
          : thumbnailErrorMessage as String?,
      subtitleErrorMessage:
          identical(subtitleErrorMessage, _unsetMoviePlayerValue)
          ? this.subtitleErrorMessage
          : subtitleErrorMessage as String?,
      subtitleFetchStatus: subtitleFetchStatus ?? this.subtitleFetchStatus,
      subtitleOptions: subtitleOptions ?? this.subtitleOptions,
      selectedSubtitleId: identical(selectedSubtitleId, _unsetMoviePlayerValue)
          ? this.selectedSubtitleId
          : selectedSubtitleId as int?,
      startupPlaybackPosition:
          identical(startupPlaybackPosition, _unsetMoviePlayerValue)
          ? this.startupPlaybackPosition
          : startupPlaybackPosition as Duration?,
      resumePlaybackPosition:
          identical(resumePlaybackPosition, _unsetMoviePlayerValue)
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
  bool _isDisposed = false;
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
    ref.onDispose(_disposeResources);
    return MoviePlayerState();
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
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      isResumeDecisionPending: false,
      resumePlaybackPosition: null,
    );

    try {
      final movie = await _dependencies.fetchMovieDetail(
        movieNumber: scope.movieNumber,
      );
      if (!_isCurrentLoad(requestVersion)) {
        return;
      }
      final selectedMedia = _resolveInitialMedia(movie.mediaItems);
      final resolvedStartupPosition =
          startupPosition ?? _resolveExplicitStartupPlaybackPosition();
      final resumePosition = resolvedStartupPosition == null
          ? resolvePlaybackResumePosition(
              storedPositionSeconds:
                  selectedMedia?.progress?.lastPositionSeconds ?? 0,
              durationSeconds: selectedMedia?.durationSeconds ?? 0,
            )
          : null;
      state = _resetSubtitleState(
        state.copyWith(
          movie: movie,
          selectedMedia: selectedMedia,
          thumbnails: const <MovieMediaThumbnailDto>[],
          thumbnailErrorMessage: null,
          isThumbnailLoading: false,
          startupPlaybackPosition: resolvedStartupPosition,
          resumePlaybackPosition: resumePosition,
          isResumeDecisionPending: resumePosition != null,
          clipStartIndex: null,
          clipEndIndex: null,
        ),
      );
      _progressController.reset(
        currentPlaybackSeconds: resolvedStartupPosition?.inSeconds ?? 0,
        lastReportedPositionSeconds: resolvedStartupPosition?.inSeconds,
      );
      _setActiveThumbnailIndex(null);
      await Future.wait<void>(<Future<void>>[
        if (selectedMedia != null) loadThumbnails(),
        loadSubtitles(),
      ]);
      if (_isCurrentLoad(requestVersion)) {
        state = state.copyWith(errorMessage: null);
      }
    } catch (error) {
      if (!_isCurrentLoad(requestVersion)) {
        return;
      }
      state = _resetSubtitleState(
        state.copyWith(
          movie: null,
          selectedMedia: null,
          thumbnails: const <MovieMediaThumbnailDto>[],
          thumbnailErrorMessage: null,
          isThumbnailLoading: false,
          startupPlaybackPosition: null,
          resumePlaybackPosition: null,
          isResumeDecisionPending: false,
          errorMessage: _messageForError(error),
        ),
      );
      _setActiveThumbnailIndex(null);
    } finally {
      if (_isCurrentLoad(requestVersion)) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<void> loadThumbnails() async {
    final media = state.selectedMedia;
    if (media == null) {
      state = state.copyWith(
        thumbnails: const <MovieMediaThumbnailDto>[],
        thumbnailErrorMessage: null,
      );
      _setActiveThumbnailIndex(null);
      return;
    }
    final requestVersion = ++_thumbnailVersion;
    state = state.copyWith(
      isThumbnailLoading: true,
      thumbnailErrorMessage: null,
      clipStartIndex: null,
      clipEndIndex: null,
    );
    try {
      final thumbnails = await _dependencies.fetchMediaThumbnails(
        mediaId: media.mediaId,
      );
      if (!_isCurrentThumbnail(requestVersion, media.mediaId)) {
        return;
      }
      state = state.copyWith(thumbnails: thumbnails);
      _updateActiveThumbnailIndex();
    } catch (_) {
      if (!_isCurrentThumbnail(requestVersion, media.mediaId)) {
        return;
      }
      state = state.copyWith(
        thumbnails: const <MovieMediaThumbnailDto>[],
        thumbnailErrorMessage: ref
            .read(appLocalizationsProvider)
            .movieProviderRetryLater,
      );
      _setActiveThumbnailIndex(null);
    } finally {
      if (_isCurrentThumbnail(requestVersion, media.mediaId)) {
        state = state.copyWith(isThumbnailLoading: false);
      }
    }
  }

  /// 重新拉取字幕列表，并保留用户已有的选择。
  Future<void> loadSubtitles() async {
    final fetch = _dependencies.fetchMovieSubtitles;
    if (fetch == null) {
      state = _resetSubtitleState(
        state,
      ).copyWith(subtitleFetchStatus: 'unsupported');
      return;
    }
    final requestVersion = ++_subtitleVersion;
    final previousSelectedSubtitleId = state.selectedSubtitleId;
    state = state.copyWith(isSubtitleLoading: true, subtitleErrorMessage: null);
    try {
      final result = await fetch(movieNumber: scope.movieNumber);
      if (!_isCurrentSubtitle(requestVersion)) {
        return;
      }
      final options = result.items
          .map(_buildSubtitleOption)
          .whereType<MoviePlayerSubtitleOption>()
          .toList(growable: false);
      final keepsPreviousSelection = options.any(
        (item) => item.subtitleId == previousSelectedSubtitleId,
      );
      state = state.copyWith(
        subtitleFetchStatus: result.fetchStatus.trim().isEmpty
            ? 'pending'
            : result.fetchStatus.trim(),
        subtitleOptions: options,
        selectedSubtitleId: keepsPreviousSelection
            ? previousSelectedSubtitleId
            : null,
        subtitleErrorMessage: _subtitleErrorMessageFromResult(result),
      );
    } catch (_) {
      if (!_isCurrentSubtitle(requestVersion)) {
        return;
      }
      state = state.copyWith(
        subtitleFetchStatus: 'failed',
        subtitleOptions: const <MoviePlayerSubtitleOption>[],
        selectedSubtitleId: null,
        subtitleErrorMessage: ref
            .read(appLocalizationsProvider)
            .movieProviderRetryLater,
      );
    } finally {
      if (_isCurrentSubtitle(requestVersion)) {
        state = state.copyWith(isSubtitleLoading: false);
      }
    }
  }

  void applyAutoThumbnailColumns(int count) {
    if (state.hasManualThumbnailColumnOverride ||
        state.thumbnailColumns == count) {
      return;
    }
    state = state.copyWith(thumbnailColumns: count);
  }

  void setThumbnailColumns(int count) {
    if (state.thumbnailColumns == count &&
        state.hasManualThumbnailColumnOverride) {
      return;
    }
    state = state.copyWith(
      thumbnailColumns: count,
      hasManualThumbnailColumnOverride: true,
    );
  }

  void toggleThumbnailScrollLock() {
    state = state.copyWith(
      isThumbnailScrollLocked: !state.isThumbnailScrollLocked,
    );
  }

  void toggleClipSelectionMode() {
    final entering = !state.clipSelectionMode;
    state = state.copyWith(
      clipSelectionMode: entering,
      clipStartIndex: null,
      clipEndIndex: null,
      isThumbnailScrollLocked: entering ? false : state.isThumbnailScrollLocked,
    );
  }

  void handleClipSelectionTap(int index) {
    if (index < 0 || index >= state.thumbnails.length) {
      return;
    }
    if (state.clipStartIndex == null || state.clipEndIndex != null) {
      state = state.copyWith(clipStartIndex: index, clipEndIndex: null);
    } else if (index != state.clipStartIndex) {
      state = state.copyWith(clipEndIndex: index);
    }
  }

  void clearClipSelection() {
    if (state.clipStartIndex == null && state.clipEndIndex == null) {
      return;
    }
    state = state.copyWith(clipStartIndex: null, clipEndIndex: null);
  }

  void setSelectedSubtitleId(int? subtitleId) {
    if (subtitleId != null &&
        !state.subtitleOptions.any((item) => item.subtitleId == subtitleId)) {
      return;
    }
    if (state.selectedSubtitleId == subtitleId) {
      return;
    }
    state = state.copyWith(selectedSubtitleId: subtitleId);
  }

  void handleThumbnailTap(int index) {
    if (index < 0 || index >= state.thumbnails.length) {
      return;
    }
    _progressController.setCurrentPlaybackSeconds(
      state.thumbnails[index].offsetSeconds,
    );
    _setActiveThumbnailIndex(index);
  }

  void handlePlaybackPosition(Duration position) {
    final previousSeconds = _progressController.currentPlaybackSeconds;
    _progressController.handlePlaybackPosition(position);
    if (previousSeconds == _progressController.currentPlaybackSeconds) {
      return;
    }
    _updateActiveThumbnailIndex();
  }

  void handlePlaybackPlayingChanged(bool isPlaying) {
    _progressController.handlePlaybackPlayingChanged(isPlaying);
  }

  void resolveResumePrompt() {
    if (!state.isResumeDecisionPending) {
      return;
    }
    state = state.copyWith(
      isResumeDecisionPending: false,
      resumePlaybackPosition: null,
    );
  }

  Future<void> flushPlaybackProgress() => _progressController.flush();

  MovieMediaItemDto? _resolveInitialMedia(List<MovieMediaItemDto> items) {
    final initialMediaId = scope.initialMediaId;
    MovieMediaItemDto? fallback;
    for (final item in items) {
      if (!item.hasPlayableUrl) {
        continue;
      }
      if (initialMediaId != null && item.mediaId == initialMediaId) {
        return item;
      }
      fallback ??= item;
    }
    return fallback;
  }

  Duration? _resolveExplicitStartupPlaybackPosition() {
    final seconds = scope.initialPositionSeconds;
    return seconds != null && seconds > 0 ? Duration(seconds: seconds) : null;
  }

  MoviePlayerSubtitleOption? _buildSubtitleOption(MovieSubtitleItemDto item) {
    final resolvedUrl = resolveMediaUrl(
      rawUrl: item.url,
      baseUrl: scope.baseUrl,
    );
    if (resolvedUrl == null || resolvedUrl.isEmpty) {
      return null;
    }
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
    if (lastError != null && lastError.isNotEmpty) {
      return lastError;
    }
    return result.fetchStatus == 'failed'
        ? ref.read(appLocalizationsProvider).movieProviderSubtitleFetchFailed
        : null;
  }

  MoviePlayerState _resetSubtitleState(MoviePlayerState current) {
    return current.copyWith(
      isSubtitleLoading: false,
      subtitleErrorMessage: null,
      subtitleFetchStatus: 'pending',
      subtitleOptions: const <MoviePlayerSubtitleOption>[],
      selectedSubtitleId: null,
    );
  }

  void _updateActiveThumbnailIndex() {
    final thumbnails = state.thumbnails;
    if (thumbnails.isEmpty) {
      _setActiveThumbnailIndex(null);
      return;
    }
    var candidate = 0;
    for (var index = 0; index < thumbnails.length; index++) {
      if (thumbnails[index].offsetSeconds <=
          _progressController.currentPlaybackSeconds) {
        candidate = index;
        continue;
      }
      break;
    }
    _setActiveThumbnailIndex(candidate);
  }

  void _setActiveThumbnailIndex(int? index) {
    if (_activeThumbnailIndexNotifier.value != index) {
      _activeThumbnailIndexNotifier.value = index;
    }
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
      !_isDisposed && requestVersion == _loadVersion;

  bool _isCurrentThumbnail(int requestVersion, int mediaId) =>
      !_isDisposed &&
      requestVersion == _thumbnailVersion &&
      state.selectedMedia?.mediaId == mediaId;

  bool _isCurrentSubtitle(int requestVersion) =>
      !_isDisposed && requestVersion == _subtitleVersion;

  void _disposeResources() {
    // 页面 dispose 会先显式 flush；这里不再重复：ref 生命周期回调中读 state 会
    // 触发 riverpod 3.x 的 `_debugCallbackStack` 断言。
    _isDisposed = true;
    _loadVersion += 1;
    _thumbnailVersion += 1;
    _subtitleVersion += 1;
    _progressController.dispose();
    _activeThumbnailIndexNotifier.dispose();
  }
}
