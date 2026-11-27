import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/image_save_service.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_preview_overlay.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

class MoviePlotGallery extends StatelessWidget {
  const MoviePlotGallery({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.plotImages,
  });

  final String movieNumber;
  final bool mobile;
  final List<MovieImageDto> plotImages;

  Future<void> _showImageMenu(
    BuildContext menuContext,
    BuildContext hostContext,
    int index,
    Offset globalPosition, {
    bool closeCurrentRouteOnSearch = false,
  }) {
    return showMoviePlotImageActionMenu(
      context: menuContext,
      hostContext: hostContext,
      plotImages: plotImages,
      movieNumber: movieNumber,
      index: index,
      globalPosition: globalPosition,
      closeCurrentRouteOnSearch: closeCurrentRouteOnSearch,
      mobile: mobile,
    );
  }

  Future<void> _openPreview(BuildContext context, int index) {
    return showMoviePlotPreviewOverlay(
      context: context,
      plotImages: plotImages,
      initialIndex: index,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      onRequestImageMenu: (menuContext, previewIndex, position) =>
          _showImageMenu(
            menuContext,
            context,
            previewIndex,
            position,
            closeCurrentRouteOnSearch: true,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (plotImages.isEmpty) {
      return MovieDetailEmptyPanel(
        message: AppLocalizations.of(context).movieWidgetNoPlotImages,
      );
    }

    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List<Widget>.generate(plotImages.length, (index) {
          final thumbnail = MoviePlotThumbnail(
            maxHeight: tokens.movieDetailPlotThumbnailHeight,
            fallbackAspectRatio:
                tokens.movieDetailPlotThumbnailWidth /
                tokens.movieDetailPlotThumbnailHeight,
            borderRadius: context.appRadius.mdBorder,
            url: plotImages[index].origin,
          );
          return Padding(
            padding: EdgeInsets.only(
              right: index == plotImages.length - 1 ? 0 : spacing.sm,
            ),
            child: AppImageActionTrigger(
              key: Key('movie-plot-thumb-$index'),
              onTap: () => unawaited(_openPreview(context, index)),
              onRequestMenu: (globalPosition) =>
                  _showImageMenu(context, context, index, globalPosition),
              child: thumbnail,
            ),
          );
        }),
      ),
    );
  }
}

/// 统一的影片图片「相似图搜索」入口（剧情图 / 标记点 / 缩略图共用）。
Future<void> launchMovieImageSearch(
  BuildContext context, {
  required String movieNumber,
  required String imageUrl,
  required String fileName,
  required bool mobile,
  String? fallbackError,
}) async {
  if (imageUrl.isEmpty) return;
  try {
    if (mobile) {
      final container = ProviderScope.containerOf(context, listen: false);
      final imageBytes = await container
          .read(apiClientProvider)
          .getBytes(imageUrl);
      if (!context.mounted) return;
      final draftId = container
          .read(imageSearchDraftStoreProvider)
          .save(
            fileName: fileName,
            bytes: imageBytes,
            mimeType: guessImageMimeType(fileName),
          );
      context.push(
        AppPaths.imageSearch(
          draftId: draftId,
          currentMovieNumber: movieNumber,
          mobile: true,
        ),
      );
    } else {
      await launchDesktopImageSearchFromUrl(
        context,
        imageUrl: imageUrl,
        fallbackPath: AppPaths.movieDetail(movieNumber),
        fileName: fileName,
        currentMovieNumber: movieNumber,
      );
    }
  } catch (error) {
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      apiErrorMessage(
        error,
        fallback: fallbackError ?? l10n.moviePageImageLoadFailed,
        l10n: l10n,
      ),
      tone: AppToastTone.error,
    );
  }
}

Future<void> showMoviePlotImageActionMenu({
  required BuildContext context,
  required BuildContext hostContext,
  required List<MovieImageDto> plotImages,
  required String movieNumber,
  required int index,
  required Offset globalPosition,
  bool closeCurrentRouteOnSearch = false,
  bool? mobile,
}) async {
  if (index < 0 || index >= plotImages.length) return;
  final imageUrl = plotImages[index].origin.trim();
  if (imageUrl.isEmpty) return;

  final l10n = AppLocalizations.of(context);
  final isMobile =
      mobile ?? (AppPlatformScope.maybeOf(context) == AppPlatform.mobile);
  final action = await showAppActionMenu<AppImageActionType>(
    context: context,
    globalPosition: globalPosition,
    presentation: isMobile
        ? AppMenuPresentation.bottomDrawer
        : AppMenuPresentation.popup,
    drawerKey: isMobile ? kAppImageActionMenuDrawerKey : null,
    items: buildImageActionMenuItems(<AppImageActionDescriptor>[
      if (ProviderScope.containerOf(
        context,
        listen: false,
      ).read(imageSearchEnabledProvider))
        AppImageActionDescriptor(
          type: AppImageActionType.searchSimilar,
          label: l10n.movieActionSearchSimilarImages,
          icon: Icons.image_search_outlined,
        ),
      AppImageActionDescriptor(
        type: AppImageActionType.saveToLocal,
        label: l10n.movieActionSaveToLocal,
        icon: Icons.download_outlined,
      ),
    ]),
  );
  if (action == null) return;

  final fileName = 'movie_plot_${movieNumber}_${index + 1}.webp';
  switch (action) {
    case AppImageActionType.searchSimilar:
      if (closeCurrentRouteOnSearch && context.mounted) {
        Navigator.of(context).pop();
        unawaited(
          Future<void>.microtask(() async {
            if (!hostContext.mounted) return;
            await launchMovieImageSearch(
              hostContext,
              movieNumber: movieNumber,
              imageUrl: imageUrl,
              fileName: fileName,
              mobile: isMobile,
              fallbackError: AppLocalizations.of(
                hostContext,
              ).movieActionReadImageFailed,
            );
          }),
        );
      } else if (hostContext.mounted) {
        await launchMovieImageSearch(
          hostContext,
          movieNumber: movieNumber,
          imageUrl: imageUrl,
          fileName: fileName,
          mobile: isMobile,
          fallbackError: AppLocalizations.of(
            hostContext,
          ).movieActionReadImageFailed,
        );
      }
    case AppImageActionType.saveToLocal:
      if (!hostContext.mounted) return;
      await _saveToLocal(
        context: hostContext,
        imageUrl: imageUrl,
        fileName: fileName,
      );
    case AppImageActionType.toggleMark:
    case AppImageActionType.addToCollection:
    case AppImageActionType.play:
    case AppImageActionType.setCover:
    case AppImageActionType.movieDetail:
      break;
  }
}

Future<void> _saveToLocal({
  required BuildContext context,
  required String imageUrl,
  required String fileName,
}) async {
  final l10n = AppLocalizations.of(context);
  final result =
      await ImageSaveService(
        fetchBytes: ProviderScope.containerOf(
          context,
          listen: false,
        ).read(apiClientProvider).getBytes,
      ).saveImageFromUrl(
        imageUrl: imageUrl,
        fileName: fileName,
        dialogTitle: l10n.movieActionSaveToLocal,
        l10n: l10n,
      );
  if (!context.mounted) return;
  if (result.status == ImageSaveStatus.success) {
    showToast(
      result.message ?? l10n.movieActionImageSaved,
      tone: AppToastTone.success,
    );
  } else if (result.status == ImageSaveStatus.failed) {
    showToast(
      result.message ?? l10n.movieActionImageSaveFailed,
      tone: AppToastTone.error,
    );
  }
}
