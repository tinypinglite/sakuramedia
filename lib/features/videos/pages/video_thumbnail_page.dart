import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/widgets/create_clip_dialog.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_thumbnail_provider.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/media/widgets/media_thumbnail_action_support.dart';
import 'package:sakuramedia/features/media/widgets/media_thumbnail_tab.dart';

final _videoThumbnailDetailProvider = FutureProvider.autoDispose
    .family<VideoItemDetailDto, int>((ref, videoId) {
      return ref.watch(videosApiProvider).getVideoDetail(videoId: videoId);
    });

class VideoThumbnailContent extends ConsumerWidget {
  const VideoThumbnailContent({
    super.key,
    required this.videoId,
    required this.mobile,
  });

  final int videoId;
  final bool mobile;

  Future<void> _showThumbnailActions(
    BuildContext context,
    WidgetRef ref,
    int mediaId,
    int index,
    Offset globalPosition,
  ) async {
    final thumbnails = ref
        .read(movieDetailThumbnailProvider(mediaId))
        .thumbnails;
    if (index < 0 || index >= thumbnails.length) return;
    final thumbnail = thumbnails[index];
    final point = await findMediaPointForThumbnail(
      ref: ref,
      thumbnail: thumbnail,
    );
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<AppImageActionType>(
      context: context,
      globalPosition: globalPosition,
      items: buildImageActionMenuItems(
        buildMediaThumbnailActionDescriptors(
          l10n: l10n,
          showSearchSimilar: ref.read(imageSearchEnabledProvider),
          thumbnail: thumbnail,
          point: point,
          canSetCover: true,
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    final fileName = 'video_thumbnail_${videoId}_${thumbnail.thumbnailId}.webp';
    await handleMediaThumbnailAction(
      context: context,
      ref: ref,
      thumbnail: thumbnail,
      action: action,
      point: point,
      fileName: fileName,
      onSearchSimilar: () => mobile
          ? launchImageSearchFromUrl(
              context,
              imageUrl: thumbnail.image.origin,
              routePath: mobileImageSearchPath,
              fallbackPath: mobilePornboxPath,
              fileName: fileName,
            )
          : launchDesktopImageSearchFromUrl(
              context,
              imageUrl: thumbnail.image.origin,
              fallbackPath: desktopVideosPath,
              fileName: fileName,
            ),
      onPlay: () => context.push<void>(
        AppPaths.videoPlayer(
          videoId: videoId,
          positionSeconds: thumbnail.offsetSeconds,
          mobile: mobile,
        ),
        extra: mobile ? null : desktopVideosPath,
      ),
      onSetCover: () => _setCover(context, ref, thumbnail),
    );
  }

  Future<void> _setCover(
    BuildContext context,
    WidgetRef ref,
    MovieMediaThumbnailDto thumbnail,
  ) async {
    try {
      await ref
          .read(videosApiProvider)
          .setVideoCover(videoId: videoId, thumbnailId: thumbnail.thumbnailId);
      if (!context.mounted) return;
      ref
          .read(videoMutationEventsProvider.notifier)
          .reportCoverChanged(videoId: videoId);
      showToast(
        AppLocalizations.of(context).videoCoverSet,
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(error, fallback: l10n.videoCoverSetFailed, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _createClip(
    BuildContext context,
    WidgetRef ref,
    VideoItemDetailDto video,
    int mediaId,
  ) async {
    final thumbnailController = ref.read(
      movieDetailThumbnailProvider(mediaId).notifier,
    );
    final state = ref.read(movieDetailThumbnailProvider(mediaId));
    final start = state.clipStartThumbnail;
    final end = state.clipEndThumbnail;
    if (start == null || end == null) return;
    final created = await showCreateClipDialog(
      context,
      mediaId: start.mediaId,
      movieNumber: video.displayTitle(AppLocalizations.of(context)),
      startThumbnailId: start.thumbnailId,
      endThumbnailId: end.thumbnailId,
      startSeconds: start.offsetSeconds,
      endSeconds: end.offsetSeconds,
    );
    if (!context.mounted || created == null) return;
    showToast(
      AppLocalizations.of(context).videoClipCreated,
      tone: AppToastTone.success,
    );
    thumbnailController.toggleClipSelectionMode();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailProvider = _videoThumbnailDetailProvider(videoId);
    final l10n = AppLocalizations.of(context);
    final detailAsync = ref.watch(detailProvider);
    final initialMediaId = detailAsync.value?.mediaItems.firstOrNull?.mediaId;
    if (initialMediaId != null) {
      final thumbState = ref.read(movieDetailThumbnailProvider(initialMediaId));
      // 初始态 thumbnailsAsync 为 AsyncLoading（isLoading 恒为 true），不能用
      // !isLoading 拦住首次触发，幂等去重由 loadIfNeeded() 内部处理。
      if (!thumbState.hasLoaded) {
        // 等首帧把 MediaThumbnailTab 挂上 ref.watch 后再发请求，避免 autoDispose 提前回收。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            ref
                .read(movieDetailThumbnailProvider(initialMediaId).notifier)
                .loadIfNeeded();
          }
        });
      }
    }
    return detailAsync.when(
      loading: () => const Center(child: AppInlineSpinner()),
      error: (error, _) => Center(
        child: AppErrorState(
          title: l10n.videoLoadFailed,
          message: apiErrorMessage(
            error,
            fallback: l10n.videoDetailLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(detailProvider),
          retryLabel: l10n.videoReload,
        ),
      ),
      data: (video) {
        final media = video.mediaItems.firstOrNull;
        if (media == null) {
          return Center(
            child: AppErrorState(
              title: l10n.videoLoadFailed,
              message: l10n.videoNoAvailableMedia,
              onRetry: () => ref.invalidate(detailProvider),
              retryLabel: l10n.videoReload,
            ),
          );
        }
        final mediaId = media.mediaId;
        final metadata = <String>[
          if (video.durationSeconds > 0)
            formatMediaTimecode(video.durationSeconds),
          if (video.mediaItems.isNotEmpty)
            l10n.videoMediaCount(video.mediaItems.length),
        ].join(' · ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: context.appSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.displayTitle(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: mobile
                        ? context.appText.display.copyWith(height: 1.12)
                        : context.appText.title,
                  ),
                  if (mobile && metadata.isNotEmpty) ...[
                    SizedBox(height: context.appSpacing.xs),
                    Text(metadata, style: context.appText.caption),
                  ],
                ],
              ),
            ),
            Expanded(
              child: MediaThumbnailTab(
                mediaId: mediaId,
                glassChrome: mobile,
                thumbnailGenerationState: media.thumbnailGenerationState,
                thumbnailPreviewPresentation: mobile
                    ? AppAdaptiveModalVariant.drawer
                    : AppAdaptiveModalVariant.dialog,
                onThumbnailMenuRequested: (index, position) =>
                    _showThumbnailActions(
                      context,
                      ref,
                      mediaId,
                      index,
                      position,
                    ),
                onCreateClip: () => _createClip(context, ref, video, mediaId),
              ),
            ),
          ],
        );
      },
    );
  }
}
