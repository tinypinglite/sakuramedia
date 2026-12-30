import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/movies/widgets/movie_manual_scrape_sheet.dart';
import 'package:sakuramedia/features/player/data/cast_director.dart';
import 'package:sakuramedia/features/player/data/external_player_channel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/cast_providers.dart';
import 'package:sakuramedia/features/player/widgets/cast_movie_playback.dart';
import 'package:sakuramedia/features/player/widgets/external_player_picker.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/playlists/widgets/movie_playlist_pickers.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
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
  addCollectionPrefix,
  markWatched,
  markUnwatched,
  toggleBlacklist,
  refreshMetadata,
  manualScrape,
  translateText,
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
  String? collectionPrefix,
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
    if (collectionPrefix != null)
      MovieDetailActionDescriptor(
        type: MovieDetailActionType.addCollectionPrefix,
        label: l10n.movieActionAddCollectionPrefix(collectionPrefix),
        icon: Icons.library_add_outlined,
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
    MovieDetailActionDescriptor(
      type: MovieDetailActionType.manualScrape,
      label: l10n.movieActionManualScrape,
      icon: Icons.manage_search_rounded,
    ),
    MovieDetailActionDescriptor(
      type: MovieDetailActionType.translateText,
      label: l10n.movieActionTranslateText,
      icon: Icons.translate_rounded,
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
  String? collectionPrefix,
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
      collectionPrefix: collectionPrefix,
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
  launchMoviePlayback(
    context,
    movieNumber: movieNumber,
    mediaId: mediaId,
    positionSeconds: positionSeconds,
    movie: mobile ? null : movie,
    target: target,
    externalPlayer: externalPlayer,
  ).whenComplete(() => notifier.setPlaybackLaunching(false));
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

Future<void> unblacklistMovieFromDetail(
  BuildContext context,
  WidgetRef ref, {
  required String movieNumber,
}) async {
  final result = await ref
      .read(movieDetailInteractionProvider(movieNumber).notifier)
      .setBlacklisted(isBlacklisted: false);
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
  final collectionPrefix = extractMovieCollectionPrefix(movie.movieNumber);
  final action = await showMovieDetailActionMenu(
    context: context,
    mobile: mobile,
    globalPosition: globalPosition,
    isSubscribed: derived.isSubscribed,
    isCollection: derived.isCollection,
    isBlacklisted: derived.isBlacklisted,
    collectionPrefix: collectionPrefix,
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

  Future<void> runWithFeedback(
    Future<MovieDetailActionResult> Function() action,
  ) async {
    final result = await action();
    if (context.mounted) showMovieDetailActionFeedback(context, result);
  }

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
      break;
    case MovieDetailActionType.toggleBlacklist:
      final blacklist = !derived.isBlacklisted;
      if (blacklist &&
          (!await confirmMovieBlacklist(context, mobile: mobile) ||
              !context.mounted)) {
        return;
      }
      await runWithFeedback(
        () => notifier.setBlacklisted(isBlacklisted: blacklist),
      );
    case MovieDetailActionType.refreshMetadata:
      final confirmed = await confirmMovieRefreshMetadata(
        context,
        mobile: mobile,
        isActorsManuallyManaged: movie.isActorsManuallyManaged,
        hasExternalScanMedia: movie.mediaItems.any(
          (item) => item.valid && item.isExternalScan,
        ),
      );
      if (!context.mounted || !confirmed) return;
      await runWithFeedback(notifier.refreshMetadata);
    case MovieDetailActionType.manualScrape:
      await showMovieManualScrapeModal(
        context: context,
        movie: movie,
        mobile: mobile,
      );
    case MovieDetailActionType.translateText:
      await runWithFeedback(notifier.translateText);
    case MovieDetailActionType.toggleCollectionType:
      await runWithFeedback(
        () => notifier.toggleCollection(isCollection: derived.isCollection),
      );
    case MovieDetailActionType.addCollectionPrefix:
      if (collectionPrefix == null) return;
      await confirmAndAddMovieCollectionPrefix(
        context: context,
        prefix: collectionPrefix,
        mobile: mobile,
      );
    case MovieDetailActionType.markWatched:
      await runWithFeedback(
        () => notifier.setWatchState(MovieWatchStatusFilter.watched),
      );
    case MovieDetailActionType.markUnwatched:
      await runWithFeedback(
        () => notifier.setWatchState(MovieWatchStatusFilter.unwatched),
      );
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
  bool hasExternalScanMedia = false,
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
    extraContent: Text(
      hasExternalScanMedia
          ? l10n.movieActionRefreshMetadataExternalScanHint
          : l10n.movieActionRefreshMetadataHint,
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
    message: mediaItem.isExternalScan
        ? l10n.moviePageMediaDeleteExternalConfirm(sourceLabel)
        : '${l10n.moviePageMediaDeleteConfirm(sourceLabel)} '
              '${l10n.moviePageMediaDeleteWarning}',
    confirmLabel: l10n.commonDelete,
    danger: true,
    dialogKey: mobile ? null : const Key('movie-media-delete-confirm-dialog'),
    extraContent: Text(pathLabel, style: context.appText.captionMuted),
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
