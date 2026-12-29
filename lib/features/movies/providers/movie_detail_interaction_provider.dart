import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/image_save_service.dart';
import 'package:sakuramedia/features/media/data/media_point_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_detail_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_dialog.dart';

const Object _kSentinel = Object();

enum MovieDetailActionResultStatus { success, warning, error, ignored }

@immutable
class MovieDetailActionResult {
  const MovieDetailActionResult({required this.status, this.message});

  const MovieDetailActionResult.success([this.message])
    : status = MovieDetailActionResultStatus.success;

  const MovieDetailActionResult.warning(this.message)
    : status = MovieDetailActionResultStatus.warning;

  const MovieDetailActionResult.error(this.message)
    : status = MovieDetailActionResultStatus.error;

  const MovieDetailActionResult.ignored()
    : status = MovieDetailActionResultStatus.ignored,
      message = null;

  final MovieDetailActionResultStatus status;
  final String? message;

  bool get succeeded => status == MovieDetailActionResultStatus.success;
}

@immutable
class MovieDetailDerived {
  const MovieDetailDerived({
    required this.mediaItems,
    required this.points,
    required this.isSubscribed,
    required this.isBlacklisted,
    required this.isCollection,
    required this.isWatched,
    required this.isActionControlsLocked,
    required this.selectedMedia,
  });

  final List<MovieMediaItemDto> mediaItems;
  final List<MovieMediaPointDto> points;
  final bool isSubscribed;
  final bool isBlacklisted;
  final bool isCollection;

  /// 任一媒体已看完即视为影片已看；标记动作按它切换“已看/未看”。
  final bool isWatched;
  final bool isActionControlsLocked;
  final MovieMediaItemDto? selectedMedia;
}

@immutable
class MovieDetailInteractionState {
  const MovieDetailInteractionState({
    this.pointsOverride,
    this.selectedMediaId,
    this.isSubscribedOverride,
    this.isBlacklistedOverride,
    this.isCollectionOverride,
    this.isSubscriptionUpdating = false,
    this.isLaunchingPlayback = false,
    this.deletingMediaId,
    this.activeMovieAction,
  });

  /// 本地增删标记后的影片级时刻；null 表示沿用服务端返回。
  final List<MovieMediaPointDto>? pointsOverride;
  final int? selectedMediaId;
  final bool? isSubscribedOverride;
  final bool? isBlacklistedOverride;
  final bool? isCollectionOverride;
  final bool isSubscriptionUpdating;
  final bool isLaunchingPlayback;
  final int? deletingMediaId;
  final MovieDetailActionType? activeMovieAction;

  bool get isActionLocked =>
      isSubscriptionUpdating || activeMovieAction != null;

  MovieDetailInteractionState copyWith({
    Object? pointsOverride = _kSentinel,
    Object? selectedMediaId = _kSentinel,
    Object? isSubscribedOverride = _kSentinel,
    Object? isBlacklistedOverride = _kSentinel,
    Object? isCollectionOverride = _kSentinel,
    bool? isSubscriptionUpdating,
    bool? isLaunchingPlayback,
    Object? deletingMediaId = _kSentinel,
    Object? activeMovieAction = _kSentinel,
  }) {
    return MovieDetailInteractionState(
      pointsOverride: identical(pointsOverride, _kSentinel)
          ? this.pointsOverride
          : pointsOverride as List<MovieMediaPointDto>?,
      selectedMediaId: identical(selectedMediaId, _kSentinel)
          ? this.selectedMediaId
          : selectedMediaId as int?,
      isSubscribedOverride: identical(isSubscribedOverride, _kSentinel)
          ? this.isSubscribedOverride
          : isSubscribedOverride as bool?,
      isBlacklistedOverride: identical(isBlacklistedOverride, _kSentinel)
          ? this.isBlacklistedOverride
          : isBlacklistedOverride as bool?,
      isCollectionOverride: identical(isCollectionOverride, _kSentinel)
          ? this.isCollectionOverride
          : isCollectionOverride as bool?,
      isSubscriptionUpdating:
          isSubscriptionUpdating ?? this.isSubscriptionUpdating,
      isLaunchingPlayback: isLaunchingPlayback ?? this.isLaunchingPlayback,
      deletingMediaId: identical(deletingMediaId, _kSentinel)
          ? this.deletingMediaId
          : deletingMediaId as int?,
      activeMovieAction: identical(activeMovieAction, _kSentinel)
          ? this.activeMovieAction
          : activeMovieAction as MovieDetailActionType?,
    );
  }

  MovieDetailDerived derive(MovieDetailDto movie) {
    final mediaItems = movie.mediaItems;
    final selectedMedia =
        mediaItems
            .where((item) => item.mediaId == selectedMediaId)
            .firstOrNull ??
        mediaItems.firstOrNull;
    return MovieDetailDerived(
      mediaItems: mediaItems,
      points: pointsOverride ?? movie.points,
      isSubscribed: isSubscribedOverride ?? movie.isSubscribed,
      isBlacklisted: isBlacklistedOverride ?? movie.isBlacklisted,
      isCollection: isCollectionOverride ?? movie.isCollection,
      isWatched: mediaItems.any((item) => item.progress?.finished ?? false),
      isActionControlsLocked: isActionLocked,
      selectedMedia: selectedMedia,
    );
  }
}

final movieDetailInteractionProvider = NotifierProvider.autoDispose
    .family<MovieDetailInteraction, MovieDetailInteractionState, String>(
      MovieDetailInteraction.new,
    );

class MovieDetailInteraction extends Notifier<MovieDetailInteractionState> {
  MovieDetailInteraction(this.movieNumber);

  final String movieNumber;

  @override
  MovieDetailInteractionState build() {
    ref.listen(movieBlacklistEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || !ref.mounted) return;
      for (final change in changes) {
        if (change.movieNumber != movieNumber) continue;
        if (state.isBlacklistedOverride != change.isBlacklisted) {
          state = state.copyWith(isBlacklistedOverride: change.isBlacklisted);
        }
      }
    });
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || !ref.mounted) return;
      for (final change in changes) {
        if (change.movieNumber != movieNumber) continue;
        state = state.copyWith(
          isSubscribedOverride: change.isSubscribed,
          isBlacklistedOverride: change.isSubscribed
              ? false
              : state.isBlacklistedOverride,
        );
      }
    });
    ref.listen(movieCollectionTypeEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || !ref.mounted) return;
      for (final change in changes) {
        if (change.movieNumber != movieNumber) continue;
        final nextCollection =
            change.targetType == MovieCollectionType.collection;
        if (state.isCollectionOverride != nextCollection) {
          state = state.copyWith(isCollectionOverride: nextCollection);
        }
      }
    });
    return const MovieDetailInteractionState();
  }

  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  Future<MovieDetailActionResult> _runLockedAction(
    MovieDetailActionType action, {
    required String fallbackError,
    required Future<MovieDetailActionResult> Function() work,
  }) async {
    if (state.isActionLocked) {
      return const MovieDetailActionResult.ignored();
    }
    state = state.copyWith(activeMovieAction: action);
    try {
      return await work();
    } catch (error) {
      return MovieDetailActionResult.error(
        ref.apiErrorMessage(error, fallback: fallbackError),
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(activeMovieAction: null);
      }
    }
  }

  Future<MovieDetailActionResult> reloadPlaylistMembership() async {
    try {
      final movie = await ref
          .read(moviesApiProvider)
          .getMovieDetail(movieNumber: movieNumber);
      if (!ref.mounted) {
        return const MovieDetailActionResult.ignored();
      }
      ref.read(movieDetailProvider(movieNumber).notifier).applyMovie(movie);
      return const MovieDetailActionResult.success();
    } catch (error) {
      return MovieDetailActionResult.error(
        ref.apiErrorMessage(
          error,
          fallback: _l10n.moviePagePlaylistUpdateFailed,
        ),
      );
    }
  }

  Future<void> loadMovieCollectionStatus() async {
    try {
      final status = await ref
          .read(moviesApiProvider)
          .getMovieCollectionStatus(movieNumber: movieNumber);
      if (!ref.mounted) return;
      state = state.copyWith(isCollectionOverride: status.isCollection);
    } catch (_) {
      // 集合状态接口异常时回退到详情响应自带的 isCollection 字段。
    }
  }

  Future<MovieDetailActionResult> toggleCollection({
    required bool isCollection,
  }) {
    final targetType = isCollection
        ? MovieCollectionType.single
        : MovieCollectionType.collection;
    return _runLockedAction(
      MovieDetailActionType.toggleCollectionType,
      fallbackError: _l10n.moviePageCollectionUpdateFailed,
      work: () async {
        final result = await ref
            .read(moviesApiProvider)
            .updateMovieCollectionType(
              movieNumbers: <String>[movieNumber],
              collectionType: targetType,
            );
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        if (result.updatedCount <= 0) {
          return MovieDetailActionResult.warning(
            _l10n.moviePageCollectionNotMatched,
          );
        }
        state = state.copyWith(isCollectionOverride: !isCollection);
        ref
            .read(movieCollectionTypeEventsProvider.notifier)
            .reportChange(movieNumber: movieNumber, targetType: targetType);
        return MovieDetailActionResult.success(
          targetType == MovieCollectionType.collection
              ? _l10n.moviePageMarkedAsCollection
              : _l10n.moviePageMarkedAsSingle,
        );
      },
    );
  }

  Future<MovieDetailActionResult> deleteMedia(int mediaId) async {
    if (state.deletingMediaId != null) {
      return const MovieDetailActionResult.ignored();
    }
    state = state.copyWith(deletingMediaId: mediaId);
    try {
      await ref.read(mediaApiProvider).deleteMedia(mediaId: mediaId);
      await _refreshAfterMediaDelete(deletedMediaId: mediaId);
      return MovieDetailActionResult.success(_l10n.moviePageMediaDeleted);
    } catch (error) {
      return MovieDetailActionResult.error(
        ref.apiErrorMessage(error, fallback: _l10n.moviePageMediaDeleteFailed),
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(deletingMediaId: null);
      }
    }
  }

  Future<void> _refreshAfterMediaDelete({required int deletedMediaId}) async {
    final detailNotifier = ref.read(movieDetailProvider(movieNumber).notifier);
    try {
      await detailNotifier.refresh();
    } catch (_) {
      return;
    }
    if (!ref.mounted) return;
    detailNotifier.reportView();
    final movie = ref.read(movieDetailProvider(movieNumber)).movie;
    if (movie != null) {
      ref
          .read(movieMediaEventsProvider.notifier)
          .reportChange(
            MovieMediaChange(
              movieNumber: movie.movieNumber,
              canPlay: movie.canPlay,
              isSubscribed: movie.isSubscribed,
            ),
          );
    }
    resetAfterRefresh(deletedMediaId: deletedMediaId);
    await loadMovieCollectionStatus();
  }

  Future<MovieDetailActionResult> refreshAfterTagAssignment() async {
    try {
      await ref.read(movieDetailProvider(movieNumber).notifier).refresh();
      return MovieDetailActionResult.success(_l10n.mediaTagsAssignmentSaved);
    } catch (_) {
      return MovieDetailActionResult.warning(
        _l10n.mediaTagsAssignmentSavedRefreshFailed,
      );
    }
  }

  void resetAfterRefresh({int? deletedMediaId}) {
    if (!ref.mounted) return;
    final refreshedMediaItems =
        ref.read(movieDetailProvider(movieNumber)).movie?.mediaItems ??
        const <MovieMediaItemDto>[];
    final currentId = state.selectedMediaId;
    final keepCurrent =
        currentId != null &&
        currentId != deletedMediaId &&
        refreshedMediaItems.any((item) => item.mediaId == currentId);
    state = state.copyWith(
      pointsOverride: null,
      selectedMediaId: keepCurrent
          ? currentId
          : refreshedMediaItems.firstOrNull?.mediaId,
      isSubscribedOverride: null,
      isBlacklistedOverride: null,
      isCollectionOverride: null,
    );
  }

  void selectMedia(MovieMediaItemDto mediaItem) {
    state = state.copyWith(selectedMediaId: mediaItem.mediaId);
  }

  Future<ImageSaveResult> savePointImage(MovieMediaPointDto point) async {
    final imageUrl = resolvePointImageUrl(point);
    if (imageUrl.isEmpty) {
      return const ImageSaveResult(status: ImageSaveStatus.cancelled);
    }
    return ImageSaveService(
      fetchBytes: ref.read(apiClientProvider).getBytes,
    ).saveImageFromUrl(
      imageUrl: imageUrl,
      fileName: buildPointFileName(movieNumber, point),
      dialogTitle: _l10n.moviePageSaveToLocal,
      l10n: _l10n,
    );
  }

  Future<MovieDetailActionResult> toggleMediaPoint(
    int mediaId,
    MovieMediaPointDto point,
    MovieMediaPointDto? existingPoint,
  ) async {
    try {
      if (existingPoint == null) {
        final createdPoint = await ref
            .read(mediaApiProvider)
            .createMediaPoint(mediaId: mediaId, thumbnailId: point.thumbnailId);
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        applyPointsOverride(<MovieMediaPointDto>[
          ..._currentPoints(),
          movieMediaPointFromMediaPoint(
            createdPoint,
            mediaId: mediaId,
            fallback: point,
          ),
        ]);
        return MovieDetailActionResult.success(_l10n.moviePageMarkAdded);
      }

      await ref
          .read(mediaApiProvider)
          .deleteMediaPoint(pointId: existingPoint.pointId);
      if (!ref.mounted) return const MovieDetailActionResult.ignored();
      removePoint(existingPoint.pointId);
      return MovieDetailActionResult.success(_l10n.moviePageMarkRemoved);
    } catch (error) {
      return MovieDetailActionResult.error(
        ref.apiErrorMessage(error, fallback: _l10n.moviePageMarkUpdateFailed),
      );
    }
  }

  List<MovieMediaPointDto> _currentPoints() =>
      state.pointsOverride ??
      ref.read(movieDetailProvider(movieNumber)).movie?.points ??
      const <MovieMediaPointDto>[];

  MovieMediaPointDto? findCurrentPoint(int pointId) =>
      _currentPoints().where((point) => point.pointId == pointId).firstOrNull;

  void applyPointsOverride(List<MovieMediaPointDto> points) {
    if (!ref.mounted) return;
    state = state.copyWith(pointsOverride: points);
  }

  void removePoint(int pointId) => applyPointsOverride(
    _currentPoints().where((point) => point.pointId != pointId).toList(),
  );

  Future<MovieSubscriptionToggleResult> toggleSubscription({
    required bool isSubscribed,
  }) async {
    if (state.isSubscriptionUpdating) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    state = state.copyWith(isSubscriptionUpdating: true);
    try {
      final result = await toggleMovieSubscriptionRequest(
        ref,
        movieNumber: movieNumber,
        isSubscribed: isSubscribed,
        subscribeFailureMessage: _l10n.moviePageSubscribeFailed,
        unsubscribeFailureMessage: _l10n.moviePageUnsubscribeFailed,
      );
      if (ref.mounted &&
          (result.status == MovieSubscriptionToggleStatus.subscribed ||
              result.status == MovieSubscriptionToggleStatus.unsubscribed)) {
        final nextSubscribed =
            result.status == MovieSubscriptionToggleStatus.subscribed;
        state = state.copyWith(
          isSubscribedOverride: nextSubscribed,
          isBlacklistedOverride: nextSubscribed
              ? false
              : state.isBlacklistedOverride,
        );
        _reportSubscriptionChange(result);
      }
      return result;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSubscriptionUpdating: false);
      }
    }
  }

  Future<MovieDetailActionResult> toggleFavorite({
    required MovieDetailDto movie,
    required bool isFavorite,
  }) async {
    if (state.isActionLocked) {
      return const MovieDetailActionResult.ignored();
    }
    final playlistId = movie.favoritePlaylistId;
    if (playlistId == null) {
      return MovieDetailActionResult.warning(
        _l10n.moviePageFavoriteListNotReady,
      );
    }
    return _runLockedAction(
      MovieDetailActionType.toggleFavorite,
      fallbackError: isFavorite
          ? _l10n.moviePageFavoriteRemoveFailed
          : _l10n.moviePageFavoriteAddFailed,
      work: () async {
        final api = ref.read(playlistsApiProvider);
        if (isFavorite) {
          await api.removeMovieFromPlaylist(
            playlistId: playlistId,
            movieNumber: movie.movieNumber,
          );
        } else {
          await api.addMovieToPlaylist(
            playlistId: playlistId,
            movieNumber: movie.movieNumber,
          );
        }
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        ref.invalidate(
          movieSummaryProvider(
            MovieSummaryScope.playlist(playlistId: playlistId),
          ),
        );
        ref.invalidate(playlistDetailProvider(playlistId));
        ref.invalidate(systemPlaylistProvider(PlaylistKind.favorites));
        final refreshed = await reloadPlaylistMembership();
        if (!refreshed.succeeded) return refreshed;
        return MovieDetailActionResult.success(
          isFavorite
              ? _l10n.moviePageFavoriteRemoved
              : _l10n.moviePageFavoriteAdded,
        );
      },
    );
  }

  Future<MovieDetailActionResult> setBlacklisted({
    required bool isBlacklisted,
  }) {
    return _runLockedAction(
      MovieDetailActionType.toggleBlacklist,
      fallbackError: isBlacklisted
          ? _l10n.moviePageBlacklistFailed
          : _l10n.moviePageUnblacklistFailed,
      work: () async {
        await ref
            .read(moviesApiProvider)
            .setMoviesBlacklisted(
              movieNumbers: <String>[movieNumber],
              isBlacklisted: isBlacklisted,
            );
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        state = state.copyWith(isBlacklistedOverride: isBlacklisted);
        ref
            .read(movieBlacklistEventsProvider.notifier)
            .reportChange(
              movieNumber: movieNumber,
              isBlacklisted: isBlacklisted,
            );
        return MovieDetailActionResult.success(
          isBlacklisted
              ? _l10n.moviePageBlacklisted
              : _l10n.moviePageUnblacklisted,
        );
      },
    );
  }

  Future<MovieDetailActionResult> setWatchState(
    MovieWatchStatusFilter watchState,
  ) {
    final markingWatched = watchState == MovieWatchStatusFilter.watched;
    return _runLockedAction(
      markingWatched
          ? MovieDetailActionType.markWatched
          : MovieDetailActionType.markUnwatched,
      fallbackError: _l10n.movieWatchStateUpdateFailed,
      work: () async {
        final api = ref.read(moviesApiProvider);
        await api.setMovieWatchState(
          movieNumber: movieNumber,
          state: watchState,
        );
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        final movie = await api.getMovieDetail(movieNumber: movieNumber);
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        ref.read(movieDetailProvider(movieNumber).notifier).applyMovie(movie);
        ref.invalidate(movieSummaryProvider);
        return MovieDetailActionResult.success(
          markingWatched
              ? _l10n.movieWatchStateMarkedWatched
              : _l10n.movieWatchStateMarkedUnwatched,
        );
      },
    );
  }

  Future<MovieDetailActionResult> refreshMetadata() {
    return _runLockedAction(
      MovieDetailActionType.refreshMetadata,
      fallbackError: _l10n.movieActionRefreshMovieMetadataFailed,
      work: () async {
        final movie = await ref
            .read(moviesApiProvider)
            .refreshMovieMetadata(movieNumber: movieNumber);
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        ref
            .read(movieDetailProvider(movieNumber).notifier)
            .applyMovie(movie, resetPreview: true);
        ref.invalidate(movieSubtitlesProvider(movieNumber));
        ref.invalidate(movieSummaryProvider);
        return MovieDetailActionResult.success(
          _l10n.movieActionMovieMetadataRefreshed,
        );
      },
    );
  }

  Future<MovieDetailActionResult> translateText() {
    return _runLockedAction(
      MovieDetailActionType.translateText,
      fallbackError: _l10n.movieActionTranslateTextFailed,
      work: () async {
        final api = ref.read(moviesApiProvider);
        final result = await api.translateMovie(movieNumber: movieNumber);
        if (!ref.mounted) return const MovieDetailActionResult.ignored();

        final anyUpdated =
            result.titleTranslated ||
            result.summaryTranslated ||
            result.summaryBackfilled;
        final errorMessage = result.errorMessage;
        final hasError = errorMessage != null && errorMessage.isNotEmpty;

        if (anyUpdated || !hasError) {
          try {
            final movie = await api.getMovieDetail(movieNumber: movieNumber);
            if (!ref.mounted) return const MovieDetailActionResult.ignored();
            ref
                .read(movieDetailProvider(movieNumber).notifier)
                .applyMovie(movie);
            ref.invalidate(movieSummaryProvider);
          } catch (_) {
            // 详情重拉偶发失败时保留本次翻译状态提示，避免误报翻译本身失败。
          }
        }

        if (hasError) {
          if (anyUpdated) {
            return MovieDetailActionResult.warning(
              _l10n.movieActionTranslateTextPartialFailed(errorMessage),
            );
          }
          return MovieDetailActionResult.error(
            _l10n.movieActionTranslateTextFailedWithReason(errorMessage),
          );
        }
        if (result.titleTranslated && result.summaryTranslated) {
          return MovieDetailActionResult.success(
            _l10n.movieActionTranslateTextBothSuccess,
          );
        }
        if (result.titleTranslated) {
          return MovieDetailActionResult.success(
            _l10n.movieActionTranslateTextTitleSuccess,
          );
        }
        if (result.summaryTranslated) {
          return MovieDetailActionResult.success(
            _l10n.movieActionTranslateTextSummarySuccess,
          );
        }
        if (result.summaryBackfilled) {
          return MovieDetailActionResult.success(
            _l10n.movieActionTranslateTextSummaryBackfilled,
          );
        }
        return MovieDetailActionResult.warning(
          _l10n.movieActionTranslateTextNoChanges,
        );
      },
    );
  }

  void setPlaybackLaunching(bool value) {
    if (!ref.mounted) return;
    state = state.copyWith(isLaunchingPlayback: value);
  }

  Future<void> addMovieActor(int actorId) => ref
      .read(moviesApiProvider)
      .addMovieActor(movieNumber: movieNumber, actorId: actorId);

  Future<void> removeMovieActor(int actorId) => ref
      .read(moviesApiProvider)
      .removeMovieActor(movieNumber: movieNumber, actorId: actorId);

  Future<void> refreshActors() =>
      ref.read(movieDetailProvider(movieNumber).notifier).refresh();

  void _reportSubscriptionChange(MovieSubscriptionToggleResult result) {
    switch (result.status) {
      case MovieSubscriptionToggleStatus.subscribed:
        ref
            .read(movieSubscriptionEventsProvider.notifier)
            .reportChange(movieNumber: movieNumber, isSubscribed: true);
      case MovieSubscriptionToggleStatus.unsubscribed:
        ref
            .read(movieSubscriptionEventsProvider.notifier)
            .reportChange(movieNumber: movieNumber, isSubscribed: false);
      case MovieSubscriptionToggleStatus.blockedByMedia:
      case MovieSubscriptionToggleStatus.failed:
      case MovieSubscriptionToggleStatus.ignored:
        break;
    }
  }
}

String resolvePointImageUrl(MovieMediaPointDto point) =>
    point.image?.origin.trim() ?? '';

String buildPointFileName(String movieNumber, MovieMediaPointDto point) {
  final suffix = point.thumbnailId > 0 ? point.thumbnailId : point.pointId;
  return 'movie_point_${movieNumber}_$suffix.webp';
}

MovieMediaPointDto movieMediaPointFromMediaPoint(
  MediaPointDto point, {
  required int mediaId,
  required MovieMediaPointDto fallback,
}) {
  return MovieMediaPointDto(
    pointId: point.pointId,
    mediaId: mediaId,
    thumbnailId: point.thumbnailId,
    offsetSeconds: point.offsetSeconds > 0
        ? point.offsetSeconds
        : fallback.offsetSeconds,
    image: point.image ?? fallback.image,
  );
}

MediaPreviewItem buildMediaPointPreviewItem({
  required String movieNumber,
  required int mediaId,
  required MovieMediaPointDto point,
}) {
  return MediaPreviewItem(
    imageUrl: resolvePointImageUrl(point),
    fileName: buildPointFileName(movieNumber, point),
    mediaId: mediaId,
    // 孤儿时刻没有可查询的来源媒体，预览层靠 pointId 直接删除标记。
    pointId: point.mediaId == null ? point.pointId : null,
    movieNumber: movieNumber,
    thumbnailId: point.thumbnailId,
    offsetSeconds: point.offsetSeconds,
  );
}
