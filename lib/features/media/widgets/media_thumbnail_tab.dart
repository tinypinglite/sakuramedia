import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_thumbnail_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_plot_preview_overlay.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

/// 媒体缩略图页签内容。
///
/// JAV 详情和 PornBox 视频缩略图页共用时间间隔、列数、切片圈选、预览和图片菜单交互。
class MediaThumbnailTab extends ConsumerWidget {
  static const List<int> _intervalOptions = <int>[10, 20, 30, 60];
  static const List<int> _columnOptions = <int>[2, 3, 4, 5];

  /// 窄于此宽度时工具条收成单行紧凑入口，避免移动端底抽屉折行。
  static const double _compactToolbarWidthThreshold = 600;

  const MediaThumbnailTab({
    super.key,
    required this.mediaId,
    required this.thumbnailPreviewPresentation,
    this.onThumbnailMenuRequested,
    this.onCreateClip,
    this.keyPrefix = 'movie-detail-thumbnail',
    this.glassChrome = false,
  });

  final int? mediaId;
  final AppAdaptiveModalVariant thumbnailPreviewPresentation;
  final void Function(int index, Offset globalPosition)?
  onThumbnailMenuRequested;
  final VoidCallback? onCreateClip;
  final String keyPrefix;
  final bool glassChrome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieDetailThumbnailProvider(mediaId));
    final controller = ref.read(movieDetailThumbnailProvider(mediaId).notifier);
    final thumbnails = state.thumbnails;
    final l10n = AppLocalizations.of(context);

    return ThumbnailClipSelectionSection(
      padding: EdgeInsets.only(
        top: context.appSpacing.md,
        bottom: context.appSpacing.lg,
      ),
      spacing: context.appSpacing.sm,
      gridGap: context.appSpacing.md,
      keyPrefix: keyPrefix,
      thumbnails: thumbnails,
      isLoading: state.shouldShowInitialSkeleton,
      errorMessage: state.errorMessage,
      columns: state.columns,
      usesAutoColumns: state.usesAutoColumns,
      onAutoColumnsResolved: controller.applyAutoColumns,
      activeIndex: state.activeIndex,
      onRetry: controller.retry,
      onThumbnailMenuRequested: onThumbnailMenuRequested,
      clipSelection: ThumbnailClipSelection(
        active: state.clipSelectionMode,
        startIndex: state.clipStartIndex,
        endIndex: state.clipEndIndex,
        startSeconds: state.clipStartThumbnail?.offsetSeconds,
        endSeconds: state.clipEndThumbnail?.offsetSeconds,
        durationSeconds: state.clipSelectionDurationSeconds,
        canCreate: state.canCreateClip,
        onCreate: onCreateClip,
        onClear: controller.clearClipSelection,
      ),
      onColumnsChanged: controller.setColumns,
      toolbarBuilder: (context, columns, width) {
        if (width < _compactToolbarWidthThreshold) {
          return _MediaThumbnailCompactToolbar(
            key: Key('$keyPrefix-toolbar'),
            keyPrefix: keyPrefix,
            selectedIntervalSeconds: state.selectedIntervalSeconds,
            selectedColumns: columns,
            onSelectInterval: controller.setIntervalSeconds,
            onSelectColumns: controller.setColumns,
            clipSelectionMode: state.clipSelectionMode,
            onToggleClipSelectionMode: onCreateClip == null
                ? null
                : controller.toggleClipSelectionMode,
            glassChrome: glassChrome,
          );
        }
        return Wrap(
          key: Key('$keyPrefix-toolbar'),
          spacing: _MediaThumbnailControlGroup.groupSpacing,
          runSpacing: context.appSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MediaThumbnailControlGroup(
              key: Key('$keyPrefix-interval-group'),
              iconKey: Key('$keyPrefix-interval-icon'),
              icon: Icons.schedule_rounded,
              tooltip: l10n.widgetMediaThumbnailInterval,
              optionKeyPrefix: '$keyPrefix-interval',
              options: _intervalOptions,
              selectedValue: state.selectedIntervalSeconds,
              onSelect: controller.setIntervalSeconds,
            ),
            _MediaThumbnailControlGroup(
              key: Key('$keyPrefix-columns-group'),
              iconKey: Key('$keyPrefix-columns-icon'),
              icon: Icons.grid_view_rounded,
              tooltip: l10n.widgetMediaThumbnailColumns,
              optionKeyPrefix: '$keyPrefix-columns',
              options: _columnOptions,
              selectedValue: columns,
              onSelect: controller.setColumns,
            ),
            if (onCreateClip != null)
              AppIconButton(
                key: Key('$keyPrefix-clip-toggle'),
                tooltip: state.clipSelectionMode
                    ? l10n.widgetMediaClipSelectionExit
                    : l10n.widgetMediaClipSelectionEnter,
                isSelected: state.clipSelectionMode,
                size: AppIconButtonSize.mini,
                selectedIconColor: Theme.of(context).colorScheme.primary,
                onPressed: controller.toggleClipSelectionMode,
                icon: const Icon(Icons.content_cut_rounded),
              ),
          ],
        );
      },
      onThumbnailTap: (index) {
        if (state.clipSelectionMode) {
          controller.handleClipSelectionTap(index);
          return;
        }
        controller.selectIndex(index);
        showMoviePlotPreviewOverlay(
          context: context,
          plotImages: thumbnails
              .map((item) => item.image)
              .toList(growable: false),
          initialIndex: index,
          onRequestImageMenu: onThumbnailMenuRequested == null
              ? null
              : (menuContext, previewIndex, globalPosition) async {
                  onThumbnailMenuRequested!(previewIndex, globalPosition);
                },
          variant: thumbnailPreviewPresentation,
          thumbnailStripLayout: MoviePlotPreviewThumbnailStripLayout.fixed,
        );
      },
    );
  }
}

class _MediaThumbnailCompactToolbar extends StatelessWidget {
  const _MediaThumbnailCompactToolbar({
    super.key,
    required this.keyPrefix,
    required this.selectedIntervalSeconds,
    required this.selectedColumns,
    required this.onSelectInterval,
    required this.onSelectColumns,
    required this.clipSelectionMode,
    this.onToggleClipSelectionMode,
    this.glassChrome = false,
  });

  final String keyPrefix;
  final int selectedIntervalSeconds;
  final int selectedColumns;
  final ValueChanged<int> onSelectInterval;
  final ValueChanged<int> onSelectColumns;
  final bool clipSelectionMode;
  final VoidCallback? onToggleClipSelectionMode;
  final bool glassChrome;

  Future<void> _pickOption(
    BuildContext context, {
    required String segment,
    required String title,
    required List<int> options,
    required int selectedValue,
    required String Function(int) labelBuilder,
    required ValueChanged<int> onSelect,
  }) async {
    final value = await showAppBottomDrawer<int>(
      context: context,
      drawerKey: Key('$keyPrefix-$segment-drawer'),
      maxHeightFactor: 0.4,
      ignoreTopSafeArea: true,
      contentPadding: EdgeInsets.zero,
      builder: (_) => _MediaThumbnailOptionDrawer(
        title: title,
        options: options,
        selectedValue: selectedValue,
        optionLabelBuilder: labelBuilder,
        optionKeyBuilder: (option) => Key('$keyPrefix-$segment-option-$option'),
      ),
    );
    if (value != null) onSelect(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final intervalLabel = l10n.widgetMediaThumbnailSecondsCompact(
      selectedIntervalSeconds,
    );
    final columnsLabel = l10n.widgetMediaThumbnailColumnCountCompact(
      selectedColumns,
    );
    final clipTooltip = clipSelectionMode
        ? l10n.widgetMediaClipSelectionExit
        : l10n.widgetMediaClipSelectionEnter;
    void pickInterval() => unawaited(
      _pickOption(
        context,
        segment: 'interval',
        title: l10n.widgetMediaThumbnailInterval,
        options: MediaThumbnailTab._intervalOptions,
        selectedValue: selectedIntervalSeconds,
        labelBuilder: l10n.widgetMediaThumbnailSeconds,
        onSelect: onSelectInterval,
      ),
    );
    void pickColumns() => unawaited(
      _pickOption(
        context,
        segment: 'columns',
        title: l10n.widgetMediaThumbnailColumns,
        options: MediaThumbnailTab._columnOptions,
        selectedValue: selectedColumns,
        labelBuilder: l10n.widgetMediaThumbnailColumnCount,
        onSelect: onSelectColumns,
      ),
    );

    if (glassChrome) {
      return SizedBox(
        height: AppGlassHeaderGroup.height,
        child: Row(
          children: [
            AppGlassHeaderGroup(
              children: <Widget>[
                AppGlassHeaderButton(
                  key: Key('$keyPrefix-interval-trigger'),
                  icon: Icons.schedule_rounded,
                  label: intervalLabel,
                  trailingIcon: Icons.expand_more_rounded,
                  tooltip: l10n.widgetMediaThumbnailInterval,
                  onTap: pickInterval,
                ),
                AppGlassHeaderButton(
                  key: Key('$keyPrefix-columns-trigger'),
                  icon: Icons.grid_view_rounded,
                  label: columnsLabel,
                  trailingIcon: Icons.expand_more_rounded,
                  tooltip: l10n.widgetMediaThumbnailColumns,
                  onTap: pickColumns,
                ),
              ],
            ),
            const Spacer(),
            if (onToggleClipSelectionMode != null)
              AppGlassIconButton(
                key: Key('$keyPrefix-clip-toggle'),
                tooltip: clipTooltip,
                icon: Icons.content_cut_rounded,
                iconSize: context.appComponentTokens.iconSizeMd,
                foregroundColor: clipSelectionMode
                    ? Theme.of(context).colorScheme.primary
                    : null,
                onPressed: onToggleClipSelectionMode,
              ),
          ],
        ),
      );
    }

    return SizedBox(
      height: context.appComponentTokens.buttonHeightXs,
      child: Row(
        children: [
          AppTextButton(
            key: Key('$keyPrefix-interval-trigger'),
            label: intervalLabel,
            icon: const Icon(Icons.schedule_rounded),
            size: AppTextButtonSize.xSmall,
            onPressed: pickInterval,
          ),
          SizedBox(width: context.appSpacing.sm),
          AppTextButton(
            key: Key('$keyPrefix-columns-trigger'),
            label: columnsLabel,
            icon: const Icon(Icons.grid_view_rounded),
            size: AppTextButtonSize.xSmall,
            onPressed: pickColumns,
          ),
          const Spacer(),
          if (onToggleClipSelectionMode != null)
            AppIconButton(
              key: Key('$keyPrefix-clip-toggle'),
              tooltip: clipTooltip,
              isSelected: clipSelectionMode,
              size: AppIconButtonSize.mini,
              selectedIconColor: Theme.of(context).colorScheme.primary,
              onPressed: onToggleClipSelectionMode,
              icon: const Icon(Icons.content_cut_rounded),
            ),
        ],
      ),
    );
  }
}

class _MediaThumbnailOptionDrawer extends StatelessWidget {
  const _MediaThumbnailOptionDrawer({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.optionLabelBuilder,
    required this.optionKeyBuilder,
  });

  static const double _topSpacing = 20;
  static const double _rowMinHeight = 52;

  final String title;
  final List<int> options;
  final int selectedValue;
  final String Function(int value) optionLabelBuilder;
  final Key Function(int value) optionKeyBuilder;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppBottomDrawerScrollRegion(
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                spacing.lg,
                _topSpacing,
                spacing.lg,
                spacing.sm,
              ),
              child: Text(title, style: context.appText.subtitle),
            ),
            for (final option in options)
              Semantics(
                key: optionKeyBuilder(option),
                button: true,
                selected: option == selectedValue,
                child: AppInteractiveSurface(
                  onTap: () => Navigator.of(context).pop(option),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: _rowMinHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: spacing.lg),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              optionLabelBuilder(option),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: option == selectedValue
                                  ? context.appText.body.copyWith(
                                      color: context.appTextPalette.accent,
                                    )
                                  : context.appText.body,
                            ),
                          ),
                          if (option == selectedValue)
                            Icon(
                              Icons.check_rounded,
                              size: context.appComponentTokens.iconSizeSm,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MediaThumbnailControlGroup extends StatelessWidget {
  static const double groupSpacing = 12;
  static const double _iconExtent = 28;

  const _MediaThumbnailControlGroup({
    super.key,
    required this.icon,
    required this.iconKey,
    required this.tooltip,
    required this.optionKeyPrefix,
    required this.options,
    required this.selectedValue,
    required this.onSelect,
  });

  final IconData icon;
  final Key iconKey;
  final String tooltip;
  final String optionKeyPrefix;
  final List<int> options;
  final int selectedValue;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Wrap(
      spacing: context.appSpacing.xs,
      runSpacing: context.appSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Tooltip(
          message: tooltip,
          child: SizedBox.square(
            key: iconKey,
            dimension: _iconExtent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceCard,
                borderRadius: context.appRadius.smBorder,
                border: Border.all(color: colors.borderStrong),
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: context.appComponentTokens.iconSizeXs,
                  color: context.appTextPalette.primary,
                ),
              ),
            ),
          ),
        ),
        for (final option in options)
          AppTextButton(
            key: Key('$optionKeyPrefix-$option'),
            label: '$option',
            size: AppTextButtonSize.xSmall,
            isSelected: selectedValue == option,
            onPressed: () => onSelect(option),
          ),
      ],
    );
  }
}
