import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/media/image_save_service.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_tag_assignment_editor.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_plot_image_actions.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_pill_wrap.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_media_point_gallery.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/domain/media/preview/media_preview_dialog.dart';

/// 影片详情页「媒体源」区块：直连详情交互 Provider，切换版本、编标签、删媒体、
/// 预览与右键操作标记点均自包含完成，不再层层回传回调。
class MovieMediaItemList extends ConsumerWidget {
  const MovieMediaItemList({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.movie,
  });

  final String movieNumber;
  final bool mobile;
  final MovieDetailDto movie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final interaction = ref.watch(movieDetailInteractionProvider(movieNumber));
    final notifier = ref.read(
      movieDetailInteractionProvider(movieNumber).notifier,
    );
    final derived = interaction.derive(movie);
    final mediaItems = derived.mediaItems;
    final selectedItem = derived.selectedMedia;
    final selectedMediaId = selectedItem?.mediaId;
    final isDeletingSelectedMedia =
        selectedItem != null &&
        interaction.deletingMediaId == selectedItem.mediaId;

    final contentGap = context.appComponentTokens.movieDetailSectionTitleGap;
    final technicalSummary = selectedItem == null
        ? null
        : _buildTechnicalSummary(selectedItem);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.normal;
    final l10n = AppLocalizations.of(context);

    final detailContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selectedItem != null) ...[
          SizedBox(height: contentGap),
          Row(
            key: const Key('movie-media-summary-row'),
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: context.appMotion.standard,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: technicalSummary == null
                      ? const SizedBox(
                          key: Key('movie-media-tech-summary-placeholder'),
                        )
                      : KeyedSubtree(
                          key: ValueKey<String>(
                            'movie-media-tech-summary-${selectedItem.mediaId}',
                          ),
                          child: Text(
                            technicalSummary,
                            key: const Key('movie-media-tech-summary'),
                            style: context.appText.captionMuted,
                          ),
                        ),
                ),
              ),
              SizedBox(width: context.appSpacing.sm),
              AppIconButton(
                key: const Key('movie-media-tags-edit-button'),
                icon: const Icon(Icons.sell_outlined),
                tooltip: l10n.movieMediaTagsEdit,
                semanticLabel: l10n.movieMediaTagsEdit,
                size: AppIconButtonSize.mini,
                onPressed: () =>
                    unawaited(_editMediaTags(context, notifier, selectedItem)),
              ),
              SizedBox(width: context.appSpacing.md),
              AppIconButton(
                key: const Key('movie-media-delete-button'),
                icon: isDeletingSelectedMedia
                    ? AppInlineSpinner(color: context.appTextPalette.error)
                    : const Icon(Icons.delete_outline_rounded),
                tooltip: l10n.movieWidgetDeleteMedia,
                semanticLabel: l10n.movieWidgetDeleteMedia,
                size: AppIconButtonSize.mini,
                iconColor: context.appTextPalette.error,
                onPressed: isDeletingSelectedMedia
                    ? null
                    : () => unawaited(
                        _deleteMedia(context, notifier, selectedItem),
                      ),
              ),
            ],
          ),
        ],
        if (selectedItem != null &&
            (selectedItem.tags.isNotEmpty ||
                selectedItem.isMediaTagsManuallyManaged)) ...[
          SizedBox(height: contentGap),
          Wrap(
            key: const Key('movie-media-tags'),
            spacing: context.appSpacing.sm,
            runSpacing: context.appSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (selectedItem.isMediaTagsManuallyManaged)
                AppBadge(
                  key: const Key('movie-media-tags-manual-badge'),
                  label: l10n.mediaTagsAssignmentManualBadge,
                  tone: AppBadgeTone.primary,
                  size: AppBadgeSize.compact,
                ),
              for (final tag in selectedItem.tags)
                AppBadge(
                  key: Key('movie-media-tag-${selectedItem.mediaId}-${tag.id}'),
                  label: tag.name,
                  tone: AppBadgeTone.neutral,
                  size: AppBadgeSize.compact,
                ),
            ],
          ),
        ],
        if (selectedItem != null && selectedItem.points.isNotEmpty) ...[
          SizedBox(height: contentGap),
          Text(
            l10n.movieWidgetMomentsTitle,
            key: const Key('movie-media-points-title'),
            style: context.appText.bodySoft,
          ),
          SizedBox(height: contentGap),
          MovieMediaPointGallery(
            points: selectedItem.points,
            onOpenPreview: (point) => unawaited(
              _openMediaPointPreview(context, ref, selectedItem, point),
            ),
            onRequestPointMenu: (menuContext, point, globalPosition) =>
                _showMediaPointActions(
                  menuContext,
                  context,
                  ref,
                  selectedItem,
                  point,
                  globalPosition,
                ),
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MovieDetailPillWrap(
          emptyMessage: l10n.movieWidgetNoMediaSources,
          items: mediaItems
              .map(
                (item) => MovieDetailPillItem(
                  label: formatFileSize(item.fileSizeBytes),
                  isSelected: item.mediaId == selectedMediaId,
                  onTap: () => notifier.selectMedia(item),
                ),
              )
              .toList(growable: false),
        ),
        AnimatedSize(
          duration: duration,
          curve: context.appMotion.standard,
          alignment: Alignment.topCenter,
          child: detailContent,
        ),
      ],
    );
  }

  Future<void> _deleteMedia(
    BuildContext context,
    MovieDetailInteraction notifier,
    MovieMediaItemDto media,
  ) async {
    final confirmed = await confirmDeleteMovieMedia(
      context,
      mediaItem: media,
      mobile: mobile,
    );
    if (!confirmed || !context.mounted) return;
    final result = await notifier.deleteMedia(media.mediaId);
    if (context.mounted) showMovieDetailActionFeedback(context, result);
  }

  Future<void> _editMediaTags(
    BuildContext context,
    MovieDetailInteraction notifier,
    MovieMediaItemDto media,
  ) async {
    final assignment = await showMediaTagAssignmentEditor(
      context,
      mediaId: media.mediaId,
      mobile: mobile,
    );
    if (assignment == null || !context.mounted) return;
    final result = await notifier.refreshAfterTagAssignment();
    if (context.mounted) showMovieDetailActionFeedback(context, result);
  }

  Future<void> _openMediaPointPreview(
    BuildContext context,
    WidgetRef ref,
    MovieMediaItemDto media,
    MovieMediaPointDto point,
  ) async {
    final notifier = ref.read(
      movieDetailInteractionProvider(movieNumber).notifier,
    );
    final action = await showMediaPreviewOverlay(
      context: context,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      drawerKey: mobile
          ? const Key('movie-media-point-preview-bottom-sheet')
          : null,
      builder: (_) => MediaPreviewDialog(
        item: buildMediaPointPreviewItem(
          movieNumber: movieNumber,
          mediaItem: media,
          point: point,
        ),
        availableActions: <MediaPreviewAction>{
          if (resolvePointImageUrl(point).isNotEmpty)
            MediaPreviewAction.searchSimilar,
          if (media.hasPlayableUrl) MediaPreviewAction.play,
        },
        onPointRemoved: () => notifier.applyPointListOverride(
          media.mediaId,
          media.points
              .where((candidate) => candidate.pointId != point.pointId)
              .toList(growable: false),
        ),
        closeOnPointRemoved: true,
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case MediaPreviewAction.searchSimilar:
        await launchMovieImageSearch(
          context,
          movieNumber: movieNumber,
          imageUrl: resolvePointImageUrl(point),
          fileName: buildPointFileName(movieNumber, point),
          mobile: mobile,
        );
      case MediaPreviewAction.play:
        _playFromPoint(context, ref, media.mediaId, point.offsetSeconds);
      case MediaPreviewAction.addToCollection:
      case MediaPreviewAction.openMovieDetail:
        return;
    }
  }

  Future<void> _showMediaPointActions(
    BuildContext menuContext,
    BuildContext hostContext,
    WidgetRef ref,
    MovieMediaItemDto media,
    MovieMediaPointDto point,
    Offset globalPosition,
  ) async {
    final notifier = ref.read(
      movieDetailInteractionProvider(movieNumber).notifier,
    );
    final currentPoint = notifier.findCurrentPoint(
      media.mediaId,
      point.pointId,
    );
    final hasImage = resolvePointImageUrl(point).isNotEmpty;
    final l10n = AppLocalizations.of(hostContext);
    final action = await showAppActionMenu<AppImageActionType>(
      context: menuContext,
      globalPosition: globalPosition,
      items: buildImageActionMenuItems(<AppImageActionDescriptor>[
        if (ref.read(imageSearchEnabledProvider))
          AppImageActionDescriptor(
            type: AppImageActionType.searchSimilar,
            label: l10n.moviePageActionSimilarImage,
            icon: Icons.image_search_outlined,
            enabled: hasImage,
          ),
        AppImageActionDescriptor(
          type: AppImageActionType.saveToLocal,
          label: l10n.moviePageSaveToLocal,
          icon: Icons.download_outlined,
          enabled: hasImage,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.toggleMark,
          label: currentPoint == null
              ? l10n.moviePageActionAddMark
              : l10n.moviePageActionRemoveMark,
          icon: currentPoint == null
              ? Icons.bookmark_add_outlined
              : Icons.bookmark_remove_outlined,
          enabled:
              media.mediaId > 0 &&
              (currentPoint != null || point.thumbnailId > 0),
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.play,
          label: l10n.moviePageActionPlay,
          icon: Icons.play_circle_outline_rounded,
          enabled: media.mediaId > 0 && media.hasPlayableUrl,
        ),
      ]),
    );
    if (!hostContext.mounted || action == null) return;
    switch (action) {
      case AppImageActionType.searchSimilar:
        await launchMovieImageSearch(
          hostContext,
          movieNumber: movieNumber,
          imageUrl: resolvePointImageUrl(point),
          fileName: buildPointFileName(movieNumber, point),
          mobile: mobile,
        );
      case AppImageActionType.saveToLocal:
        final saveResult = await notifier.savePointImage(point);
        if (!hostContext.mounted) return;
        if (saveResult.status == ImageSaveStatus.success) {
          showToast(
            saveResult.message ??
                AppLocalizations.of(hostContext).moviePageImageSaved,
            tone: AppToastTone.success,
          );
        } else if (saveResult.status == ImageSaveStatus.failed) {
          showToast(
            saveResult.message ??
                AppLocalizations.of(hostContext).moviePageImageSaveFailed,
            tone: AppToastTone.error,
          );
        }
      case AppImageActionType.toggleMark:
        final result = await notifier.toggleMediaPoint(
          media,
          point,
          currentPoint,
        );
        if (hostContext.mounted) {
          showMovieDetailActionFeedback(hostContext, result);
        }
      case AppImageActionType.play:
        _playFromPoint(hostContext, ref, media.mediaId, point.offsetSeconds);
      case AppImageActionType.addToCollection:
      case AppImageActionType.setCover:
      case AppImageActionType.movieDetail:
        return;
    }
  }

  void _playFromPoint(
    BuildContext context,
    WidgetRef ref,
    int mediaId,
    int positionSeconds,
  ) {
    final interaction = ref.read(movieDetailInteractionProvider(movieNumber));
    if (interaction.isLaunchingPlayback) return;
    final notifier = ref.read(
      movieDetailInteractionProvider(movieNumber).notifier,
    );
    notifier.setPlaybackLaunching(true);
    unawaited(
      launchMoviePlayback(
        context,
        movieNumber: movieNumber,
        mediaId: mediaId,
        positionSeconds: positionSeconds,
        movie: mobile ? null : movie,
      ).whenComplete(() => notifier.setPlaybackLaunching(false)),
    );
  }

  String? _buildTechnicalSummary(MovieMediaItemDto item) {
    final videoInfo = item.videoInfo;
    final parts = <String>[
      if (item.providerKey?.trim().isNotEmpty == true) item.providerKey!.trim(),
      if (item.fileName.trim().isNotEmpty) item.fileName.trim(),
      if (item.resolution?.trim().isNotEmpty == true) item.resolution!.trim(),
      if (item.durationSeconds > 0) formatMediaTimecode(item.durationSeconds),
      ?formatVideoCodecName(videoInfo?.video?.codecName),
      ?formatVideoBitRate(
        videoInfo?.video?.bitRate,
        videoInfo?.container?.bitRate,
      ),
      ?formatVideoFrameRate(videoInfo?.video?.frameRate),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}
