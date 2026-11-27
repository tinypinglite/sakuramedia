import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/player/data/cast_director.dart';
import 'package:sakuramedia/features/player/data/external_player_channel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/cast_providers.dart';
import 'package:sakuramedia/features/player/widgets/cast_movie_playback.dart';
import 'package:sakuramedia/features/player/widgets/external_player_picker.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/widgets/movie_playlist_pickers.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

enum MovieDetailActionType {
  castToDevice,
  openExternalPlayer,
  mergePlayback,
  toggleSubscription,
  toggleFavorite,
  openMagnetSearch,
  toggleCollectionType,
  markWatched,
  markUnwatched,
  toggleBlacklist,
  refreshMetadata,
}

class MovieDetailActionDescriptor {
  const MovieDetailActionDescriptor({
    required this.type,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.tone = AppTextTone.primary,
  });

  final MovieDetailActionType type;
  final String label;
  final IconData icon;
  final bool enabled;
  final AppTextTone tone;
}

List<MovieDetailActionDescriptor> buildMovieDetailActionDescriptors({
  required AppLocalizations l10n,
  required bool isSubscribed,
  required bool isCollection,
  required bool isBlacklisted,
  bool isWatched = false,
  bool canCast = false,
  bool canUseExternalPlayer = false,
  bool canMergePlayback = false,
  String? castSessionLabel,
}) {
  return <MovieDetailActionDescriptor>[
    if (canCast || castSessionLabel != null)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.castToDevice,
        label: castSessionLabel ?? l10n.castPickerTitle,
        icon: Icons.cast_rounded,
      ),
    if (canUseExternalPlayer)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.openExternalPlayer,
        label: l10n.movieActionPlayExternal,
        icon: Icons.open_in_new_rounded,
      ),
    if (canMergePlayback)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.mergePlayback,
        label: l10n.moviePageMergedPlayback,
        icon: Icons.merge_rounded,
      ),
    if (!isBlacklisted)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.toggleSubscription,
        label: isSubscribed
            ? l10n.movieActionUnsubscribeMovie
            : l10n.movieActionSubscribeMovie,
        icon: isSubscribed
            ? Icons.favorite_border_rounded
            : Icons.favorite_rounded,
        tone: isSubscribed ? AppTextTone.error : AppTextTone.primary,
      ),
    MovieDetailActionDescriptor(
      type: MovieDetailActionType.openMagnetSearch,
      label: l10n.widgetMovieMagnetSearchResources,
      icon: Icons.search_rounded,
    ),
    MovieDetailActionDescriptor(
      type: MovieDetailActionType.toggleCollectionType,
      label: isCollection
          ? l10n.movieActionMarkAsSingle
          : l10n.movieActionMarkAsCollection,
      icon: isCollection
          ? Icons.video_library_outlined
          : Icons.collections_bookmark_outlined,
    ),
    MovieDetailActionDescriptor(
      type: isWatched
          ? MovieDetailActionType.markUnwatched
          : MovieDetailActionType.markWatched,
      label: isWatched
          ? l10n.movieActionMarkUnwatched
          : l10n.movieActionMarkWatched,
      icon: isWatched ? Icons.remove_done_rounded : Icons.done_all_rounded,
    ),
    if (isBlacklisted || !isSubscribed)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.toggleBlacklist,
        label: isBlacklisted
            ? l10n.moviePageUnblacklistAction
            : l10n.movieActionBlacklistMovie,
        icon: isBlacklisted ? Icons.undo_rounded : Icons.block_rounded,
        tone: isBlacklisted ? AppTextTone.primary : AppTextTone.error,
      ),
    MovieDetailActionDescriptor(
      type: MovieDetailActionType.refreshMetadata,
      label: l10n.movieActionRefreshMetadata,
      icon: Icons.sync_rounded,
    ),
  ];
}

List<AppMenuItem<MovieDetailActionType>> buildMovieDetailActionMenuItems(
  List<MovieDetailActionDescriptor> actions,
) {
  final maintenanceGroupStart =
      actions.any(
        (action) => action.type == MovieDetailActionType.toggleBlacklist,
      )
      ? MovieDetailActionType.toggleBlacklist
      : MovieDetailActionType.refreshMetadata;
  return <AppMenuItem<MovieDetailActionType>>[
    for (final action in actions)
      AppMenuItem(
        key: Key('movie-detail-hero-action-${action.type.name}'),
        value: action.type,
        label: action.label,
        icon: action.icon,
        tone: action.tone,
        enabled: action.enabled,
        showDividerBefore:
            action.type == MovieDetailActionType.toggleSubscription ||
            action.type == maintenanceGroupStart,
      ),
  ];
}

Future<MovieDetailActionType?> showMovieDetailActionMenu({
  required BuildContext context,
  required bool mobile,
  required Offset globalPosition,
  required bool isSubscribed,
  required bool isCollection,
  required bool isBlacklisted,
  bool isWatched = false,
  bool canUseExternalPlayer = false,
  bool canMergePlayback = false,
  bool canCast = false,
  String? castSessionLabel,
}) {
  final l10n = AppLocalizations.of(context);
  final items = buildMovieDetailActionMenuItems(
    buildMovieDetailActionDescriptors(
      l10n: l10n,
      isSubscribed: isSubscribed,
      isCollection: isCollection,
      isBlacklisted: isBlacklisted,
      isWatched: isWatched,
      canCast: canCast,
      canUseExternalPlayer: canUseExternalPlayer,
      canMergePlayback: canMergePlayback,
      castSessionLabel: castSessionLabel,
    ),
  );
  return showAppActionMenu<MovieDetailActionType>(
    context: context,
    globalPosition: mobile ? null : globalPosition,
    presentation: mobile
        ? AppMenuPresentation.bottomDrawer
        : AppMenuPresentation.popup,
    title: mobile ? l10n.movieActionDetailMenuTitle : null,
    items: items,
  );
}

void launchMovieDetailPlayback(
  BuildContext context,
  WidgetRef ref, {
  required String movieNumber,
  required bool mobile,
  MovieDetailDto? movie,
  int? mediaId,
  int? positionSeconds,
  MoviePlaybackTarget target = MoviePlaybackTarget.auto,
  ExternalPlayerApp? externalPlayer,
}) {
  final provider = movieDetailInteractionProvider(movieNumber);
  if (ref.read(provider).isLaunchingPlayback) return;
  final notifier = ref.read(provider.notifier);
  notifier.setPlaybackLaunching(true);
  unawaited(
    launchMoviePlayback(
      context,
      movieNumber: movieNumber,
      mediaId: mediaId,
      positionSeconds: positionSeconds,
      movie: mobile ? null : movie,
      target: target,
      externalPlayer: externalPlayer,
    ).whenComplete(() => notifier.setPlaybackLaunching(false)),
  );
}

Future<void> toggleMovieDetailSubscription(
  BuildContext context,
  WidgetRef ref, {
  required String movieNumber,
  required bool isSubscribed,
}) async {
  final result = await ref
      .read(movieDetailInteractionProvider(movieNumber).notifier)
      .toggleSubscription(isSubscribed: isSubscribed);
  if (!context.mounted) return;
  showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
}

Future<void> toggleMovieDetailFavorite(
  BuildContext context,
  WidgetRef ref, {
  required MovieDetailDto movie,
  required bool isFavorite,
}) async {
  final result = await ref
      .read(movieDetailInteractionProvider(movie.movieNumber).notifier)
      .toggleFavorite(movie: movie, isFavorite: isFavorite);
  if (context.mounted) showMovieDetailActionFeedback(context, result);
}

Future<void> openMovieDetailPlaylistPicker(
  BuildContext context,
  WidgetRef ref, {
  required MovieDetailDto movie,
  required bool mobile,
}) async {
  await showMoviePlaylistPickerDialog(
    context,
    movieNumber: movie.movieNumber,
    initialPlaylists: movie.playlists,
    presentation: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
  if (!context.mounted) return;
  final result = await ref
      .read(movieDetailInteractionProvider(movie.movieNumber).notifier)
      .reloadPlaylistMembership();
  if (context.mounted) showMovieDetailActionFeedback(context, result);
}

Future<void> openMovieDetailInspector(
  BuildContext context,
  WidgetRef ref, {
  required MovieDetailDto movie,
  required MovieMediaItemDto? selectedMedia,
  required MovieDetailInspectorPane pane,
  required bool mobile,
}) async {
  if (pane == MovieDetailInspectorPane.review &&
      !ref.read(reviewFeaturesEnabledProvider)) {
    return;
  }
  await showMovieDetailInspector(
    context: context,
    movieNumber: movie.movieNumber,
    movieTitle: movie.title,
    movieCoverUrl: movie.preferredCoverUrl,
    selectedMedia: selectedMedia,
    pane: pane,
    mobile: mobile,
    onPlay: (thumbnail) => launchMovieDetailPlayback(
      context,
      ref,
      movieNumber: movie.movieNumber,
      mobile: mobile,
      movie: movie,
      mediaId: thumbnail.mediaId > 0
          ? thumbnail.mediaId
          : (mobile ? selectedMedia?.mediaId : null),
      positionSeconds: thumbnail.offsetSeconds,
    ),
  );
}

Future<void> showAndExecuteMovieDetailActionMenu(
  BuildContext context,
  WidgetRef ref, {
  required Offset globalPosition,
  required MovieDetailDto movie,
  required MovieDetailDerived derived,
  required bool mobile,
  required bool canMergePlayback,
  required Future<void> Function() onMergePlayback,
}) async {
  final selectedMedia = derived.selectedMedia;
  final hasPlayable = selectedMedia != null && selectedMedia.hasPlayableUrl;
  final castSession = ref.read(castSessionControllerProvider);
  final hasActiveCastSession =
      castSession != null && castSession.movieNumber == movie.movieNumber;
  final action = await showMovieDetailActionMenu(
    context: context,
    mobile: mobile,
    globalPosition: globalPosition,
    isSubscribed: derived.isSubscribed,
    isCollection: derived.isCollection,
    isBlacklisted: derived.isBlacklisted,
    isWatched: derived.isWatched,
    canUseExternalPlayer:
        const ExternalPlayerChannel().isSupported && hasPlayable,
    canMergePlayback: canMergePlayback,
    canCast: isCastPlatformSupported && hasPlayable,
    castSessionLabel: hasActiveCastSession
        ? AppLocalizations.of(
            context,
          ).moviePageCastSessionLabel(castSession.device.name)
        : null,
  );
  if (!context.mounted || action == null) return;

  final notifier = ref.read(
    movieDetailInteractionProvider(movie.movieNumber).notifier,
  );
  switch (action) {
    case MovieDetailActionType.openExternalPlayer:
      final player = await showExternalPlayerPicker(context);
      if (!context.mounted || player == null) return;
      launchMovieDetailPlayback(
        context,
        ref,
        movieNumber: movie.movieNumber,
        mobile: mobile,
        movie: movie,
        mediaId: selectedMedia?.mediaId,
        target: MoviePlaybackTarget.external,
        externalPlayer: player,
      );
    case MovieDetailActionType.mergePlayback:
      await onMergePlayback();
    case MovieDetailActionType.castToDevice:
      final currentCast = ref.read(castSessionControllerProvider);
      if (currentCast != null && currentCast.movieNumber == movie.movieNumber) {
        openCastRemotePage(context);
      } else {
        await launchMovieCast(
          context,
          movie: movie,
          selectedMedia: selectedMedia,
        );
      }
    case MovieDetailActionType.openMagnetSearch:
      await openMovieDetailInspector(
        context,
        ref,
        movie: movie,
        selectedMedia: selectedMedia,
        pane: MovieDetailInspectorPane.magnetSearch,
        mobile: mobile,
      );
    case MovieDetailActionType.toggleSubscription:
      await toggleMovieDetailSubscription(
        context,
        ref,
        movieNumber: movie.movieNumber,
        isSubscribed: derived.isSubscribed,
      );
    case MovieDetailActionType.toggleFavorite:
      await toggleMovieDetailFavorite(
        context,
        ref,
        movie: movie,
        isFavorite: movie.playlists.any(
          (playlist) => playlist.kind == PlaylistKind.favorites,
        ),
      );
    case MovieDetailActionType.toggleBlacklist:
      final blacklist = !derived.isBlacklisted;
      if (blacklist &&
          (!await confirmMovieBlacklist(context, mobile: mobile) ||
              !context.mounted)) {
        return;
      }
      final result = await notifier.setBlacklisted(isBlacklisted: blacklist);
      if (context.mounted) showMovieDetailActionFeedback(context, result);
    case MovieDetailActionType.refreshMetadata:
      final confirmed = await confirmMovieRefreshMetadata(
        context,
        mobile: mobile,
        isActorsManuallyManaged: movie.isActorsManuallyManaged,
      );
      if (!context.mounted || !confirmed) return;
      final result = await notifier.refreshMetadata();
      if (context.mounted) showMovieDetailActionFeedback(context, result);
    case MovieDetailActionType.toggleCollectionType:
      final result = await notifier.toggleCollection(
        isCollection: derived.isCollection,
      );
      if (context.mounted) showMovieDetailActionFeedback(context, result);
    case MovieDetailActionType.markWatched:
      final result = await notifier.setWatchState(
        MovieWatchStatusFilter.watched,
      );
      if (context.mounted) showMovieDetailActionFeedback(context, result);
    case MovieDetailActionType.markUnwatched:
      final result = await notifier.setWatchState(
        MovieWatchStatusFilter.unwatched,
      );
      if (context.mounted) showMovieDetailActionFeedback(context, result);
  }
}

Future<bool> confirmMovieBlacklist(
  BuildContext context, {
  required bool mobile,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppConfirmDialog(
    context,
    title: l10n.moviePageBlacklistTitle,
    message: l10n.moviePageBlacklistWarning,
    confirmLabel: l10n.moviePageBlacklistConfirm,
    danger: true,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
}

Future<bool> confirmMovieRefreshMetadata(
  BuildContext context, {
  required bool mobile,
  required bool isActorsManuallyManaged,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppConfirmDialog(
    context,
    title: l10n.movieActionRefreshMetadata,
    message: isActorsManuallyManaged
        ? l10n.movieActionRefreshMetadataDescriptionManualActors
        : l10n.movieActionRefreshMetadataDescription,
    confirmLabel: l10n.movieActionRefreshMetadataConfirm,
    cancelLabel: l10n.commonCancel,
    dialogKey: const Key('movie-detail-refresh-metadata-dialog'),
    confirmKey: const Key('movie-detail-refresh-metadata-confirm'),
    cancelKey: const Key('movie-detail-refresh-metadata-cancel'),
    extraContent: Text(
      l10n.movieActionRefreshMetadataHint,
      style: context.appText.captionMuted,
    ),
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
}

Future<bool> confirmDeleteMovieMedia(
  BuildContext context, {
  required MovieMediaItemDto mediaItem,
  required bool mobile,
}) {
  final l10n = AppLocalizations.of(context);
  final fileName = mediaItem.fileName.trim();
  final sourceLabel = fileName.isNotEmpty
      ? fileName
      : l10n.moviePageMediaSourceLabel(mediaItem.mediaId);
  final pathLabel = fileName.isNotEmpty
      ? fileName
      : l10n.moviePageMediaLabel(mediaItem.mediaId);
  return showAppConfirmDialog(
    context,
    title: l10n.moviePageMediaDeleteTitle,
    message:
        '${l10n.moviePageMediaDeleteConfirm(sourceLabel)} '
        '${l10n.moviePageMediaDeleteWarning}',
    confirmLabel: l10n.commonDelete,
    danger: true,
    dialogKey: mobile
        ? const Key('movie-media-delete-confirm-drawer')
        : const Key('movie-media-delete-confirm-dialog'),
    confirmKey: const Key('movie-media-delete-confirm'),
    cancelKey: const Key('movie-media-delete-cancel'),
    extraContent: Text(
      pathLabel,
      key: const Key('movie-media-delete-path'),
      style: context.appText.captionMuted,
    ),
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
}

void showMovieDetailActionFeedback(
  BuildContext context,
  MovieDetailActionResult result,
) {
  if (!context.mounted ||
      result.status == MovieDetailActionResultStatus.ignored) {
    return;
  }
  final message = result.message;
  if (message == null || message.isEmpty) return;
  showToast(
    message,
    tone: switch (result.status) {
      MovieDetailActionResultStatus.success => AppToastTone.success,
      MovieDetailActionResultStatus.warning => AppToastTone.warning,
      MovieDetailActionResultStatus.error => AppToastTone.error,
      MovieDetailActionResultStatus.ignored => AppToastTone.info,
    },
  );
}
