import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

/// 合集成员卡的悬停动作与可选上下文菜单项。
class CollectionMemberAction {
  const CollectionMemberAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.primary = false,
    this.menuLabel,
    this.destructive = false,
    this.showMenuDividerBefore = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool primary;
  final String? menuLabel;
  final bool destructive;
  final bool showMenuDividerBefore;
}

/// 合集「成员」（切片 / 视频 / 时刻）在详情页的共享网格卡：
/// 桌面悬停披露标题与动作按钮，右键弹出上下文菜单（无菜单项、已有长按回调
/// 或处于多选模式时禁用上下文菜单）。
class CollectionMemberCard extends StatelessWidget {
  const CollectionMemberCard({
    super.key,
    required this.coverUrl,
    this.coverAspectRatio = 16 / 9,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.selectionMode = false,
    this.isSelected = false,
    this.actions = const <CollectionMemberAction>[],
  });

  final String? coverUrl;

  /// 为 `null` 时填满父容器约束（用于瀑布流等外部已定高场景）。
  final double? coverAspectRatio;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selectionMode;
  final bool isSelected;
  final List<CollectionMemberAction> actions;

  @override
  Widget build(BuildContext context) {
    final card = AppInteractiveSurface(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AppCoverCard(
        coverAspectRatio: coverAspectRatio,
        hoverEnabled: !selectionMode,
        selectionMode: selectionMode,
        isSelected: isSelected,
        cover: _buildCover(context),
        infoBuilder: _buildHoverInfo,
      ),
    );

    final menuActions = actions.where((a) => a.menuLabel != null).toList();
    if (selectionMode || onLongPress != null || menuActions.isEmpty) {
      return card;
    }
    return AppContextMenuTrigger(
      onRequestMenu: (position) =>
          _showContextMenu(context, position, menuActions),
      child: card,
    );
  }

  Future<void> _showContextMenu(
    BuildContext context,
    Offset globalPosition,
    List<CollectionMemberAction> menuActions,
  ) async {
    final selected = await showAppActionMenu<VoidCallback>(
      context: context,
      globalPosition: globalPosition,
      items: [
        for (final action in menuActions)
          AppMenuItem<VoidCallback>(
            value: action.onTap,
            label: action.menuLabel!,
            tone: action.destructive ? AppTextTone.error : AppTextTone.primary,
            showDividerBefore: action.showMenuDividerBefore,
          ),
      ],
    );
    selected?.call();
  }

  Widget _buildCover(BuildContext context) {
    final url = coverUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return MaskedImage(url: url, fit: BoxFit.cover);
    }
    return ColoredBox(color: context.appColors.surfaceMuted);
  }

  Widget _buildHoverInfo(BuildContext context) {
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(label: title, meta: subtitle?.trim()),
      actions: [
        for (final action in actions)
          AppCoverHoverActionButton(
            icon: action.icon,
            onTap: action.onTap,
            primary: action.primary,
            tooltip: action.tooltip,
          ),
      ],
    );
  }
}
