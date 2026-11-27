import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/image_save_service.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_point_dto.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_dialog.dart';
import 'package:sakuramedia/features/moments/widgets/moment_collection_dialogs.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 图搜结果卡的预览、右键菜单、相似图搜、保存本地与标记/合集动作。
class ImageSearchResultActions {
  const ImageSearchResultActions({
    required this.mobile,
    required this.resultPreviewPresentation,
    this.fallbackPath,
    this.onSearchSimilar,
    this.onOpenPlayer,
    this.onOpenMovieDetail,
    this.onOpenActorDetail,
  });

  final bool mobile;
  final String? fallbackPath;
  final AppAdaptiveModalVariant resultPreviewPresentation;
  final Future<bool> Function(
    BuildContext context,
    ImageSearchResultItemDto item,
  )?
  onSearchSimilar;
  final void Function(BuildContext context, ImageSearchResultItemDto item)?
  onOpenPlayer;
  final void Function(BuildContext context, ImageSearchResultItemDto item)?
  onOpenMovieDetail;
  final void Function(BuildContext context, int actorId)? onOpenActorDetail;

  Future<void> openPreviewDialog(
    BuildContext context,
    WidgetRef ref,
    ImageSearchResultItemDto item,
  ) async {
    int? selectedActorId;
    final action = await showMediaPreviewOverlay(
      context: context,
      variant: resultPreviewPresentation,
      drawerKey: resultPreviewPresentation == AppAdaptiveModalVariant.drawer
          ? const Key('image-search-result-preview-bottom-sheet')
          : null,
      builder: (_) => ImageSearchResultPreviewDialog(
        item: item,
        onActorSelected: (actorId) => selectedActorId = actorId,
      ),
    );
    if (!context.mounted) return;
    if (selectedActorId case final actorId?) {
      if (onOpenActorDetail != null) {
        onOpenActorDetail!(context, actorId);
      } else if (mobile) {
        MobileRoutes.actorDetail(actorId: actorId).push(context);
      } else {
        DesktopRoutes.actorDetail(
          actorId: actorId,
          fallbackPath: desktopImageSearchPath,
        ).push(context);
      }
      return;
    }
    if (action == null) return;
    switch (action) {
      case MediaPreviewAction.searchSimilar:
        await searchSimilar(context, item);
      case MediaPreviewAction.play:
        openPlayer(context, item);
      case MediaPreviewAction.openMovieDetail:
        openMovieDetail(context, item);
      case MediaPreviewAction.addToCollection:
        await _addToCollection(context, ref, item);
    }
  }

  Future<bool> searchSimilar(
    BuildContext context,
    ImageSearchResultItemDto item,
  ) async {
    if (onSearchSimilar != null) {
      return onSearchSimilar!(context, item);
    }
    if (mobile) {
      final imageUrl = item.image.origin;
      final fileName =
          'image_search_${item.movieNumber}_${item.thumbnailId}.${guessImageFileExtension(imageUrl)}';
      try {
        final imageBytes = await ProviderScope.containerOf(
          context,
          listen: false,
        ).read(apiClientProvider).getBytes(imageUrl);
        if (!context.mounted) return false;
        final nextDraftId = saveImageSearchDraft(
          context,
          fileName: fileName,
          bytes: imageBytes,
          mimeType: guessImageMimeType(fileName),
        );
        await MobileRoutes.imageSearch(
          draftId: nextDraftId,
          currentMovieNumber: item.movieNumber,
        ).push<bool>(context);
        return true;
      } catch (error) {
        if (context.mounted) {
          final l10n = AppLocalizations.of(context);
          showToast(
            apiErrorMessage(
              error,
              fallback: l10n.imageSearchReadResultImageFailed,
              l10n: l10n,
            ),
            tone: AppToastTone.error,
          );
        }
        return false;
      }
    }
    try {
      await launchDesktopImageSearchFromUrl(
        context,
        imageUrl: item.imageUrl,
        fallbackPath: fallbackPath ?? desktopOverviewPath,
        fileName: item.defaultFileName,
      );
      return true;
    } catch (_) {
      if (context.mounted) {
        showToast(
          AppLocalizations.of(context).imageSearchReadResultImageFailed,
          tone: AppToastTone.error,
        );
      }
      return false;
    }
  }

  void openPlayer(BuildContext context, ImageSearchResultItemDto item) {
    if (onOpenPlayer != null) {
      onOpenPlayer!(context, item);
      return;
    }
    unawaited(
      launchMoviePlayback(
        context,
        movieNumber: item.movieNumber,
        mediaId: item.mediaId > 0 ? item.mediaId : null,
        positionSeconds: item.offsetSeconds,
        inAppFallbackPath: mobile ? null : desktopImageSearchPath,
      ),
    );
  }

  void openMovieDetail(BuildContext context, ImageSearchResultItemDto item) {
    if (onOpenMovieDetail != null) {
      onOpenMovieDetail!(context, item);
      return;
    }
    final route = mobile
        ? MobileRoutes.movieDetail(movieNumber: item.movieNumber)
        : DesktopRoutes.movieDetail(
            movieNumber: item.movieNumber,
            fallbackPath: desktopImageSearchPath,
          );
    route.push(context);
  }

  Future<void> showContextMenu(
    BuildContext context,
    WidgetRef ref,
    ImageSearchResultItemDto item,
    Offset globalPosition,
  ) async {
    final point = await _loadMatchingPoint(ref, item);
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final hasMedia = item.mediaId > 0;
    final action = await showAppActionMenu<AppImageActionType>(
      context: context,
      globalPosition: globalPosition,
      items: buildImageActionMenuItems(<AppImageActionDescriptor>[
        AppImageActionDescriptor(
          type: AppImageActionType.searchSimilar,
          label: l10n.imageSearchSimilarAction,
          icon: Icons.image_search_outlined,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.saveToLocal,
          label: l10n.imageSearchSaveToLocal,
          icon: Icons.download_outlined,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.toggleMark,
          label: point == null
              ? l10n.imageSearchAddMark
              : l10n.imageSearchRemoveMark,
          icon: point == null
              ? Icons.bookmark_add_outlined
              : Icons.bookmark_remove_outlined,
          enabled: hasMedia,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.addToCollection,
          label: l10n.imageSearchAddToCollection,
          icon: Icons.collections_bookmark_outlined,
          enabled: hasMedia && item.thumbnailId > 0,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.play,
          label: l10n.imageSearchPlay,
          icon: Icons.play_circle_outline_rounded,
          enabled: hasMedia,
        ),
        AppImageActionDescriptor(
          type: AppImageActionType.movieDetail,
          label: l10n.imageSearchMovieDetail,
          icon: Icons.info_outline_rounded,
        ),
      ]),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case AppImageActionType.searchSimilar:
        await searchSimilar(context, item);
      case AppImageActionType.saveToLocal:
        await saveToLocal(context, ref, item);
      case AppImageActionType.toggleMark:
        await _togglePoint(context, ref, item, point);
      case AppImageActionType.addToCollection:
        await _addToCollection(context, ref, item, point: point);
      case AppImageActionType.play:
        openPlayer(context, item);
      case AppImageActionType.setCover:
        break;
      case AppImageActionType.movieDetail:
        openMovieDetail(context, item);
    }
  }

  Future<void> saveToLocal(
    BuildContext context,
    WidgetRef ref,
    ImageSearchResultItemDto item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final result =
        await ImageSaveService(
          fetchBytes: ref.read(apiClientProvider).getBytes,
        ).saveImageFromUrl(
          imageUrl: item.imageUrl,
          fileName: item.defaultFileName,
          dialogTitle: l10n.imageSearchSaveToLocal,
          l10n: l10n,
        );
    if (!context.mounted) return;
    switch (result.status) {
      case ImageSaveStatus.success:
        showToast(
          result.message ?? l10n.imageSearchImageSaved,
          tone: AppToastTone.success,
        );
      case ImageSaveStatus.failed:
        showToast(
          result.message ?? l10n.imageSearchSaveFailed,
          tone: AppToastTone.error,
        );
      case ImageSaveStatus.cancelled:
        break;
    }
  }

  Future<MediaPointDto?> _loadMatchingPoint(
    WidgetRef ref,
    ImageSearchResultItemDto item,
  ) async {
    if (item.mediaId <= 0 || item.thumbnailId <= 0) return null;
    final points = await ref
        .read(mediaApiProvider)
        .getMediaPoints(mediaId: item.mediaId);
    for (final point in points) {
      if (point.thumbnailId == item.thumbnailId) return point;
    }
    return null;
  }

  Future<void> _togglePoint(
    BuildContext context,
    WidgetRef ref,
    ImageSearchResultItemDto item,
    MediaPointDto? point,
  ) async {
    if (item.mediaId <= 0 || item.thumbnailId <= 0) return;
    try {
      if (point == null) {
        await ref
            .read(mediaApiProvider)
            .createMediaPoint(
              mediaId: item.mediaId,
              thumbnailId: item.thumbnailId,
            );
        if (context.mounted) {
          showToast(
            AppLocalizations.of(context).imageSearchMarkAdded,
            tone: AppToastTone.success,
          );
        }
      } else {
        await ref
            .read(mediaApiProvider)
            .deleteMediaPoint(pointId: point.pointId);
        if (context.mounted) {
          showToast(
            AppLocalizations.of(context).imageSearchMarkRemoved,
            tone: AppToastTone.success,
          );
        }
      }
    } catch (_) {
      if (context.mounted) {
        showToast(
          AppLocalizations.of(context).imageSearchMarkUpdateFailed,
          tone: AppToastTone.error,
        );
      }
    }
  }

  Future<void> _addToCollection(
    BuildContext context,
    WidgetRef ref,
    ImageSearchResultItemDto item, {
    MediaPointDto? point,
  }) async {
    if (item.mediaId <= 0 || item.thumbnailId <= 0) return;
    final existingPoint = point ?? await _loadMatchingPoint(ref, item);
    if (!context.mounted) return;
    await showAddToMomentCollectionDialog(
      context,
      pointId: existingPoint?.pointId,
      mediaId: existingPoint == null ? item.mediaId : null,
      thumbnailId: existingPoint == null ? item.thumbnailId : null,
    );
  }
}
