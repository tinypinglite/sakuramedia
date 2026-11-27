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
    required this.isSubscribed,
    required this.isBlacklisted,
    required this.isCollection,
    required this.isWatched,
    required this.isActionControlsLocked,
    required this.selectedMedia,
  });

  final List<MovieMediaItemDto> mediaItems;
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
    this.pointOverrides = const <int, List<MovieMediaPointDto>>{},
    this.selectedMediaId,
    this.isSubscribedOverride,
    this.isBlacklistedOverride,
    this.isCollectionOverride,
    this.isSubscriptionUpdating = false,
    this.isLaunchingPlayback = false,
    this.deletingMediaId,
    this.activeMovieAction,
  });

  final Map<int, List<MovieMediaPointDto>> pointOverrides;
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
    Map<int, List<MovieMediaPointDto>>? pointOverrides,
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
      pointOverrides: pointOverrides ?? this.pointOverrides,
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

  List<MovieMediaItemDto> resolveMediaItems(MovieDetailDto movie) {
    if (pointOverrides.isEmpty) return movie.mediaItems;
    return [
      for (final item in movie.mediaItems)
        if (pointOverrides[item.mediaId] case final points?)
          item.copyWith(points: points)
        else
          item,
    ];
  }

  MovieDetailDerived derive(MovieDetailDto movie) {
    final mediaItems = resolveMediaItems(movie);
    final selectedMedia =
        mediaItems
            .where((item) => item.mediaId == selectedMediaId)
            .firstOrNull ??
        mediaItems.firstOrNull;
    return MovieDetailDerived(
      mediaItems: mediaItems,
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
      pointOverrides: const <int, List<MovieMediaPointDto>>{},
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
    MovieMediaItemDto mediaItem,
    MovieMediaPointDto point,
    MovieMediaPointDto? existingPoint,
  ) async {
    try {
      if (existingPoint == null) {
        final createdPoint = await ref
            .read(mediaApiProvider)
            .createMediaPoint(
              mediaId: mediaItem.mediaId,
              thumbnailId: point.thumbnailId,
            );
        if (!ref.mounted) return const MovieDetailActionResult.ignored();
        applyPointListOverride(mediaItem.mediaId, <MovieMediaPointDto>[
          ...mediaItem.points,
          movieMediaPointFromMediaPoint(createdPoint, fallback: point),
        ]);
        return MovieDetailActionResult.success(_l10n.moviePageMarkAdded);
      }

      await ref
          .read(mediaApiProvider)
          .deleteMediaPoint(pointId: existingPoint.pointId);
      if (!ref.mounted) return const MovieDetailActionResult.ignored();
      applyPointListOverride(
        mediaItem.mediaId,
        mediaItem.points
            .where((candidate) => candidate.pointId != existingPoint.pointId)
            .toList(),
      );
      return MovieDetailActionResult.success(_l10n.moviePageMarkRemoved);
    } catch (error) {
      return MovieDetailActionResult.error(
        ref.apiErrorMessage(error, fallback: _l10n.moviePageMarkUpdateFailed),
      );
    }
  }

  MovieMediaPointDto? findCurrentPoint(int mediaId, int pointId) {
    final movie = ref.read(movieDetailProvider(movieNumber)).movie;
    if (movie == null) return null;
    final mediaItem = state
        .resolveMediaItems(movie)
        .where((item) => item.mediaId == mediaId)
        .firstOrNull;
    if (mediaItem == null) return null;
    return mediaItem.points
        .where((point) => point.pointId == pointId)
        .firstOrNull;
  }

  void applyPointListOverride(int mediaId, List<MovieMediaPointDto> points) {
    if (!ref.mounted) return;
    state = state.copyWith(
      pointOverrides: <int, List<MovieMediaPointDto>>{
        ...state.pointOverrides,
        mediaId: points,
      },
    );
  }

  Future<MovieSubscriptionToggleResult> toggleSubscription({
    required bool isSubscribed,
  }) async {
    if (state.isSubscriptionUpdating) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    state = state.copyWith(isSubscriptionUpdating: true);
    MovieSubscriptionToggleResult result;
    try {
      final api = ref.read(moviesApiProvider);
      if (isSubscribed) {
        await api.unsubscribeMovie(
          movieNumber: movieNumber,
          deleteMedia: false,
        );
        result = const MovieSubscriptionToggleResult.unsubscribed();
      } else {
        await api.subscribeMovie(movieNumber: movieNumber);
        result = const MovieSubscriptionToggleResult.subscribed();
      }
      if (ref.mounted) {
        final nextSubscribed = !isSubscribed;
        state = state.copyWith(
          isSubscribedOverride: nextSubscribed,
          isBlacklistedOverride: nextSubscribed
              ? false
              : state.isBlacklistedOverride,
        );
      }
    } catch (error) {
      result = isMovieSubscriptionBlockedByMedia(error)
          ? const MovieSubscriptionToggleResult.blockedByMedia()
          : MovieSubscriptionToggleResult.failed(
              message: ref.apiErrorMessage(
                error,
                fallback: isSubscribed
                    ? _l10n.moviePageUnsubscribeFailed
                    : _l10n.moviePageSubscribeFailed,
              ),
            );
    }
    _reportSubscriptionChange(result);
    if (ref.mounted) {
      state = state.copyWith(isSubscriptionUpdating: false);
    }
    return result;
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
        ref.invalidate(movieSummaryProvider);
        return MovieDetailActionResult.success(
          _l10n.movieActionMovieMetadataRefreshed,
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
  required MovieMediaPointDto fallback,
}) {
  return MovieMediaPointDto(
    pointId: point.pointId,
    thumbnailId: point.thumbnailId,
    offsetSeconds: point.offsetSeconds > 0
        ? point.offsetSeconds
        : fallback.offsetSeconds,
    image: point.image ?? fallback.image,
  );
}

MediaPreviewItem buildMediaPointPreviewItem({
  required String movieNumber,
  required MovieMediaItemDto mediaItem,
  required MovieMediaPointDto point,
}) {
  return MediaPreviewItem(
    imageUrl: resolvePointImageUrl(point),
    fileName: buildPointFileName(movieNumber, point),
    mediaId: mediaItem.mediaId,
    movieNumber: movieNumber,
    thumbnailId: point.thumbnailId,
    offsetSeconds: point.offsetSeconds,
  );
}
