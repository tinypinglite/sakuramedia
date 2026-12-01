import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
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

    final coverUrl = video.coverImage?.origin;
    return AppInteractiveSurface(
      onTap: handleTap,
      onLongPress: onLongPress,
      child: AppCoverCard(
        hoverEnabled: !selectionMode,
        selectionMode: selectionMode,
        isSelected: isSelected,
        cover: coverUrl != null && coverUrl.isNotEmpty
            ? MaskedImage(url: coverUrl, fit: BoxFit.cover)
            : ColoredBox(color: context.appColors.surfaceMuted),
        infoBuilder: _buildHoverInfo,
      ),
    );
  }

  Widget _buildHoverInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(
        label: video.displayTitle(l10n),
        meta: _metaLine(),
      ),
      actions: [
        if (onPlay != null && video.canPlay)
          AppCoverHoverActionButton(
            icon: Icons.play_arrow_rounded,
            onTap: onPlay,
            primary: true,
            tooltip: l10n.videoPlay,
          ),
        if (onThumbnails != null)
          AppCoverHoverActionButton(
            icon: Icons.photo_library_outlined,
            onTap: onThumbnails,
            tooltip: l10n.videoThumbnails,
          ),
        if (onAddToCollection != null)
          AppCoverHoverActionButton(
            icon: Icons.playlist_add_rounded,
            onTap: onAddToCollection,
            tooltip: l10n.videoAddToCollection,
          ),
        if (onDelete != null)
          AppCoverHoverActionButton(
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
