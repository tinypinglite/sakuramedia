import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum _MemberMenuAction { openSource, remove, delete }

/// 合集「成员」（切片 / 视频 / 时刻）在详情页的共享网格卡：
/// 桌面悬停披露标题与动作按钮，右键/长按弹出上下文菜单（[onRemove] 为空或处于
/// 多选模式时禁用上下文菜单）。
class CollectionMemberCard extends StatelessWidget {
  const CollectionMemberCard({
    super.key,
    required this.coverUrl,
    required this.coverAspectRatio,
    required this.title,
    required this.onTap,
    required this.menuKey,
    this.onRemove,
    this.onDelete,
    this.deleteLabel,
    this.onPlay,
    this.playButtonKey,
    this.subtitle,
    this.onOpenSource,
    this.openSourceLabel,
    this.onThumbnails,
    this.onAddToCollection,
    this.openSourceButtonKey,
    this.thumbnailsButtonKey,
    this.addToCollectionButtonKey,
    this.removeButtonKey,
    this.deleteButtonKey,
    this.coverFit = BoxFit.cover,
    this.selectionMode = false,
    this.isSelected = false,
    this.expandToParent = false,
    this.onLongPress,
  });

  final String? coverUrl;
  final double coverAspectRatio;
  final String title;
  final VoidCallback onTap;
  final Key menuKey;
  final VoidCallback? onRemove;
  final VoidCallback? onDelete;
  final String? deleteLabel;
  final VoidCallback? onPlay;
  final Key? playButtonKey;
  final String? subtitle;
  final VoidCallback? onOpenSource;
  final String? openSourceLabel;
  final VoidCallback? onThumbnails;
  final VoidCallback? onAddToCollection;
  final Key? openSourceButtonKey;
  final Key? thumbnailsButtonKey;
  final Key? addToCollectionButtonKey;
  final Key? removeButtonKey;
  final Key? deleteButtonKey;
  final BoxFit coverFit;
  final bool selectionMode;
  final bool isSelected;

  /// 瀑布流场景下父布局已按真实比例分配高度，传 `true` 避免再包 AspectRatio 冲突。
  final bool expandToParent;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final card = AppInteractiveSurface(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AppCoverCard(
        coverAspectRatio: expandToParent ? null : coverAspectRatio,
        hoverEnabled: !selectionMode,
        selectionMode: selectionMode,
        isSelected: isSelected,
        cover: _buildCover(context),
        infoBuilder: _buildHoverInfo,
      ),
    );

    if (selectionMode || onRemove == null) {
      return card;
    }
    return AppContextMenuTrigger(
      key: menuKey,
      onRequestMenu: (position) => _showContextMenu(context, position),
      child: card,
    );
  }

  Future<void> _showContextMenu(
    BuildContext context,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MemberMenuAction>(
      context: context,
      globalPosition: globalPosition,
      items: [
        if (onOpenSource != null && openSourceLabel != null)
          AppMenuItem(
            value: _MemberMenuAction.openSource,
            label: openSourceLabel!,
          ),
        // 无「删除本体」时「移出合集」用 error 强调色；并列时让破坏性删除独占红色。
        AppMenuItem(
          value: _MemberMenuAction.remove,
          label: l10n.widgetCollectionMemberRemoveFromCollection,
          tone: onDelete == null ? AppTextTone.error : AppTextTone.primary,
          showDividerBefore: true,
        ),
        if (onDelete != null)
          AppMenuItem(
            value: _MemberMenuAction.delete,
            label: deleteLabel ?? l10n.widgetCollectionMemberDeleteVideo,
            tone: AppTextTone.error,
          ),
      ],
    );
    switch (action) {
      case _MemberMenuAction.openSource:
        onOpenSource?.call();
      case _MemberMenuAction.remove:
        onRemove?.call();
      case _MemberMenuAction.delete:
        onDelete?.call();
      case null:
        break;
    }
  }

  Widget _buildCover(BuildContext context) {
    final url = coverUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return MaskedImage(url: url, fit: coverFit);
    }
    return ColoredBox(color: context.appColors.surfaceMuted);
  }

  Widget _buildHoverInfo(BuildContext context) {
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(label: title, meta: subtitle?.trim()),
      actions: _buildHoverActions(context),
    );
  }

  List<Widget> _buildHoverActions(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return <Widget>[
      if (onPlay != null)
        AppCoverHoverActionButton(
          key: playButtonKey,
          icon: Icons.play_arrow_rounded,
          onTap: onPlay,
          primary: true,
          tooltip: l10n.widgetCollectionMemberPlay,
        ),
      if (onOpenSource != null)
        AppCoverHoverActionButton(
          key: openSourceButtonKey,
          icon: Icons.movie_outlined,
          onTap: onOpenSource,
          tooltip: openSourceLabel ?? l10n.widgetCollectionMemberOpenMovie,
        ),
      if (onThumbnails != null)
        AppCoverHoverActionButton(
          key: thumbnailsButtonKey,
          icon: Icons.photo_library_outlined,
          onTap: onThumbnails,
          tooltip: l10n.widgetCollectionMemberThumbnails,
        ),
      if (onAddToCollection != null)
        AppCoverHoverActionButton(
          key: addToCollectionButtonKey,
          icon: Icons.playlist_add_rounded,
          onTap: onAddToCollection,
          tooltip: l10n.widgetCollectionMemberAddToCollection,
        ),
      if (onRemove != null)
        AppCoverHoverActionButton(
          key: removeButtonKey,
          icon: Icons.playlist_remove_rounded,
          onTap: onRemove,
          tooltip: l10n.widgetCollectionMemberRemoveFromCollection,
        ),
      if (onDelete != null)
        AppCoverHoverActionButton(
          key: deleteButtonKey,
          icon: Icons.delete_outline_rounded,
          onTap: onDelete,
          tooltip: deleteLabel ?? l10n.widgetCollectionMemberDeleteVideo,
        ),
    ];
  }
}
