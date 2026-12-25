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
import 'package:sakuramedia/features/player/data/online_subtitle_source.dart';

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

enum MoviePlayerOnlineSubtitleSearchStatus { idle, searching, loaded, failed }

class MoviePlayerSubtitleOption {
  const MoviePlayerSubtitleOption({
    required this.subtitleId,
    required this.label,
    required this.resolvedUrl,
    this.title,
    this.isOnline = false,
  });

  final int subtitleId;
  final String label;
  final String resolvedUrl;
  final String? title;
  final bool isOnline;
}

class MoviePlayerSubtitleState {
  const MoviePlayerSubtitleState({
    required this.options,
    required this.selectedSubtitleId,
    required this.isLoading,
    required this.fetchStatus,
    required this.errorMessage,
    this.onlineSearchStatus = MoviePlayerOnlineSubtitleSearchStatus.idle,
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
  final MoviePlayerOnlineSubtitleSearchStatus onlineSearchStatus;

  MoviePlayerSubtitleState _copyWith({
    List<MoviePlayerSubtitleOption>? options,
    Object? selectedSubtitleId = _unset,
    bool? isLoading,
    String? fetchStatus,
    Object? errorMessage = _unset,
    MoviePlayerOnlineSubtitleSearchStatus? onlineSearchStatus,
  }) {
    return MoviePlayerSubtitleState(
      options: options ?? this.options,
      selectedSubtitleId: identical(selectedSubtitleId, _unset)
          ? this.selectedSubtitleId
          : selectedSubtitleId as int?,
      isLoading: isLoading ?? this.isLoading,
      fetchStatus: fetchStatus ?? this.fetchStatus,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      onlineSearchStatus: onlineSearchStatus ?? this.onlineSearchStatus,
    );
  }
}

const Object _unset = Object();

@immutable
class MoviePlayerState {
  const MoviePlayerState({
    this.movie,
    this.selectedMedia,
    this.thumbnails = const <MovieMediaThumbnailDto>[],
    this.markedThumbnailIds = const <int>{},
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
  final Set<int> markedThumbnailIds;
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
    Set<int>? markedThumbnailIds,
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
      markedThumbnailIds: markedThumbnailIds ?? this.markedThumbnailIds,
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

/// 单个播放器路由的业务状态；页面离开后自动销毁并停止定时上报。
final moviePlayerProvider = NotifierProvider.autoDispose
    .family<MoviePlayer, MoviePlayerState, MoviePlayerScope>(MoviePlayer.new);

class MoviePlayer extends Notifier<MoviePlayerState> {
  MoviePlayer(this.scope);

  final MoviePlayerScope scope;

  late final MediaPlaybackProgressController _progressController;
  final ValueNotifier<int?> _activeThumbnailIndexNotifier = ValueNotifier<int?>(
    null,
  );
  bool? _scrollLockBeforeClipMode;
  int _loadVersion = 0;
  int _thumbnailVersion = 0;
  int _subtitleVersion = 0;
  int _onlineSubtitleVersion = 0;

  @override
  MoviePlayerState build() {
    _progressController = MediaPlaybackProgressController(
      reportProgress: ({required mediaId, required positionSeconds}) async {
        await ref
            .read(mediaApiProvider)
            .updateMediaProgress(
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
  ValueListenable<int?> get activeThumbnailIndexListenable =>
      _activeThumbnailIndexNotifier;

  Future<void> load({Duration? startupPosition}) async {
    final requestVersion = ++_loadVersion;
    _thumbnailVersion += 1;
    _subtitleVersion += 1;
    _onlineSubtitleVersion += 1;
    _scrollLockBeforeClipMode = null;
    _progressController.reset();
    state = state._copyWith(
      isLoading: true,
      errorMessage: null,
      isResumeDecisionPending: false,
      resumePlaybackPosition: null,
    );

    try {
      final movie = await ref
          .read(moviesApiProvider)
          .getMovieDetail(movieNumber: scope.movieNumber);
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
        markedThumbnailIds: {
          for (final point in selectedMedia?.points ?? const [])
            if (point.thumbnailId > 0) point.thumbnailId,
        },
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
      final thumbnails = await ref
          .read(mediaApiProvider)
          .getMediaThumbnails(mediaId: media.mediaId);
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

  /// 重新拉取字幕列表，并保留用户已有的选择与在线字幕状态。
  Future<void> loadSubtitles() async {
    final requestVersion = ++_subtitleVersion;
    final previous = state.subtitleState;
    state = state._copyWith(
      subtitleState: previous._copyWith(isLoading: true, errorMessage: null),
    );
    try {
      final result = await ref
          .read(moviesApiProvider)
          .getMovieSubtitles(movieNumber: scope.movieNumber);
      if (!_isCurrentSubtitle(requestVersion)) return;
      final serverOptions = result.items
          .map(_buildSubtitleOption)
          .whereType<MoviePlayerSubtitleOption>()
          .toList();
      final latest = state.subtitleState;
      final onlineOptions = latest.options
          .where((item) => item.isOnline)
          .toList();
      final options = <MoviePlayerSubtitleOption>[
        ...serverOptions,
        ...onlineOptions,
      ];
      final keepsPrevious = options.any(
        (item) => item.subtitleId == latest.selectedSubtitleId,
      );
      final fetchStatus = result.fetchStatus.trim();
      state = state._copyWith(
        subtitleState: latest._copyWith(
          options: options,
          selectedSubtitleId: keepsPrevious
              ? latest.selectedSubtitleId
              : null,
          isLoading: false,
          fetchStatus: fetchStatus.isEmpty ? 'pending' : fetchStatus,
          errorMessage: _subtitleErrorMessageFromResult(result),
        ),
      );
    } catch (_) {
      if (!_isCurrentSubtitle(requestVersion)) return;
      final latest = state.subtitleState;
      final onlineOptions = latest.options
          .where((item) => item.isOnline)
          .toList();
      final keepsPrevious = onlineOptions.any(
        (item) => item.subtitleId == latest.selectedSubtitleId,
      );
      state = state._copyWith(
        subtitleState: latest._copyWith(
          options: onlineOptions,
          selectedSubtitleId: keepsPrevious
              ? latest.selectedSubtitleId
              : null,
          isLoading: false,
          fetchStatus: 'failed',
          errorMessage: ref
              .read(appLocalizationsProvider)
              .movieProviderRetryLater,
        ),
      );
    }
  }

  /// 按需检索在线字幕并追加到字幕选项列表。
  Future<void> searchOnlineSubtitles() async {
    final current = state.subtitleState;
    if (current.onlineSearchStatus ==
            MoviePlayerOnlineSubtitleSearchStatus.searching ||
        current.options.any((item) => item.isOnline)) {
      return;
    }

    final requestVersion = ++_onlineSubtitleVersion;
    state = state._copyWith(
      subtitleState: current._copyWith(
        onlineSearchStatus: MoviePlayerOnlineSubtitleSearchStatus.searching,
      ),
    );
    try {
      final subtitles = await fetchOnlineSubtitles(
        ref.read(apiClientProvider),
        movieNumber: scope.movieNumber,
        targetDurationSeconds: state.selectedMedia?.durationSeconds,
      );
      if (!_isCurrentOnlineSubtitle(requestVersion)) return;
      final latest = state.subtitleState;
      state = state._copyWith(
        subtitleState: latest._copyWith(
          options: <MoviePlayerSubtitleOption>[
            ...latest.options,
            for (var index = 0; index < subtitles.length; index++)
              MoviePlayerSubtitleOption(
                // 在线字幕不落库，使用负 ID 与后端正数 subtitleId 区分。
                subtitleId: -(index + 1),
                label: subtitles[index].label,
                resolvedUrl: subtitles[index].url,
                title: subtitles[index].label,
                isOnline: true,
              ),
          ],
          onlineSearchStatus: MoviePlayerOnlineSubtitleSearchStatus.loaded,
        ),
      );
    } catch (error) {
      debugPrint(
        '[online-subtitles] search failed for ${scope.movieNumber}: $error',
      );
      if (!_isCurrentOnlineSubtitle(requestVersion)) return;
      state = state._copyWith(
        subtitleState: state.subtitleState._copyWith(
          onlineSearchStatus: MoviePlayerOnlineSubtitleSearchStatus.failed,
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
    _scrollLockBeforeClipMode = null;
    state = state._copyWith(
      isThumbnailScrollLocked: !state.isThumbnailScrollLocked,
    );
  }

  void toggleClipSelectionMode() {
    final entering = !state.clipSelectionMode;
    final bool nextScrollLocked;
    if (entering) {
      _scrollLockBeforeClipMode = state.isThumbnailScrollLocked;
      nextScrollLocked = false;
    } else {
      nextScrollLocked =
          _scrollLockBeforeClipMode ?? state.isThumbnailScrollLocked;
      _scrollLockBeforeClipMode = null;
    }
    state = state._copyWith(
      clipSelectionMode: entering,
      clipStartIndex: null,
      clipEndIndex: null,
      isThumbnailScrollLocked: nextScrollLocked,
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

  void setThumbnailMarked(int thumbnailId, {required bool marked}) {
    final ids = state.markedThumbnailIds;
    if (thumbnailId <= 0 || ids.contains(thumbnailId) == marked) return;
    state = state._copyWith(
      markedThumbnailIds: marked
          ? {...ids, thumbnailId}
          : ids.where((id) => id != thumbnailId).toSet(),
    );
  }

  void setSelectedSubtitleId(int? subtitleId) {
    final current = state.subtitleState;
    if (subtitleId != null &&
        !current.options.any((item) => item.subtitleId == subtitleId)) {
      return;
    }
    if (current.selectedSubtitleId == subtitleId) return;
    state = state._copyWith(
      subtitleState: current._copyWith(selectedSubtitleId: subtitleId),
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

  bool _isCurrentOnlineSubtitle(int requestVersion) =>
      ref.mounted && requestVersion == _onlineSubtitleVersion;
}
