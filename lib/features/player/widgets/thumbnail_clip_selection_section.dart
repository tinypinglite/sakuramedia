import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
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
    this.showUsageHint = false,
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
  final bool showUsageHint;

  @override
  Widget build(BuildContext context) {
    if (!showUsageHint) {
      return _buildSectionBody(
        context,
        resolvedClipSelection: clipSelection,
        showHintBar: false,
        onDismissHint: null,
      );
    }
    return _ThumbnailUsageHintScope(
      section: this,
    );
  }

  Widget _buildSectionBody(
    BuildContext context, {
    required ThumbnailClipSelection? resolvedClipSelection,
    required bool showHintBar,
    required VoidCallback? onDismissHint,
    VoidCallback? onToggleClipModeOverride,
  }) {
    final clip = resolvedClipSelection;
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
              _buildToolbar(
                context,
                resolvedColumns,
                constraints.maxWidth,
                resolvedClipSelection: clip,
                onToggleClipModeOverride: onToggleClipModeOverride,
              ),
              if (showHintBar && onDismissHint != null) ...[
                SizedBox(height: context.appSpacing.xs),
                _PlayerThumbnailUsageHintBar(
                  supportsClipSelection: clip?.onToggleMode != null,
                  onDismiss: onDismissHint,
                ),
              ],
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

  Widget _buildToolbar(
    BuildContext context,
    int columns,
    double width, {
    required ThumbnailClipSelection? resolvedClipSelection,
    VoidCallback? onToggleClipModeOverride,
  }) {
    final toolbarBuilder = this.toolbarBuilder;
    if (toolbarBuilder != null) {
      return toolbarBuilder(context, columns, width);
    }

    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final clip = resolvedClipSelection;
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
                onPressed: onToggleClipModeOverride ?? clip.onToggleMode,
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

class _ThumbnailUsageHintScope extends ConsumerStatefulWidget {
  const _ThumbnailUsageHintScope({required this.section});

  final ThumbnailClipSelectionSection section;

  @override
  ConsumerState<_ThumbnailUsageHintScope> createState() =>
      _ThumbnailUsageHintScopeState();
}

class _ThumbnailUsageHintScopeState
    extends ConsumerState<_ThumbnailUsageHintScope> {
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    if (widget.section.clipSelection?.active == true) {
      _dismissed = true;
      _markHintSeenIfNeeded();
    }
  }

  @override
  void didUpdateWidget(covariant _ThumbnailUsageHintScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.section.clipSelection?.active == true && !_dismissed) {
      _dismissed = true;
      _markHintSeenIfNeeded();
    }
  }

  void _markHintSeenIfNeeded() {
    final store = ref.read(onboardingStoreProvider);
    if (!store.hasSeenPlayerThumbnailHint) {
      unawaited(store.markPlayerThumbnailHintSeen());
    }
  }

  void _dismissHint() {
    _markHintSeenIfNeeded();
    if (mounted && !_dismissed) {
      setState(() => _dismissed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(onboardingStoreProvider);
    final state = widget.section.state;
    final showHintBar =
        !store.hasSeenPlayerThumbnailHint &&
        !_dismissed &&
        !state.isLoading &&
        state.errorMessage == null &&
        state.thumbnails.isNotEmpty;
    final clip = widget.section.clipSelection;
    final toggleMode = clip?.onToggleMode;

    return widget.section._buildSectionBody(
      context,
      resolvedClipSelection: clip,
      showHintBar: showHintBar,
      onDismissHint: _dismissHint,
      onToggleClipModeOverride:
          showHintBar && toggleMode != null
          ? () {
              _dismissHint();
              toggleMode();
            }
          : null,
    );
  }
}

class _PlayerThumbnailUsageHintBar extends StatelessWidget {
  const _PlayerThumbnailUsageHintBar({
    required this.supportsClipSelection,
    required this.onDismiss,
  });

  final bool supportsClipSelection;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final tokens = context.appComponentTokens;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final hintText = switch ((isMobile, supportsClipSelection)) {
      (true, true) => l10n.playerThumbnailUsageHintMobileWithClip,
      (true, false) => l10n.playerThumbnailUsageHintMobile,
      (false, true) => l10n.playerThumbnailUsageHintDesktopWithClip,
      (false, false) => l10n.playerThumbnailUsageHintDesktop,
    };

    return DecoratedBox(
      key: const Key('player-thumbnail-usage-hint'),
      decoration: BoxDecoration(
        color: colors.noticeSurface,
        borderRadius: context.appRadius.smBorder,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.tips_and_updates_outlined,
              size: tokens.iconSizeXs,
              color: Theme.of(context).colorScheme.primary,
            ),
            SizedBox(width: spacing.xs),
            Expanded(
              child: Text(
                hintText,
                style: context.appText.captionMuted,
              ),
            ),
            AppIconButton(
              key: const Key('player-thumbnail-usage-hint-close'),
              tooltip: l10n.commonClose,
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                size: tokens.iconSizeXs,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
