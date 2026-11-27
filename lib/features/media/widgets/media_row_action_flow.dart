import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/widgets/media_action_preview_header.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_action_grid.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_actions_panel.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 媒体列表 JAV 行点击后的弹层动作；由调用方在弹层关闭后执行
/// （避免跳路由 / 起播被正在关闭的弹层一起 pop）。
enum MediaMovieAction { play, openMovieDetail }

/// 移动端媒体卡片「更多」操作表动作。
enum MediaManagementRowAction { editTags, retryThumbnails, transfer, delete }

/// 「媒体管理」媒体列表行点击后的动作编排：JAV → 影片操作弹层（播放 / 影片详情），
/// PornBox → 复用视频操作弹窗 / 底部抽屉（播放 / 缩略图 / 加入合集）。
Future<void> openMediaRowActions(
  BuildContext context,
  WidgetRef ref,
  MediaListItemDto item, {
  required bool mobile,
  void Function(BuildContext context, String movieNumber)? onOpenMovieDetail,
  bool previewWhenNoActions = false,
}) async {
  final movieNumber = item.movieNumber?.trim();
  if (item.isJav && movieNumber != null && movieNumber.isNotEmpty) {
    final action = await showMediaMovieActionsOverlay(
      context: context,
      item: item,
      mobile: mobile,
      canOpenMovieDetail: onOpenMovieDetail != null,
    );
    if (!context.mounted) return;
    switch (action) {
      case MediaMovieAction.play:
        await launchMoviePlayback(
          context,
          movieNumber: movieNumber,
          mediaId: item.id,
        );
      case MediaMovieAction.openMovieDetail:
        onOpenMovieDetail!.call(context, movieNumber);
      case null:
        break;
    }
    return;
  }

  final videoItemId = item.videoItemId;
  if (item.isVideo && videoItemId != null && videoItemId > 0) {
    await _openPornboxActions(
      context,
      ref,
      item,
      videoItemId: videoItemId,
      mobile: mobile,
    );
    return;
  }

  if (previewWhenNoActions) {
    await showMediaMovieActionsOverlay(
      context: context,
      item: item,
      mobile: mobile,
    );
  }
}

/// JAV 媒体行的「影片操作」弹层：桌面居中对话弹窗、移动端底部抽屉。
Future<MediaMovieAction?> showMediaMovieActionsOverlay({
  required BuildContext context,
  required MediaListItemDto item,
  required bool mobile,
  bool canOpenMovieDetail = false,
}) {
  return showAppAdaptiveModal<MediaMovieAction>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    dialogKey: const Key('media-row-movie-actions-dialog'),
    drawerKey: const Key('media-row-movie-actions-drawer'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    mobileMaxHeightFactor: 0.62,
    builder: (_) => _MediaMovieActionsContent(
      item: item,
      mobile: mobile,
      canOpenMovieDetail: canOpenMovieDetail,
    ),
  );
}

/// 移动端媒体卡片的「更多」底部操作表。
Future<MediaManagementRowAction?> showMediaManagementRowActions({
  required BuildContext context,
  required String title,
  String? titleSubtitle,
  required String? retryThumbnailsLabel,
  String? retryThumbnailsSubtitle,
  bool showEditTags = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppActionMenu<MediaManagementRowAction>(
    context: context,
    presentation: AppMenuPresentation.bottomDrawer,
    drawerKey: const Key('media-management-row-actions'),
    title: title,
    titleSubtitle: titleSubtitle,
    items: <AppMenuItem<MediaManagementRowAction>>[
      AppMenuItem(
        key: const Key('media-management-row-action-edit-tags'),
        value: MediaManagementRowAction.editTags,
        label: l10n.mediaListTagsEdit,
        icon: Icons.sell_outlined,
        visible: showEditTags,
      ),
      AppMenuItem(
        key: const Key('media-management-row-action-retry-thumbnails'),
        value: MediaManagementRowAction.retryThumbnails,
        label: retryThumbnailsLabel ?? '',
        subtitle: retryThumbnailsSubtitle,
        icon: Icons.refresh_rounded,
        visible: retryThumbnailsLabel != null,
      ),
      AppMenuItem(
        key: const Key('media-management-row-action-transfer'),
        value: MediaManagementRowAction.transfer,
        label: l10n.mediaListActionTransfer,
        subtitle: l10n.mediaListActionTransferToLibrary,
        icon: Icons.drive_file_move_outline,
      ),
      AppMenuItem(
        key: const Key('media-management-row-action-delete'),
        value: MediaManagementRowAction.delete,
        label: l10n.mediaListRowActionDelete,
        subtitle: l10n.mediaListRowActionDeleteSubtitle,
        icon: Icons.delete_outline_rounded,
        tone: AppTextTone.error,
      ),
    ],
  );
}

class _MediaMovieActionsContent extends StatelessWidget {
  const _MediaMovieActionsContent({
    required this.item,
    required this.mobile,
    required this.canOpenMovieDetail,
  });

  final MediaListItemDto item;
  final bool mobile;
  final bool canOpenMovieDetail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPlay = item.valid;
    final isLandscape = mobile
        ? !item.usesThinCover && item.hasWideCover
        : item.hasWideCover;
    void popAction(MediaMovieAction action) =>
        Navigator.of(context).pop(action);

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaActionPreviewHeader(
          coverUrl: mobile ? item.preferredCoverUrl : item.wideCoverUrl,
          coverFit: isLandscape ? BoxFit.cover : BoxFit.contain,
          coverKey: const Key('media-row-movie-actions-cover'),
          durationSeconds: item.durationSeconds,
          onPlay: canPlay ? () => popAction(MediaMovieAction.play) : null,
          playButtonKey: const Key('media-row-movie-actions-center-play'),
          title: item.displayHeading(l10n),
          titleKey: const Key('media-row-movie-actions-title'),
          titleMaxLines: 1,
          subtitle: item.displaySubtitle,
        ),
        SizedBox(height: context.appSpacing.lg),
        MediaPreviewActionGrid(
          gridKey: const Key('media-row-movie-actions-grid'),
          layout: MediaPreviewActionGridLayout.horizontalScroll,
          spacing: context.appSpacing.sm,
          tileWidth: 72,
          actions: [
            MediaPreviewActionItem(
              key: const Key('media-row-movie-actions-play'),
              label: l10n.mediaListActionPlay,
              icon: Icons.play_circle_outline_rounded,
              onTap: canPlay ? () => popAction(MediaMovieAction.play) : null,
            ),
            if (canOpenMovieDetail)
              MediaPreviewActionItem(
                key: const Key('media-row-movie-actions-open-detail'),
                label: l10n.mediaListActionMovieDetail,
                icon: Icons.info_outline_rounded,
                onTap: () => popAction(MediaMovieAction.openMovieDetail),
              ),
          ],
        ),
      ],
    );
    return mobile ? SingleChildScrollView(child: body) : body;
  }
}

Future<void> _openPornboxActions(
  BuildContext context,
  WidgetRef ref,
  MediaListItemDto item, {
  required int videoItemId,
  required bool mobile,
}) {
  final video = VideoItemListItemDto(
    id: videoItemId,
    title: item.title ?? '',
    coverImage: item.coverImage,
    durationSeconds: item.durationSeconds,
    fileSizeBytes: item.fileSizeBytes,
    mediaCount: 1,
    canPlay: item.valid,
    collections: item.collections,
  );
  return showVideoActions(
    context,
    video: video,
    onPlay: () => unawaited(_playVideo(context, video, mobile: mobile)),
    onThumbnails: () =>
        (mobile
                ? MobileRoutes.videoThumbnail(videoId: videoItemId)
                : DesktopRoutes.videoThumbnail(videoId: videoItemId))
            .push(context),
    onAddToCollection: () => unawaited(
      _addToCollection(
        context,
        ref,
        videoItemId: videoItemId,
        collections: item.collections,
        mobile: mobile,
      ),
    ),
    collections: item.collections,
    onCollectionTap: (collection) =>
        (mobile
                ? MobileRoutes.videoCollectionDetail(
                    collectionId: collection.id,
                  )
                : DesktopRoutes.videoCollectionDetail(
                    collectionId: collection.id,
                  ))
            .push(context),
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
}

Future<void> _playVideo(
  BuildContext context,
  VideoItemListItemDto video, {
  required bool mobile,
}) async {
  if (await tryLaunchExternalVideoPlayback(
    context,
    videoId: video.id,
    title: video.preferredTitle,
  )) {
    return;
  }
  if (!context.mounted) return;
  await (mobile
          ? MobileRoutes.videoPlayer(videoId: video.id)
          : DesktopRoutes.videoPlayer(videoId: video.id))
      .push(context);
}

Future<void> _addToCollection(
  BuildContext context,
  WidgetRef ref, {
  required int videoItemId,
  required List<VideoCollectionRef> collections,
  required bool mobile,
}) async {
  await showAddToVideoCollectionDialog(
    context,
    videoItemId: videoItemId,
    collectedRefs: collections,
    presentation: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
  );
  ref
      .read(videoMutationEventsProvider.notifier)
      .reportCollectionMembershipChanged(videoId: videoItemId);
}
