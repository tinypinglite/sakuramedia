import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';
import 'package:sakuramedia/features/clips/widgets/clip_selection_status_bar.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_grid.dart';

typedef ThumbnailSectionToolbarBuilder =
    Widget Function(BuildContext context, int columns, double width);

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
    required this.thumbnails,
    required this.isLoading,
    required this.errorMessage,
    required this.columns,
    required this.usesAutoColumns,
    this.onAutoColumnsResolved,
    required this.activeIndex,
    this.isScrollLocked = false,
    required this.onThumbnailTap,
    required this.onRetry,
    this.onThumbnailMenuRequested,
    required this.onColumnsChanged,
    this.onToggleScrollLock,
    this.controlsAlignment = Alignment.centerLeft,
    this.clipSelection,
    this.keyPrefix = 'movie-player',
    this.layout = ThumbnailGridLayout.uniform16x9,
    this.spacing,
    this.gridGap,
    this.padding,
    this.toolbarBuilder,
  });

  final List<MovieMediaThumbnailDto> thumbnails;
  final bool isLoading;
  final String? errorMessage;
  final int? columns;
  final int? activeIndex;
  final bool isScrollLocked;
  final bool usesAutoColumns;
  final ValueChanged<int>? onAutoColumnsResolved;
  final ValueChanged<int> onThumbnailTap;
  final VoidCallback onRetry;
  final void Function(int index, Offset globalPosition)?
  onThumbnailMenuRequested;
  final ValueChanged<int> onColumnsChanged;
  final VoidCallback? onToggleScrollLock;
  final Alignment controlsAlignment;
  final ThumbnailClipSelection? clipSelection;
  final String keyPrefix;
  final ThumbnailGridLayout layout;
  final double? spacing;
  final double? gridGap;
  final EdgeInsets? padding;
  final ThumbnailSectionToolbarBuilder? toolbarBuilder;

  @override
  Widget build(BuildContext context) {
    final clip = clipSelection;
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = this.spacing ?? context.appSpacing.xs;
        final autoColumns = resolveGridColumnCount(
          width: constraints.maxWidth,
          spacing: spacing,
          targetWidth: context.appComponentTokens.movieThumbnailTargetWidth,
        );
        final resolvedColumns = usesAutoColumns
            ? autoColumns
            : (columns ?? autoColumns);
        final onAutoColumnsResolved = this.onAutoColumnsResolved;
        if (usesAutoColumns &&
            columns != autoColumns &&
            onAutoColumnsResolved != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              onAutoColumnsResolved(autoColumns);
            }
          });
        }

        return Padding(
          padding: padding ?? EdgeInsets.all(context.appSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildToolbar(context, resolvedColumns, constraints.maxWidth),
              if (clip != null && clip.active) ...[
                SizedBox(height: context.appSpacing.sm),
                ClipSelectionStatusBar(
                  keyPrefix: keyPrefix,
                  startSeconds: clip.startSeconds,
                  endSeconds: clip.endSeconds,
                  durationSeconds: clip.durationSeconds,
                  canCreate: clip.canCreate,
                  onCreate: clip.onCreate,
                  onClear: clip.onClear,
                ),
              ],
              SizedBox(height: gridGap ?? context.appSpacing.sm),
              Expanded(
                child: MovieMediaThumbnailGrid(
                  thumbnails: thumbnails,
                  isLoading: isLoading,
                  errorMessage: errorMessage,
                  columns: resolvedColumns,
                  activeIndex: activeIndex,
                  isScrollLocked: isScrollLocked,
                  onRetry: onRetry,
                  onThumbnailMenuRequested: onThumbnailMenuRequested,
                  clipStartIndex: clip?.startIndex,
                  clipEndIndex: clip?.endIndex,
                  keyPrefix: keyPrefix,
                  layout: layout,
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
      alignment: controlsAlignment,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final count in const <int>[2, 3, 4, 5]) ...[
              if (count != 2) SizedBox(width: spacing.xs),
              AppTextButton(
                key: Key('movie-player-columns-$count'),
                label: '$count',
                size: AppTextButtonSize.xSmall,
                isSelected: columns == count,
                onPressed: () => onColumnsChanged(count),
              ),
            ],
            SizedBox(width: spacing.sm),
            if (onToggleScrollLock != null)
              AppIconButton(
                key: const Key('movie-player-scroll-lock-toggle'),
                tooltip: isScrollLocked
                    ? l10n.widgetMediaScrollLockEnabled
                    : l10n.widgetMediaScrollLockDisabled,
                isSelected: isScrollLocked,
                selectedIconColor: Theme.of(context).colorScheme.primary,
                onPressed: onToggleScrollLock,
                icon: Icon(
                  isScrollLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                  size: context.appComponentTokens.iconSizeSm,
                ),
              ),
            if (clip?.onToggleMode != null) ...[
              SizedBox(width: spacing.sm),
              AppIconButton(
                key: const Key('movie-player-clip-selection-toggle'),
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
