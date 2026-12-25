import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/image_save_service.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_preview_overlay.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_similar_sheet.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart'
    show kAppImageActionMenuDrawerKey;
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

enum _MoviePlotImageAction { findSimilarInMedia, searchSimilar, saveToLocal }

class MoviePlotGallery extends ConsumerWidget {
  const MoviePlotGallery({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.movie,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool mobile;
  final MovieDetailDto movie;
  final bool isPlaceholder;

  List<MovieImageDto> get _plotImages => movie.plotImages;

  /// 可查正片相似画面时返回影片（需开启图搜且有有效媒体），否则为 null。
  MovieDetailDto? _similarSearchMovie(WidgetRef ref) {
    return !isPlaceholder &&
            movie.mediaItems.any((item) => item.valid) &&
            ref.read(imageSearchEnabledProvider)
        ? movie
        : null;
  }

  Future<void> _openSimilarInMedia(
    BuildContext hostContext,
    WidgetRef ref,
    MovieDetailDto target,
    int index,
    BuildContext? closeRouteContext,
  ) => _popAndRun(closeRouteContext, hostContext, () async {
    final playback = await showMoviePlotSimilarThumbnailsSheet(
      context: hostContext,
      movie: target,
      plotImage: _plotImages[index],
      mobile: mobile,
    );
    if (playback == null || !hostContext.mounted) return;
    launchMovieDetailPlayback(
      hostContext,
      ref,
      movieNumber: movieNumber,
      mobile: mobile,
      movie: target,
      mediaId: playback.mediaId,
      positionSeconds: playback.offsetSeconds,
    );
  });

  Future<void> _showImageMenu(
    BuildContext menuContext,
    BuildContext hostContext,
    WidgetRef ref,
    int index,
    Offset globalPosition, {
    bool closeCurrentRouteOnSearch = false,
  }) {
    final target = _plotImages[index].id > 0 ? _similarSearchMovie(ref) : null;
    return showMoviePlotImageActionMenu(
      context: menuContext,
      hostContext: hostContext,
      ref: ref,
      plotImages: _plotImages,
      movieNumber: movieNumber,
      index: index,
      globalPosition: globalPosition,
      closeCurrentRouteOnSearch: closeCurrentRouteOnSearch,
      mobile: mobile,
      onFindSimilarInMedia: target == null
          ? null
          : () => _openSimilarInMedia(
              hostContext,
              ref,
              target,
              index,
              closeCurrentRouteOnSearch ? menuContext : null,
            ),
    );
  }

  Future<void> _openPreview(BuildContext context, WidgetRef ref, int index) {
    final target = _similarSearchMovie(ref);
    return showMoviePlotPreviewOverlay(
      context: context,
      plotImages: _plotImages,
      initialIndex: index,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      headerActionBuilder: target == null
          ? null
          : (previewContext, previewIndex) {
              if (_plotImages[previewIndex].id <= 0) return null;
              return AppTextButton(
                label: AppLocalizations.of(
                  previewContext,
                ).movieActionFindSimilarInMedia,
                icon: const Icon(Icons.video_library_outlined),
                size: AppTextButtonSize.xSmall,
                onPressed: () => _openSimilarInMedia(
                  context,
                  ref,
                  target,
                  previewIndex,
                  previewContext,
                ),
              );
            },
      onRequestImageMenu: (menuContext, previewIndex, position) =>
          _showImageMenu(
            menuContext,
            context,
            ref,
            previewIndex,
            position,
            closeCurrentRouteOnSearch: true,
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plotImages = _plotImages;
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
              onTap: () => _openPreview(context, ref, index),
              onRequestMenu: (globalPosition) =>
                  _showImageMenu(context, context, ref, index, globalPosition),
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

Future<void> _popAndRun(
  BuildContext? closeRouteContext,
  BuildContext hostContext,
  Future<void> Function() action,
) async {
  if (closeRouteContext != null && closeRouteContext.mounted) {
    Navigator.of(closeRouteContext).pop();
    await Future<void>.microtask(() {});
  }
  if (!hostContext.mounted) return;
  await action();
}

Future<void> showMoviePlotImageActionMenu({
  required BuildContext context,
  required BuildContext hostContext,
  required WidgetRef ref,
  required List<MovieImageDto> plotImages,
  required String movieNumber,
  required int index,
  required Offset globalPosition,
  bool closeCurrentRouteOnSearch = false,
  bool? mobile,
  Future<void> Function()? onFindSimilarInMedia,
}) async {
  if (index < 0 || index >= plotImages.length) return;
  final imageUrl = plotImages[index].origin.trim();
  if (imageUrl.isEmpty) return;

  final l10n = AppLocalizations.of(context);
  final isMobile =
      mobile ?? (AppPlatformScope.maybeOf(context) == AppPlatform.mobile);
  final action = await showAppActionMenu<_MoviePlotImageAction>(
    context: context,
    globalPosition: globalPosition,
    presentation: isMobile
        ? AppMenuPresentation.bottomDrawer
        : AppMenuPresentation.popup,
    drawerKey: isMobile ? kAppImageActionMenuDrawerKey : null,
    items: <AppMenuItem<_MoviePlotImageAction>>[
      if (onFindSimilarInMedia != null)
        AppMenuItem(
          value: _MoviePlotImageAction.findSimilarInMedia,
          label: l10n.movieActionFindSimilarInMedia,
          icon: Icons.video_library_outlined,
        ),
      if (ref.read(imageSearchEnabledProvider))
        AppMenuItem(
          value: _MoviePlotImageAction.searchSimilar,
          label: l10n.movieActionSearchSimilarImages,
          icon: Icons.image_search_outlined,
        ),
      AppMenuItem(
        value: _MoviePlotImageAction.saveToLocal,
        label: l10n.movieActionSaveToLocal,
        icon: Icons.download_outlined,
      ),
    ],
  );
  if (action == null) return;

  final fileName = 'movie_plot_${movieNumber}_${index + 1}.webp';
  switch (action) {
    case _MoviePlotImageAction.findSimilarInMedia:
      await onFindSimilarInMedia?.call();
    case _MoviePlotImageAction.searchSimilar:
      if (!hostContext.mounted) return;
      await _popAndRun(
        closeCurrentRouteOnSearch ? context : null,
        hostContext,
        () => launchMovieImageSearch(
          hostContext,
          movieNumber: movieNumber,
          imageUrl: imageUrl,
          fileName: fileName,
          mobile: isMobile,
          fallbackError: AppLocalizations.of(
            hostContext,
          ).movieActionReadImageFailed,
        ),
      );
    case _MoviePlotImageAction.saveToLocal:
      if (!hostContext.mounted) return;
      await _saveToLocal(
        context: hostContext,
        ref: ref,
        imageUrl: imageUrl,
        fileName: fileName,
      );
  }
}

Future<void> _saveToLocal({
  required BuildContext context,
  required WidgetRef ref,
  required String imageUrl,
  required String fileName,
}) async {
  final l10n = AppLocalizations.of(context);
  final result =
      await ImageSaveService(
        fetchBytes: ref.read(apiClientProvider).getBytes,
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
