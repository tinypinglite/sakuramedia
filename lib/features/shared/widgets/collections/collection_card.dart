import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

/// 合集封面卡：16:9 封面 + 封面内信息条（名称 + 计数），「编辑 / 删除」走右键 /
/// 长按菜单；[onEdit] 与 [onDelete] 均为 `null` 时不接上下文菜单。
class CollectionCard extends StatelessWidget {
  const CollectionCard({
    super.key,
    required this.tapKey,
    required this.menuKey,
    required this.title,
    required this.count,
    required this.countIcon,
    required this.coverUrl,
    required this.coverFit,
    required this.placeholderIcon,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.coverBackdrop = false,
  });

  final Key tapKey;
  final Key menuKey;
  final String title;
  final int count;
  final IconData countIcon;
  final String? coverUrl;
  final BoxFit coverFit;
  final IconData placeholderIcon;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// contain 封面两侧是否铺一层同图暗底，避免竖图在 16:9 框里露出两块空色。
  final bool coverBackdrop;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final cover = coverUrl;

    final card = AppInteractiveSurface(
      key: tapKey,
      onTap: onTap,
      child: AppCoverCard(
        coverAspectRatio: 16 / 9,
        cover: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: colors.surfaceMuted),
            if (cover != null && cover.isNotEmpty) ...[
              if (coverBackdrop && coverFit != BoxFit.cover) ...[
                Opacity(
                  opacity: 0.42,
                  child: MaskedImage(url: cover, fit: BoxFit.cover),
                ),
                ColoredBox(
                  color: colors.mediaOverlayStrong.withValues(alpha: 0.22),
                ),
              ],
              MaskedImage(url: cover, fit: coverFit),
            ] else
              Center(
                child: Icon(
                  placeholderIcon,
                  color: colors.borderStrong,
                  size: context.appComponentTokens.iconSizeLg,
                ),
              ),
          ],
        ),
        overlays: <Widget>[
          Positioned(
            left: spacing.xs,
            right: spacing.xs,
            bottom: spacing.xs,
            child: _buildInfoBar(context),
          ),
        ],
      ),
    );

    if (onEdit == null && onDelete == null) {
      return card;
    }
    return AppContextMenuTrigger(
      key: menuKey,
      onRequestMenu: (position) => _showContextMenu(context, position),
      child: card,
    );
  }

  Widget _buildInfoBar(BuildContext context) {
    final spacing = context.appSpacing;
    final onMedia = context.appTextPalette.onMedia;
    final padding = EdgeInsets.symmetric(
      horizontal: spacing.sm,
      vertical: spacing.xs,
    );
    final content = Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: onMedia,
            ),
          ),
        ),
        SizedBox(width: spacing.sm),
        Icon(
          countIcon,
          color: onMedia,
          size: context.appComponentTokens.iconSize3xs,
        ),
        SizedBox(width: spacing.xs),
        Text(
          formatAppCount(count),
          style: context.appText.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: onMedia,
          ),
        ),
      ],
    );
    if (MediaQuery.maybeHighContrastOf(context) ?? false) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: context.appColors.mediaOverlayStrong.withValues(alpha: 0.86),
          borderRadius: context.appRadius.mdBorder,
        ),
        child: Padding(padding: padding, child: content),
      );
    }
    return AppSurface(
      borderRadius: context.appRadius.mdBorder,
      padding: padding,
      role: AppSurfaceRole.mediaOverlay,
      child: content,
    );
  }

  Future<void> _showContextMenu(
    BuildContext context,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_CollectionMenuAction>(
      context: context,
      globalPosition: globalPosition,
      items: [
        if (onEdit != null)
          AppMenuItem(
            value: _CollectionMenuAction.edit,
            label: l10n.commonEdit,
          ),
        if (onDelete != null)
          AppMenuItem(
            value: _CollectionMenuAction.delete,
            label: l10n.commonDelete,
            tone: AppTextTone.error,
            showDividerBefore: true,
          ),
      ],
    );
    switch (action) {
      case _CollectionMenuAction.edit:
        onEdit?.call();
      case _CollectionMenuAction.delete:
        onDelete?.call();
      case null:
        break;
    }
  }
}

enum _CollectionMenuAction { edit, delete }
