import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/image_file_extension.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/image_search/presentation/actions/image_search_launcher.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/widgets/moment_collection_dialogs.dart';
import 'package:sakuramedia/features/player/pages/video_player_page.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/player/widgets/quick_play_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/domain/media/preview/media_preview_dialog.dart';

/// 时刻预览统一流程：全部时刻列表、时刻合集详情与发现推荐时刻都走这里。
///
/// 预览层固定按「内联导航 + 可加入合集 + 演员可点」配置，关闭后由本函数统一
/// 分发相似图片 / 加入合集 / 播放 / 影片详情 / 演员详情。平台分支读
/// `AppPlatformScope`（查不到按桌面）。
///
/// [isRecommendation] 用于发现推荐时刻：推荐条目的 `pointId` 是推荐 ID，
/// 预览层改按 mediaId + thumbnailId 反查真实标记，加入合集也走同一反查。
Future<void> showMomentPreviewFlow({
  required BuildContext context,
  required MomentListItem item,
  required String fallbackPath,
  Key? drawerKey,
  VoidCallback? onPointRemoved,
  bool isRecommendation = false,
}) async {
  int? selectedActorId;
  final imageUrl = item.image?.origin ?? '';
  final pointId = isRecommendation ? null : item.pointId;
  final action = await showMediaPreviewOverlay(
    context: context,
    variant: AppAdaptiveModalVariant.auto,
    drawerKey: drawerKey,
    builder: (_) => MediaPreviewDialog(
      item: MediaPreviewItem(
        imageUrl: imageUrl,
        pointId: pointId,
        fileName: _buildMomentImageFileName(item, imageUrl),
        mediaId: item.mediaId,
        movieNumber: item.movieNumber,
        videoItemId: item.videoItemId,
        thumbnailId: item.thumbnailId,
        offsetSeconds: item.offsetSeconds,
      ),
      availableActions: <MediaPreviewAction>{
        if (imageUrl.isNotEmpty) MediaPreviewAction.searchSimilar,
        if (pointId != null || (item.mediaId > 0 && item.thumbnailId > 0))
          MediaPreviewAction.addToCollection,
        if (item.mediaId > 0) MediaPreviewAction.play,
        if (item.hasSourceMovie) MediaPreviewAction.openMovieDetail,
      },
      onPointRemoved: onPointRemoved,
      // 推荐条目删除标记后卡片仍在，保留预览层让用户可重新添加。
      closeOnPointRemoved: !isRecommendation,
      useInlineNavigation: true,
      onActorSelected: (actorId) => selectedActorId = actorId,
    ),
  );
  if (!context.mounted) {
    return;
  }
  final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
  final actorId = selectedActorId;
  if (actorId != null) {
    (isMobile
            ? MobileRoutes.actorDetail(actorId: actorId)
            : DesktopRoutes.actorDetail(
                actorId: actorId,
                fallbackPath: fallbackPath,
              ))
        .push(context);
    return;
  }
  switch (action) {
    case MediaPreviewAction.searchSimilar:
      await _searchSimilar(context, item, isMobile, fallbackPath);
    case MediaPreviewAction.addToCollection:
      await addMomentItemToCollection(
        context,
        item: item,
        isRecommendation: isRecommendation,
      );
    case MediaPreviewAction.play:
      await playMomentItem(
        context: context,
        item: item,
        fallbackPath: fallbackPath,
      );
    case MediaPreviewAction.openMovieDetail:
      openMomentSourceMovie(
        context: context,
        item: item,
        fallbackPath: fallbackPath,
      );
    case null:
      return;
  }
}

/// 时刻「加入合集」统一入口：悬停动作行与预览回执共用。
///
/// 真实时刻直接用它自己的 `pointId`；推荐条目的 `pointId` 是推荐 ID，先用
/// mediaId + thumbnailId 反查真实标记，查不到时不打开选择器（避免把推荐 ID
/// 当真实时刻写入合集）。
Future<void> addMomentItemToCollection(
  BuildContext context, {
  required MomentListItem item,
  bool isRecommendation = false,
}) async {
  int? pointId = item.pointId;
  if (isRecommendation) {
    try {
      pointId = await _resolveRealPointId(context, item);
    } catch (_) {
      if (context.mounted) {
        showToast(
          AppLocalizations.of(context).momentErrorInfoLoadFailed,
          tone: AppToastTone.error,
        );
      }
      return;
    }
    if (!context.mounted) {
      return;
    }
    if (pointId == null) {
      showToast(
        AppLocalizations.of(context).momentErrorGone,
        tone: AppToastTone.error,
      );
      return;
    }
  }
  await showAddToMomentCollectionDialog(context, pointId: pointId);
}

Future<int?> _resolveRealPointId(
  BuildContext context,
  MomentListItem item,
) async {
  if (item.mediaId <= 0) {
    return null;
  }
  final points = await ProviderScope.containerOf(
    context,
    listen: false,
  ).read(mediaApiProvider).getMediaPoints(mediaId: item.mediaId);
  for (final point in points) {
    if (point.thumbnailId == item.thumbnailId) {
      return point.pointId;
    }
  }
  return null;
}

/// 打开时刻来源影片详情：预览回执、时刻列表与合集详情的悬停「影片」都走这里。
///
/// 视频时刻没有影片详情（`movieNumber` 为空），直接忽略；平台按
/// `AppPlatformScope` 自行判定（查不到按桌面）。
void openMomentSourceMovie({
  required BuildContext context,
  required MomentListItem item,
  required String fallbackPath,
}) {
  if (!item.hasSourceMovie) {
    return;
  }
  final movieNumber = item.movieNumber!;
  (AppPlatformScope.maybeOf(context) == AppPlatform.mobile
          ? MobileRoutes.movieDetail(movieNumber: movieNumber)
          : DesktopRoutes.movieDetail(
              movieNumber: movieNumber,
              fallbackPath: fallbackPath,
            ))
      .push(context);
}

Future<void> _searchSimilar(
  BuildContext context,
  MomentListItem item,
  bool isMobile,
  String fallbackPath,
) async {
  final imageUrl = item.image?.origin ?? '';
  if (imageUrl.isEmpty) {
    return;
  }
  try {
    await launchImageSearchFromUrl(
      context,
      imageUrl: imageUrl,
      routePath: isMobile ? mobileImageSearchPath : desktopImageSearchPath,
      fallbackPath: fallbackPath,
      fileName: _buildMomentImageFileName(item, imageUrl),
    );
  } catch (_) {
    if (context.mounted) {
      showToast(
        AppLocalizations.of(context).momentErrorResultImageLoadFailed,
        tone: AppToastTone.error,
      );
    }
  }
}

/// 播放一个时刻：JAV 时刻跳进影片播放器的对应位置，视频时刻走快速播放。
///
/// 预览回执与时刻列表悬停播放键共用；平台按 `AppPlatformScope` 自行判定
/// （查不到按桌面），保证两个入口行为一致。
Future<void> playMomentItem({
  required BuildContext context,
  required MomentListItem item,
  required String fallbackPath,
}) async {
  final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
  if (!item.isVideo) {
    final movieNumber = item.movieNumber;
    if (movieNumber == null || movieNumber.isEmpty) {
      return;
    }
    await launchMoviePlayback(
      context,
      movieNumber: movieNumber,
      mediaId: item.mediaId > 0 ? item.mediaId : null,
      positionSeconds: item.offsetSeconds,
      inAppFallbackPath: fallbackPath,
    );
    return;
  }
  final videoId = item.videoItemId!;
  final title = item.localizedDisplayLabel(AppLocalizations.of(context));
  if (!isMobile) {
    await showVideoQuickPlayDialog(context, videoId: videoId, title: title);
    return;
  }
  if (await tryLaunchExternalVideoPlayback(
    context,
    videoId: videoId,
    title: title,
  )) {
    return;
  }
  if (!context.mounted) {
    return;
  }
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => VideoPlayerPage(
        videoId: videoId,
        initialTitle: title,
        fallbackPath: mobilePornboxPath,
        mobile: true,
      ),
    ),
  );
}

String _buildMomentImageFileName(MomentListItem item, String imageUrl) {
  final extension = guessImageFileExtension(imageUrl, fallback: 'webp');
  final movieNumber = item.movieNumber;
  if (movieNumber != null && movieNumber.isNotEmpty) {
    return 'moment_${movieNumber}_${item.pointId}.$extension';
  }
  return 'moment_video_${item.videoItemId ?? 0}_${item.pointId}.$extension';
}
