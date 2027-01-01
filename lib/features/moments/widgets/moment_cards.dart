import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_scroll_rail.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum _MomentCardAction {
  play,
  openMovie,
  copyMovieNumber,
  addToCollection,
  delete,
}

/// 时刻卡：整卡即封面，收起态不铺任何文字；桌面端指针悬停时底部渐显单行
/// 「番号 / 视频号 + 内容类型 · 时刻位置」与动作行，并在未传 [onLongPress] 时
/// 挂载右键菜单。
///
/// 触摸端没有 hover（移动端靠点击预览、长按打开操作抽屉），触屏停在收起态。
class MomentCard extends StatelessWidget {
  const MomentCard({
    super.key,
    required this.item,
    this.onTap,
    this.onPlay,
    this.onOpenMovie,
    this.onAddToCollection,
    this.onDelete,
    this.selectionMode = false,
    this.isSelected = false,
    this.onSelectedChanged,
    this.onLongPress,
  });

  final MomentListItem item;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;
  final VoidCallback? onOpenMovie;
  final VoidCallback? onAddToCollection;
  final VoidCallback? onDelete;
  final bool selectionMode;
  final bool isSelected;
  final ValueChanged<bool>? onSelectedChanged;
  final VoidCallback? onLongPress;

  bool get _hasMenu =>
      (onPlay != null && item.mediaId > 0) ||
      onOpenMovie != null ||
      onAddToCollection != null ||
      onDelete != null;

  @override
  Widget build(BuildContext context) {
    final handleTap = selectionMode
        ? onSelectedChanged == null
              ? null
              : () => onSelectedChanged!(!isSelected)
        : onTap;
    final card = AppInteractiveSurface(
      onTap: handleTap,
      onLongPress: onLongPress,
      child: AppCoverCard(
        hoverEnabled: !selectionMode,
        selectionMode: selectionMode,
        isSelected: isSelected,
        cover: MaskedImage(url: item.image?.origin ?? '', fit: BoxFit.cover),
        infoBuilder: _buildHoverInfo,
      ),
    );
    if (selectionMode || onLongPress != null || !_hasMenu) {
      return card;
    }
    return AppContextMenuTrigger(
      onRequestMenu: (position) => _showContextMenu(context, position),
      child: card,
    );
  }

  Future<void> _showContextMenu(
    BuildContext context,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MomentCardAction>(
      context: context,
      globalPosition: globalPosition,
      items: <AppMenuItem<_MomentCardAction>>[
        if (onPlay != null && item.mediaId > 0)
          AppMenuItem(
            value: _MomentCardAction.play,
            label: l10n.widgetMomentActionPlay,
          ),
        if (onOpenMovie != null)
          AppMenuItem(
            value: _MomentCardAction.openMovie,
            label: l10n.widgetMomentActionMovie,
          ),
        if (item.hasSourceMovie)
          AppMenuItem(
            value: _MomentCardAction.copyMovieNumber,
            label: l10n.commonCopyMovieNumber,
          ),
        if (onAddToCollection != null)
          AppMenuItem(
            value: _MomentCardAction.addToCollection,
            label: l10n.widgetMomentActionAddToCollection,
          ),
        if (onDelete != null)
          AppMenuItem(
            value: _MomentCardAction.delete,
            label: l10n.widgetMomentActionDelete,
            tone: AppTextTone.error,
            showDividerBefore: true,
          ),
      ],
    );
    switch (action) {
      case _MomentCardAction.play:
        onPlay?.call();
      case _MomentCardAction.openMovie:
        onOpenMovie?.call();
      case _MomentCardAction.copyMovieNumber:
        if (context.mounted && item.hasSourceMovie) {
          await copyMovieNumber(context, item.movieNumber!);
        }
      case _MomentCardAction.addToCollection:
        onAddToCollection?.call();
      case _MomentCardAction.delete:
        onDelete?.call();
      case null:
        break;
    }
  }

  Widget _buildHoverInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 与时刻预览的播放入口对齐：来源媒体已删除（mediaId <= 0）时不提供播放。
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(
        label: item.localizedDisplayLabel(l10n),
        meta: item.localizedHoverMeta(l10n),
      ),
      actions: [
        if (onPlay != null && item.mediaId > 0)
          AppCoverHoverActionButton(
            icon: Icons.play_arrow_rounded,
            onTap: onPlay,
            primary: true,
            tooltip: l10n.widgetMomentActionPlay,
          ),
        if (onOpenMovie != null)
          AppCoverHoverActionButton(
            icon: Icons.movie_outlined,
            onTap: onOpenMovie,
            tooltip: l10n.widgetMomentActionMovie,
          ),
        if (item.hasSourceMovie)
          AppCoverHoverActionButton(
            icon: Icons.copy_rounded,
            onTap: () => copyMovieNumber(context, item.movieNumber!),
            tooltip: l10n.commonCopyMovieNumber,
          ),
        if (onAddToCollection != null)
          AppCoverHoverActionButton(
            icon: Icons.playlist_add_rounded,
            onTap: onAddToCollection,
            tooltip: l10n.widgetMomentActionAddToCollection,
          ),
        if (onDelete != null)
          AppCoverHoverActionButton(
            icon: Icons.delete_outline_rounded,
            onTap: onDelete,
            tooltip: l10n.widgetMomentActionDelete,
          ),
      ],
    );
  }
}

/// 累计分页时刻列表使用的 Sliver 网格。
class MomentSliver extends StatelessWidget {
  const MomentSliver({
    super.key,
    required this.items,
    required this.onItemTap,
    this.onItemPlay,
    this.onItemOpenMovie,
    this.onItemAddToCollection,
    this.onItemDelete,
    this.selectionMode = false,
    this.isSelected,
    this.onSelectedChanged,
    this.onLongPress,
  });

  final List<MomentListItem> items;
  final ValueChanged<MomentListItem> onItemTap;
  final ValueChanged<MomentListItem>? onItemPlay;
  final ValueChanged<MomentListItem>? onItemOpenMovie;
  final ValueChanged<MomentListItem>? onItemAddToCollection;
  final ValueChanged<MomentListItem>? onItemDelete;
  final bool selectionMode;
  final bool Function(MomentListItem item)? isSelected;
  final ValueChanged<MomentListItem>? onSelectedChanged;
  final ValueChanged<MomentListItem>? onLongPress;

  @override
  Widget build(BuildContext context) {
    return AppAdaptiveCardSliver<MomentListItem>(
      items: items,
      childAspectRatio: 16 / 9,
      itemBuilder: (context, item, _) => MomentCard(
        key: ValueKey<int>(item.pointId),
        item: item,
        onTap: () => onItemTap(item),
        onPlay: onItemPlay == null ? null : () => onItemPlay!(item),
        onOpenMovie: onItemOpenMovie == null
            ? null
            : () => onItemOpenMovie!(item),
        onAddToCollection: onItemAddToCollection == null
            ? null
            : () => onItemAddToCollection!(item),
        onDelete: onItemDelete == null ? null : () => onItemDelete!(item),
        selectionMode: selectionMode,
        isSelected: isSelected?.call(item) ?? false,
        onSelectedChanged: onSelectedChanged == null
            ? null
            : (_) => onSelectedChanged!(item),
        onLongPress: onLongPress == null ? null : () => onLongPress!(item),
      ),
    );
  }
}

/// 时刻的横向 rail 版本：发现预览区专用，16:9 卡片。
///
/// 空态 / 错误态由调用方自行处理。
class MomentRail extends StatelessWidget {
  const MomentRail({
    super.key,
    required this.items,
    required this.onItemTap,
    this.onItemPlay,
    this.onItemOpenMovie,
    this.onItemAddToCollection,
    this.onItemLongPress,
  });

  final List<MomentListItem> items;
  final ValueChanged<MomentListItem> onItemTap;
  final ValueChanged<MomentListItem>? onItemPlay;
  final ValueChanged<MomentListItem>? onItemOpenMovie;
  final ValueChanged<MomentListItem>? onItemAddToCollection;
  final ValueChanged<MomentListItem>? onItemLongPress;

  static const double _mobileCardWidth = 200;
  static const double _desktopCardWidth = 240;
  static const double _cardAspectRatio = 16 / 9;

  @override
  Widget build(BuildContext context) {
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final cardWidth = isMobile ? _mobileCardWidth : _desktopCardWidth;
    return AppScrollRail(
      height: cardWidth / _cardAspectRatio,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return SizedBox(
          width: cardWidth,
          child: MomentCard(
            key: ValueKey<int>(item.pointId),
            item: item,
            onTap: () => onItemTap(item),
            onPlay: onItemPlay == null ? null : () => onItemPlay!(item),
            onOpenMovie: onItemOpenMovie == null
                ? null
                : () => onItemOpenMovie!(item),
            onAddToCollection: onItemAddToCollection == null
                ? null
                : () => onItemAddToCollection!(item),
            onLongPress: onItemLongPress == null
                ? null
                : () => onItemLongPress!(item),
          ),
        );
      },
    );
  }
}
