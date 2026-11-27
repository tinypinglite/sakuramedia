import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/features/videos/widgets/video_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';

/// PornBox 视频瀑布流：双端共用网格、空态、错误态和封面比例计算。
class VideoOverviewGridSliver extends StatelessWidget {
  const VideoOverviewGridSliver({
    super.key,
    required this.gridKey,
    required this.videos,
    required this.isLoading,
    this.errorMessage,
    this.onErrorRetry,
    this.emptyMessage,
    this.placeholderCount = 8,
    this.onVideoTap,
    this.onVideoLongPress,
    this.onVideoPlay,
    this.onVideoThumbnails,
    this.onVideoAddToCollection,
    this.onVideoDelete,
    this.selectionMode = false,
    this.selectedIds = const <int>{},
    this.onVideoToggleSelect,
  });

  final Key gridKey;
  final List<VideoItemListItemDto> videos;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final String? emptyMessage;
  final int placeholderCount;
  final ValueChanged<VideoItemListItemDto>? onVideoTap;
  final ValueChanged<VideoItemListItemDto>? onVideoLongPress;
  final ValueChanged<VideoItemListItemDto>? onVideoPlay;
  final ValueChanged<VideoItemListItemDto>? onVideoThumbnails;
  final ValueChanged<VideoItemListItemDto>? onVideoAddToCollection;
  final ValueChanged<VideoItemListItemDto>? onVideoDelete;
  final bool selectionMode;
  final Set<int> selectedIds;
  final ValueChanged<VideoItemListItemDto>? onVideoToggleSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = isLoading
        ? videoSummaryPlaceholders(count: placeholderCount)
        : videos;
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: AppAdaptiveCardSliver<VideoItemListItemDto>(
        gridKey: gridKey,
        items: items,
        errorMessage: errorMessage,
        onErrorRetry: onErrorRetry,
        emptyMessage: emptyMessage ?? l10n.videoEmptyList,
        layout: AppAdaptiveCardGridLayout.masonry,
        tileAspect: (index) => items[index].coverAspectRatio,
        itemBuilder: (context, video, index) => VideoSummaryCard(
          video: video,
          onTap: selectionMode || onVideoTap == null
              ? null
              : () => onVideoTap!(video),
          onLongPress: selectionMode || onVideoLongPress == null
              ? null
              : () => onVideoLongPress!(video),
          onPlay: onVideoPlay == null ? null : () => onVideoPlay!(video),
          onThumbnails: onVideoThumbnails == null
              ? null
              : () => onVideoThumbnails!(video),
          onAddToCollection: onVideoAddToCollection == null
              ? null
              : () => onVideoAddToCollection!(video),
          onDelete: onVideoDelete == null ? null : () => onVideoDelete!(video),
          selectionMode: selectionMode,
          isSelected: selectedIds.contains(video.id),
          onSelectedChanged: onVideoToggleSelect == null
              ? null
              : (_) => onVideoToggleSelect!(video),
        ),
      ),
    );
  }
}
