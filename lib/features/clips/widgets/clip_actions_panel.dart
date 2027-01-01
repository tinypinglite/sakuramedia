import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/media/widgets/media_action_preview_header.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_action_grid.dart';

/// 切片操作面板：封面预览 + 标题/元信息 + 横向操作格。
///
/// 移动端长按切片卡后从底部弹出（也可按 variant 以居中弹窗展示）；
/// 封面 / 番号 / 时长 / 大小本地都有，无需额外请求。
/// 动作按调用方传入的回调动态展示。
class ClipActionsPanel extends StatelessWidget {
  const ClipActionsPanel({
    super.key,
    required this.clip,
    required this.onPlay,
    this.onOpenMovie,
    this.onAddToCollection,
    this.onRename,
    this.onEnterSelection,
    this.onDelete,
    this.onRemoveFromCollection,
  });

  final MediaClipDto clip;
  final VoidCallback onPlay;
  final VoidCallback? onOpenMovie;
  final VoidCallback? onAddToCollection;
  final VoidCallback? onRename;
  final VoidCallback? onEnterSelection;
  final VoidCallback? onDelete;
  final VoidCallback? onRemoveFromCollection;

  // 先关闭弹层再执行动作，避免弹层叠弹层。
  void _run(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaActionPreviewHeader(
            coverUrl: clip.coverImage?.origin,
            coverFit: BoxFit.cover,
            durationSeconds: clip.durationSeconds,
            onPlay: () => _run(context, onPlay),
            title: clip.displayTitle(l10n),
            subtitle: clip.metaLine(l10n),
          ),
          SizedBox(height: spacing.lg),
          MediaPreviewActionGrid(
            layout: isDrawer
                ? MediaPreviewActionGridLayout.wrap
                : MediaPreviewActionGridLayout.horizontalScroll,
            spacing: isDrawer ? spacing.sm : spacing.xs,
            tileWidth: isDrawer ? 76 : 64,
            actions: <MediaPreviewActionItem>[
              MediaPreviewActionItem(
                label: l10n.widgetClipActionPlay,
                icon: Icons.play_circle_outline_rounded,
                onTap: () => _run(context, onPlay),
              ),
              if (onOpenMovie != null)
                MediaPreviewActionItem(
                  label: l10n.widgetClipActionMovie,
                  icon: Icons.movie_outlined,
                  onTap: () => _run(context, onOpenMovie!),
                ),
              if (clip.movieNumber?.trim() case final movieNumber?
                  when movieNumber.isNotEmpty)
                MediaPreviewActionItem(
                  label: l10n.commonCopyMovieNumber,
                  icon: Icons.copy_rounded,
                  onTap: () => _run(
                    context,
                    () => copyMovieNumber(context, movieNumber),
                  ),
                ),
              if (onAddToCollection != null)
                MediaPreviewActionItem(
                  label: l10n.widgetClipActionAddToCollection,
                  icon: Icons.playlist_add_rounded,
                  onTap: () => _run(context, onAddToCollection!),
                ),
              if (onRename != null)
                MediaPreviewActionItem(
                  label: l10n.widgetClipActionRename,
                  icon: Icons.edit_outlined,
                  onTap: () => _run(context, onRename!),
                ),
              if (onRemoveFromCollection != null)
                MediaPreviewActionItem(
                  label: l10n.widgetClipActionRemoveFromCollection,
                  icon: Icons.playlist_remove_rounded,
                  onTap: () => _run(context, onRemoveFromCollection!),
                ),
              if (onEnterSelection != null)
                MediaPreviewActionItem(
                  label: l10n.baseSelect,
                  icon: Icons.check_circle_outline,
                  onTap: () => _run(context, onEnterSelection!),
                ),
              if (onDelete != null)
                MediaPreviewActionItem(
                  label: l10n.commonDelete,
                  icon: Icons.delete_outline_rounded,
                  onTap: () => _run(context, onDelete!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 切片操作弹层：按 [variant] 走底部抽屉 / 居中弹窗 / 平台自适应。
Future<void> showClipActions(
  BuildContext context, {
  required MediaClipDto clip,
  required VoidCallback onPlay,
  VoidCallback? onOpenMovie,
  VoidCallback? onAddToCollection,
  VoidCallback? onRename,
  VoidCallback? onEnterSelection,
  VoidCallback? onDelete,
  VoidCallback? onRemoveFromCollection,
  AppAdaptiveModalVariant variant = AppAdaptiveModalVariant.auto,
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    variant: variant,
    dialogKey: const Key('clip-actions-dialog'),
    drawerKey: const Key('mobile-clip-actions-sheet'),
    desktopWidth: context.appComponentTokens.playlistDialogWidth,
    mobileMaxHeightFactor: 0.8,
    builder: (_) => ClipActionsPanel(
      clip: clip,
      onPlay: onPlay,
      onOpenMovie: onOpenMovie,
      onAddToCollection: onAddToCollection,
      onRename: onRename,
      onEnterSelection: onEnterSelection,
      onDelete: onDelete,
      onRemoveFromCollection: onRemoveFromCollection,
    ),
  );
}
