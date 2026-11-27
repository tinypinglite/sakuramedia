import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 非 JAV 视频列表卡片：整卡即封面，桌面悬停展开标题与动作，移动端点击弹操作抽屉。
class VideoSummaryCard extends StatelessWidget {
  const VideoSummaryCard({
    super.key,
    required this.video,
    this.onTap,
    this.onLongPress,
    this.onPlay,
    this.onThumbnails,
    this.onAddToCollection,
    this.onDelete,
    this.selectionMode = false,
    this.isSelected = false,
    this.onSelectedChanged,
  });

  final VideoItemListItemDto video;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onPlay;
  final VoidCallback? onThumbnails;
  final VoidCallback? onAddToCollection;
  final VoidCallback? onDelete;
  final bool selectionMode;
  final bool isSelected;
  final ValueChanged<bool>? onSelectedChanged;

  @override
  Widget build(BuildContext context) {
    final handleTap = selectionMode
        ? (onSelectedChanged == null
              ? null
              : () => onSelectedChanged!(!isSelected))
        : onTap;

    return KeyedSubtree(
      key: Key('video-summary-card-${video.id}'),
      child: AppInteractiveSurface(
        key: selectionMode
            ? Key('video-summary-card-select-${video.id}')
            : Key('video-summary-card-tap-${video.id}'),
        onTap: handleTap,
        onLongPress: onLongPress,
        child: AppCoverCard(
          hoverEnabled: !selectionMode,
          selectionMode: selectionMode,
          isSelected: isSelected,
          cover: _VideoCover(videoId: video.id, coverImage: video.coverImage),
          infoBuilder: _buildHoverInfo,
        ),
      ),
    );
  }

  Widget _buildHoverInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCoverHoverPanel(
      key: Key('video-summary-card-info-${video.id}'),
      info: AppCoverHoverInfoRow(
        label: video.displayTitle(l10n),
        meta: _metaLine(),
      ),
      actions: [
        if (onPlay != null && video.canPlay)
          AppCoverHoverActionButton(
            key: Key('video-summary-card-play-${video.id}'),
            icon: Icons.play_arrow_rounded,
            onTap: onPlay,
            primary: true,
            tooltip: l10n.videoPlay,
          ),
        if (onThumbnails != null)
          AppCoverHoverActionButton(
            key: Key('video-summary-card-thumbnails-${video.id}'),
            icon: Icons.photo_library_outlined,
            onTap: onThumbnails,
            tooltip: l10n.videoThumbnails,
          ),
        if (onAddToCollection != null)
          AppCoverHoverActionButton(
            key: Key('video-summary-card-add-collection-${video.id}'),
            icon: Icons.playlist_add_rounded,
            onTap: onAddToCollection,
            tooltip: l10n.videoAddToCollection,
          ),
        if (onDelete != null)
          AppCoverHoverActionButton(
            key: Key('video-summary-card-delete-${video.id}'),
            icon: Icons.delete_outline_rounded,
            onTap: onDelete,
            tooltip: l10n.commonDelete,
          ),
      ],
    );
  }

  String? _metaLine() {
    final parts = <String>[
      if (video.durationSeconds > 0) formatMediaTimecode(video.durationSeconds),
      if (video.fileSizeBytes > 0) formatFileSize(video.fileSizeBytes),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class _VideoCover extends StatelessWidget {
  const _VideoCover({required this.videoId, required this.coverImage});

  final int videoId;
  final MovieImageDto? coverImage;

  @override
  Widget build(BuildContext context) {
    final coverUrl = coverImage?.origin.trim();
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return MaskedImage(url: coverUrl, fit: BoxFit.cover);
    }
    return ColoredBox(
      key: Key('video-summary-card-placeholder-$videoId'),
      color: context.appColors.surfaceMuted,
    );
  }
}
