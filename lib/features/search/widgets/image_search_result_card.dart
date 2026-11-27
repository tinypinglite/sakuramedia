import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_dialog.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 图片搜索结果卡：整卡即封面，右下角常驻相似度角标，悬停显示番号与动作行。
class ImageSearchResultCard extends StatelessWidget {
  const ImageSearchResultCard({
    super.key,
    required this.item,
    this.onTap,
    this.onRequestMenu,
    this.onSearchSimilar,
    this.onSaveToLocal,
    this.onPlay,
    this.onMovieDetail,
  });

  final ImageSearchResultItemDto item;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onRequestMenu;
  final VoidCallback? onSearchSimilar;
  final VoidCallback? onSaveToLocal;
  final VoidCallback? onPlay;
  final VoidCallback? onMovieDetail;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final scoreText = formatImageSearchScore(item.score);

    final card = AppCoverCard(
      cover: MaskedImage(url: item.image.origin, fit: BoxFit.cover),
      infoBuilder: (context) => _buildHoverInfo(context, scoreText),
      overlays: [
        Positioned(
          right: spacing.sm,
          bottom: spacing.sm,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: context.appRadius.smBorder,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xs,
                ),
                child: Text(
                  scoreText,
                  style: resolveCoverOverlayTextStyle(
                    context,
                    base: context.appText.caption,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final surface = AppInteractiveSurface(
      key: Key('image-search-result-card-${item.resultImageId}'),
      onTap: onTap,
      child: card,
    );

    final requestMenu = onRequestMenu;
    return requestMenu == null
        ? surface
        : AppImageActionTrigger(onRequestMenu: requestMenu, child: surface);
  }

  Widget _buildHoverInfo(BuildContext context, String scoreText) {
    final l10n = AppLocalizations.of(context);
    final resultImageId = item.resultImageId;
    final actions = <Widget>[
      if (onPlay != null && item.mediaId > 0)
        AppCoverHoverActionButton(
          key: Key('image-search-result-card-play-$resultImageId'),
          icon: Icons.play_arrow_rounded,
          onTap: onPlay!,
          primary: true,
          tooltip: l10n.imageSearchPlay,
        ),
      if (onSearchSimilar != null)
        AppCoverHoverActionButton(
          key: Key('image-search-result-card-search-similar-$resultImageId'),
          icon: Icons.image_search_outlined,
          onTap: onSearchSimilar!,
          tooltip: l10n.imageSearchSimilarAction,
        ),
      if (onSaveToLocal != null)
        AppCoverHoverActionButton(
          key: Key('image-search-result-card-save-$resultImageId'),
          icon: Icons.download_outlined,
          onTap: onSaveToLocal!,
          tooltip: l10n.imageSearchSaveToLocal,
        ),
      if (onMovieDetail != null)
        AppCoverHoverActionButton(
          key: Key('image-search-result-card-movie-$resultImageId'),
          icon: Icons.info_outline_rounded,
          onTap: onMovieDetail!,
          tooltip: l10n.imageSearchMovieDetail,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppCoverHoverInfoRow(
          label: item.movieNumber,
          meta: l10n.imageSearchSimilarityLabel(scoreText),
        ),
        if (actions.isNotEmpty) ...[
          SizedBox(height: context.appSpacing.sm),
          AppCoverHoverActionBar(actions: actions),
        ],
      ],
    );
  }
}

/// 累计搜索结果使用的懒构建 Sliver 网格。
class ImageSearchResultSliver extends StatelessWidget {
  const ImageSearchResultSliver({
    super.key,
    required this.items,
    required this.onItemTap,
    this.onItemMenuRequested,
    this.onItemSearchSimilar,
    this.onItemSaveToLocal,
    this.onItemPlay,
    this.onItemMovieDetail,
  });

  final List<ImageSearchResultItemDto> items;
  final ValueChanged<ImageSearchResultItemDto> onItemTap;
  final void Function(ImageSearchResultItemDto item, Offset globalPosition)?
  onItemMenuRequested;
  final ValueChanged<ImageSearchResultItemDto>? onItemSearchSimilar;
  final ValueChanged<ImageSearchResultItemDto>? onItemSaveToLocal;
  final ValueChanged<ImageSearchResultItemDto>? onItemPlay;
  final ValueChanged<ImageSearchResultItemDto>? onItemMovieDetail;

  @override
  Widget build(BuildContext context) {
    return AppAdaptiveCardSliver<ImageSearchResultItemDto>(
      gridKey: const Key('desktop-image-search-result-grid'),
      items: items,
      childAspectRatio: 16 / 9,
      itemBuilder: (context, item, index) => ImageSearchResultCard(
        item: item,
        onTap: () => onItemTap(item),
        onRequestMenu: onItemMenuRequested == null
            ? null
            : (globalPosition) => onItemMenuRequested!(item, globalPosition),
        onSearchSimilar: onItemSearchSimilar == null
            ? null
            : () => onItemSearchSimilar!(item),
        onSaveToLocal: onItemSaveToLocal == null
            ? null
            : () => onItemSaveToLocal!(item),
        onPlay: onItemPlay == null ? null : () => onItemPlay!(item),
        onMovieDetail: onItemMovieDetail == null
            ? null
            : () => onItemMovieDetail!(item),
      ),
    );
  }
}

/// 图搜结果到通用媒体预览的字段映射。
class ImageSearchResultPreviewDialog extends StatelessWidget {
  const ImageSearchResultPreviewDialog({
    super.key,
    required this.item,
    this.onActorSelected,
  });

  final ImageSearchResultItemDto item;
  final ValueChanged<int>? onActorSelected;

  @override
  Widget build(BuildContext context) {
    final imageUrl = item.imageUrl;
    return MediaPreviewDialog(
      item: MediaPreviewItem(
        imageUrl: imageUrl,
        fileName: item.defaultFileName,
        mediaId: item.mediaId,
        movieNumber: item.movieNumber,
        thumbnailId: item.thumbnailId,
        offsetSeconds: item.offsetSeconds,
        scoreText: formatImageSearchScore(item.score),
      ),
      availableActions: <MediaPreviewAction>{
        if (imageUrl.isNotEmpty) MediaPreviewAction.searchSimilar,
        if (item.mediaId > 0 && item.thumbnailId > 0)
          MediaPreviewAction.addToCollection,
        if (item.mediaId > 0) MediaPreviewAction.play,
        if (item.movieNumber.isNotEmpty) MediaPreviewAction.openMovieDetail,
      },
      useInlineNavigation: true,
      onActorSelected: onActorSelected,
    );
  }
}

String formatImageSearchScore(double score) => formatAppPercent(score);
