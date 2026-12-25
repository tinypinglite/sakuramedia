import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

const double _kMobileDrawerHeightFactor = 0.78;
const double _kReferenceThumbHeight = 52;
const double _kCardAspectRatio = 16 / 9;

final _plotSimilarThumbnailsProvider = FutureProvider.autoDispose
    .family<List<ImageSearchResultItemDto>, ({int mediaId, int imageId})>(
      (ref, query) => ref
          .read(imageSearchApiProvider)
          .getPlotSimilarThumbnails(
            mediaId: query.mediaId,
            imageId: query.imageId,
          ),
      retry: kNoAsyncNotifierRetry,
    );

/// 打开「剧照查正片相似画面」弹层；用户点播放时返回目标媒体与秒数，由宿主发起播放。
Future<({int mediaId, int offsetSeconds})?>
showMoviePlotSimilarThumbnailsSheet({
  required BuildContext context,
  required MovieDetailDto movie,
  required MovieImageDto plotImage,
  required bool mobile,
}) {
  final tokens = context.appComponentTokens;
  return showAppAdaptiveModal<({int mediaId, int offsetSeconds})>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    desktopWidth: tokens.movieDetailDialogWidth,
    desktopHeight: tokens.movieDetailDialogMinHeight,
    mobileMaxHeightFactor: _kMobileDrawerHeightFactor,
    drawerIgnoreTopSafeArea: true,
    builder: (_) => _MoviePlotSimilarSheet(movie: movie, plotImage: plotImage),
  );
}

class _MoviePlotSimilarSheet extends ConsumerStatefulWidget {
  const _MoviePlotSimilarSheet({required this.movie, required this.plotImage});

  final MovieDetailDto movie;
  final MovieImageDto plotImage;

  @override
  ConsumerState<_MoviePlotSimilarSheet> createState() =>
      _MoviePlotSimilarSheetState();
}

class _MoviePlotSimilarSheetState
    extends ConsumerState<_MoviePlotSimilarSheet> {
  final Set<int> _togglingThumbnailIds = <int>{};
  int? _selectedMediaId;

  Future<void> _toggleMark(
    MovieMediaItemDto media,
    ImageSearchResultItemDto item,
    MovieMediaPointDto? existingPoint,
  ) async {
    if (!_togglingThumbnailIds.add(item.thumbnailId)) return;
    setState(() {});
    // toggleMediaPoint 内部已把失败收敛为结果，不会抛出。
    final result = await ref
        .read(movieDetailInteractionProvider(widget.movie.movieNumber).notifier)
        .toggleMediaPoint(
          media.mediaId,
          MovieMediaPointDto(
            pointId: existingPoint?.pointId ?? 0,
            mediaId: media.mediaId,
            thumbnailId: item.thumbnailId,
            offsetSeconds: item.offsetSeconds,
            image: item.image,
          ),
          existingPoint,
        );
    if (!mounted) return;
    showMovieDetailActionFeedback(context, result);
    setState(() => _togglingThumbnailIds.remove(item.thumbnailId));
  }

  MovieMediaItemDto? _resolveActiveMedia(
    List<MovieMediaItemDto> validMediaItems,
    MovieMediaItemDto? derivedSelected,
  ) {
    final targetId = _selectedMediaId ?? derivedSelected?.mediaId;
    if (targetId != null) {
      final matched = validMediaItems
          .where((item) => item.mediaId == targetId)
          .firstOrNull;
      if (matched != null) return matched;
    }
    return validMediaItems.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final derived = ref
        .watch(movieDetailInteractionProvider(widget.movie.movieNumber))
        .derive(widget.movie);
    final validMediaItems = derived.mediaItems
        .where((item) => item.valid)
        .toList();
    final media = _resolveActiveMedia(validMediaItems, derived.selectedMedia);
    final emptyState = Center(
      child: AppEmptyState.section(message: l10n.moviePlotSimilarEmpty),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            end: isDrawer ? 0 : context.appComponentTokens.buttonHeightMd,
          ),
          child: Text(
            l10n.movieActionFindSimilarInMedia,
            style: context.appText.subtitle,
          ),
        ),
        SizedBox(height: spacing.md),
        if (media != null) ...[
          Container(
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              borderRadius: context.appRadius.mdBorder,
            ),
            child: Row(
              children: [
                MoviePlotThumbnail(
                  maxHeight: _kReferenceThumbHeight,
                  fallbackAspectRatio: _kCardAspectRatio,
                  borderRadius: context.appRadius.smBorder,
                  url: widget.plotImage.origin,
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Text(
                    [
                      media.fileName,
                      ?media.resolution,
                      if (media.fileSizeBytes > 0)
                        formatFileSize(media.fileSizeBytes),
                    ].where((part) => part.trim().isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.captionMuted,
                  ),
                ),
              ],
            ),
          ),
          if (validMediaItems.length > 1) ...[
            SizedBox(height: spacing.sm),
            MovieDetailPillWrap(
              items: [
                for (final item in validMediaItems)
                  MovieDetailPillItem(
                    label: item.fileSizeBytes > 0
                        ? formatFileSize(item.fileSizeBytes)
                        : item.fileName,
                    isSelected: item.mediaId == media.mediaId,
                    onTap: () =>
                        setState(() => _selectedMediaId = item.mediaId),
                  ),
              ],
            ),
          ],
          SizedBox(height: spacing.md),
        ],
        Expanded(
          child: media == null
              ? emptyState
              : _buildResults(context, media, derived.points, emptyState),
        ),
      ],
    );
  }

  Widget _buildResults(
    BuildContext context,
    MovieMediaItemDto media,
    List<MovieMediaPointDto> points,
    Widget emptyState,
  ) {
    final l10n = AppLocalizations.of(context);
    final query = (mediaId: media.mediaId, imageId: widget.plotImage.id);
    final provider = _plotSimilarThumbnailsProvider(query);
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: AppInlineSpinner()),
          error: (error, _) => AppErrorState(
            title: l10n.baseActionFailed,
            message: apiErrorMessage(
              error,
              fallback: l10n.errorRetryLater,
              l10n: l10n,
            ),
            onRetry: () => ref.invalidate(provider),
            variant: AppStatePanelVariant.section,
          ),
          data: (items) =>
              items.isEmpty ? emptyState : _buildGrid(items, media, points),
        );
  }

  Widget _buildGrid(
    List<ImageSearchResultItemDto> items,
    MovieMediaItemDto media,
    List<MovieMediaPointDto> points,
  ) {
    return AppBottomDrawerScrollRegion(
      enabled: AppAdaptiveModalShellScope.maybeIsDrawer(context),
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        padding: EdgeInsets.only(bottom: context.appSpacing.md),
        child: AppAdaptiveCardGrid<ImageSearchResultItemDto>(
          items: items,
          childAspectRatio: _kCardAspectRatio,
          minColumns: 2,
          maxColumns: 4,
          itemBuilder: (context, item, _) {
            final point = points
                .where(
                  (point) =>
                      point.mediaId == media.mediaId &&
                      point.thumbnailId == item.thumbnailId,
                )
                .firstOrNull;
            return _buildCard(
              context,
              item,
              point: point,
              onPlay: media.hasPlayableUrl
                  ? () => Navigator.of(context).pop((
                      mediaId: media.mediaId,
                      offsetSeconds: item.offsetSeconds,
                    ))
                  : null,
              onToggleMark: () => _toggleMark(media, item, point),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    ImageSearchResultItemDto item, {
    required MovieMediaPointDto? point,
    required VoidCallback? onPlay,
    required VoidCallback onToggleMark,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final primary = Theme.of(context).colorScheme.primary;
    final isMarked = point != null;
    final isToggling = _togglingThumbnailIds.contains(item.thumbnailId);
    final markLabel = isMarked
        ? l10n.moviePageActionRemoveMark
        : l10n.moviePageActionAddMark;
    final timecode = formatMediaTimecode(item.offsetSeconds);
    final scoreLabel = formatAppPercent(item.score);

    return AppInteractiveSurface(
      enabled: onPlay != null,
      onTap: onPlay,
      focusRingRadius: context.appRadius.lgBorder,
      child: AppCoverCard(
        cover: MaskedImage(
          url: item.image.origin,
          fit: BoxFit.cover,
          animateReveal: false,
        ),
        hoverEnabled: onPlay != null,
        collapsedOverlay: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: spacing.xs,
              bottom: spacing.xs,
              child: IgnorePointer(
                child: AppMediaBadge.duration(seconds: item.offsetSeconds),
              ),
            ),
            Positioned(
              right: spacing.xs,
              bottom: spacing.xs,
              child: IgnorePointer(child: AppMediaBadge(label: scoreLabel)),
            ),
          ],
        ),
        infoBuilder: (context) => AppCoverHoverPanel(
          info: AppCoverHoverInfoRow(label: timecode, meta: scoreLabel),
          actions: [
            if (onPlay != null)
              AppCoverHoverActionButton(
                icon: Icons.play_arrow_rounded,
                primary: true,
                tooltip: l10n.moviePageActionPlay,
                onTap: onPlay,
              ),
          ],
        ),
        overlays: [
          Positioned(
            top: 0,
            right: 0,
            child: AppMediaBadgeToggleButton(
              isActive: isMarked,
              isUpdating: isToggling,
              activeIcon: Icons.bookmark_rounded,
              inactiveIcon: Icons.bookmark_add_outlined,
              activeColor: primary,
              tooltip: markLabel,
              onTap: onToggleMark,
            ),
          ),
        ],
      ),
    );
  }
}
