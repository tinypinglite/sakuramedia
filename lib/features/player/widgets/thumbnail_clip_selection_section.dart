import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';
import 'package:sakuramedia/features/clips/widgets/clip_selection_status_bar.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_grid.dart';

export 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_grid.dart'
    show ThumbnailSectionState, ThumbnailGridLayout;

typedef ThumbnailSectionToolbarBuilder =
    Widget Function(BuildContext context, int columns, double width);

/// 缩略图面板的布局与间距样式配置。
@immutable
class ThumbnailSectionStyle {
  const ThumbnailSectionStyle({
    this.layout = ThumbnailGridLayout.uniform16x9,
    this.controlsAlignment = Alignment.centerLeft,
    this.spacing,
    this.gridGap,
    this.padding,
  });

  final ThumbnailGridLayout layout;
  final Alignment controlsAlignment;
  final double? spacing;
  final double? gridGap;
  final EdgeInsets? padding;
}

/// 缩略图面板的切片圈选状态与动作配置。
@immutable
class ThumbnailClipSelection {
  const ThumbnailClipSelection({
    required this.active,
    this.startIndex,
    this.endIndex,
    this.startSeconds,
    this.endSeconds,
    this.durationSeconds,
    this.canCreate = false,
    this.onToggleMode,
    this.onCreate,
    this.onClear,
  });

  final bool active;
  final int? startIndex;
  final int? endIndex;
  final int? startSeconds;
  final int? endSeconds;
  final int? durationSeconds;
  final bool canCreate;
  final VoidCallback? onToggleMode;
  final VoidCallback? onCreate;
  final VoidCallback? onClear;
}

/// 缩略图网格与圈选状态栏的公共布局。
///
/// 自动列数、回写、状态栏和网格参数只维护一份；调用方通过
/// [toolbarBuilder] 提供自己的工具条，不传时使用播放器列数/滚动锁工具条。
class ThumbnailClipSelectionSection extends StatelessWidget {
  const ThumbnailClipSelectionSection({
    super.key,
    required this.state,
    required this.onThumbnailTap,
    required this.onRetry,
    required this.onColumnsChanged,
    this.onAutoColumnsResolved,
    this.onThumbnailMenuRequested,
    this.onToggleScrollLock,
    this.clipSelection,
    this.style = const ThumbnailSectionStyle(),
    this.toolbarBuilder,
  });

  final ThumbnailSectionState state;
  final ValueChanged<int> onThumbnailTap;
  final VoidCallback onRetry;
  final ValueChanged<int> onColumnsChanged;
  final ValueChanged<int>? onAutoColumnsResolved;
  final void Function(int index, Offset globalPosition)?
  onThumbnailMenuRequested;
  final VoidCallback? onToggleScrollLock;
  final ThumbnailClipSelection? clipSelection;
  final ThumbnailSectionStyle style;
  final ThumbnailSectionToolbarBuilder? toolbarBuilder;

  @override
  Widget build(BuildContext context) {
    final clip = clipSelection;
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = style.spacing ?? context.appSpacing.xs;
        final autoColumns = resolveGridColumnCount(
          width: constraints.maxWidth,
          spacing: spacing,
          targetWidth: context.appComponentTokens.movieThumbnailTargetWidth,
        );
        final resolvedColumns = state.usesAutoColumns
            ? autoColumns
            : (state.columns ?? autoColumns);
        final onAutoColumnsResolved = this.onAutoColumnsResolved;
        if (state.usesAutoColumns &&
            state.columns != autoColumns &&
            onAutoColumnsResolved != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              onAutoColumnsResolved(autoColumns);
            }
          });
        }

        return Padding(
          padding: style.padding ?? EdgeInsets.all(context.appSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildToolbar(context, resolvedColumns, constraints.maxWidth),
              if (clip != null && clip.active) ...[
                SizedBox(height: context.appSpacing.sm),
                ClipSelectionStatusBar(
                  startSeconds: clip.startSeconds,
                  endSeconds: clip.endSeconds,
                  durationSeconds: clip.durationSeconds,
                  canCreate: clip.canCreate,
                  onCreate: clip.onCreate,
                  onClear: clip.onClear,
                ),
              ],
              SizedBox(height: style.gridGap ?? context.appSpacing.sm),
              Expanded(
                child: MovieMediaThumbnailGrid(
                  state: state,
                  columns: resolvedColumns,
                  onRetry: onRetry,
                  onThumbnailMenuRequested: onThumbnailMenuRequested,
                  clipStartIndex: clip?.startIndex,
                  clipEndIndex: clip?.endIndex,
                  layout: style.layout,
                  spacing: spacing,
                  onThumbnailTap: onThumbnailTap,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildToolbar(BuildContext context, int columns, double width) {
    final toolbarBuilder = this.toolbarBuilder;
    if (toolbarBuilder != null) {
      return toolbarBuilder(context, columns, width);
    }

    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final clip = clipSelection;
    return Align(
      alignment: style.controlsAlignment,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final count in const <int>[2, 3, 4, 5]) ...[
              if (count != 2) SizedBox(width: spacing.xs),
              AppTextButton(
                label: '$count',
                size: AppTextButtonSize.xSmall,
                isSelected: columns == count,
                onPressed: () => onColumnsChanged(count),
              ),
            ],
            SizedBox(width: spacing.sm),
            if (onToggleScrollLock != null)
              AppIconButton(
                tooltip: state.isScrollLocked
                    ? l10n.widgetMediaScrollLockEnabled
                    : l10n.widgetMediaScrollLockDisabled,
                isSelected: state.isScrollLocked,
                selectedIconColor: Theme.of(context).colorScheme.primary,
                onPressed: onToggleScrollLock,
                icon: Icon(
                  state.isScrollLocked
                      ? Icons.lock_rounded
                      : Icons.lock_open_rounded,
                  size: context.appComponentTokens.iconSizeSm,
                ),
              ),
            if (clip?.onToggleMode != null) ...[
              SizedBox(width: spacing.sm),
              AppIconButton(
                tooltip: clip!.active
                    ? l10n.widgetMediaClipSelectionExit
                    : l10n.widgetMediaClipSelectionEnter,
                isSelected: clip.active,
                selectedIconColor: Theme.of(context).colorScheme.primary,
                onPressed: clip.onToggleMode,
                icon: Icon(
                  Icons.content_cut_rounded,
                  size: context.appComponentTokens.iconSizeSm,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
