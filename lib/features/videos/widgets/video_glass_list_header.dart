import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 桌面视频列表的玻璃控制条。
class VideoGlassListHeader extends StatelessWidget {
  const VideoGlassListHeader({
    super.key,
    required this.filterState,
    required this.total,
    required this.filterUpdate,
    required this.hasPreviousFilterItems,
    required this.onFilterChanged,
    required this.onRetryFilter,
    this.onEnterSelection,
    this.selectionHeader,
    this.totalKey,
  });

  final VideoFilterState filterState;
  final int total;
  final FilterUpdateState filterUpdate;
  final bool hasPreviousFilterItems;
  final ValueChanged<VideoFilterState> onFilterChanged;
  final VoidCallback onRetryFilter;
  final VoidCallback? onEnterSelection;
  final Widget? selectionHeader;
  final Key? totalKey;

  @override
  Widget build(BuildContext context) {
    final selection = selectionHeader;
    if (selection != null) {
      return selection;
    }

    final l10n = AppLocalizations.of(context);
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('videos-filter-popover'),
        isDefault: !filterState.hasActiveFilters,
        onReset: () => onFilterChanged(filterState.resetFilters()),
        resetKey: const Key('videos-filter-reset'),
        triggerKey: const Key('videos-filter-trigger'),
        label: filterState.triggerLabel(l10n),
        info: <Widget>[
          AppGlassHeaderText(
            key: totalKey ?? const Key('videos-page-total'),
            label: l10n.videoTotalCount(total),
          ),
        ],
        panelBuilder: (context) => VideoGlassFilterPopoverContent(
          filterState: filterState,
          onChanged: onFilterChanged,
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          VideoSortMenuButton(
            triggerKey: const Key('videos-sort-trigger'),
            panelKey: const Key('videos-sort-popover'),
            filterState: filterState,
            onChanged: onFilterChanged,
            glassGrouped: true,
            fieldControlKey: const Key('videos-sort-field'),
            directionControlKey: const Key('videos-sort-direction'),
          ),
          if (onEnterSelection != null)
            AppGlassHeaderButton(
              key: const Key('videos-enter-selection-button'),
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: onEnterSelection!,
            ),
        ],
      ),
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasPreviousFilterItems,
      onRetryFilter: onRetryFilter,
    );
  }
}

/// 桌面与移动端共用的视频筛选内容。
class VideoGlassFilterPopoverContent extends StatelessWidget {
  const VideoGlassFilterPopoverContent({
    super.key,
    required this.filterState,
    required this.onChanged,
  });

  final VideoFilterState filterState;
  final ValueChanged<VideoFilterState> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppFilterChoiceSection<bool>(
      title: l10n.videoFilterSectionCollectionOwnership,
      controlKey: const Key('videos-filter-collection'),
      items: <AppSegmentedItem<bool>>[
        AppSegmentedItem(value: false, label: l10n.videoFilterAll),
        AppSegmentedItem(value: true, label: l10n.videoFilterNotInCollection),
      ],
      selected: filterState.uncollected,
      onChanged: (uncollected) =>
          onChanged(filterState.copyWith(uncollected: uncollected)),
    );
  }
}

/// 弹出移动端视频筛选底部抽屉，内容与桌面玻璃筛选浮层一致。
Future<void> showMobileVideoFilterDrawer(
  BuildContext context, {
  required VideoFilterState current,
  required ValueChanged<VideoFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-pornbox-filter-drawer'),
    maxHeightFactor: 0.55,
    builder: (sheetContext) => AppMobileFilterDrawer<VideoFilterState>(
      current: current,
      initial: current.resetFilters(),
      onChanged: onChanged,
      isDefault: (value) => !value.hasActiveFilters,
      scrollViewKey: const Key('mobile-pornbox-filter-scroll-view'),
      contentBuilder: (context, local, onApply) =>
          VideoGlassFilterPopoverContent(
            filterState: local,
            onChanged: onApply,
          ),
    ),
  );
}

/// 视频列表的排序入口适配器。
class VideoSortMenuButton extends StatelessWidget {
  const VideoSortMenuButton({
    super.key,
    required this.filterState,
    required this.onChanged,
    this.useDrawer = false,
    this.glassGrouped = false,
    this.iconOnly = false,
    this.tooltip,
    this.keyPrefix = 'videos',
    this.triggerKey,
    this.panelKey,
    this.drawerKey,
    this.fieldControlKey,
    this.directionControlKey,
  });

  final VideoFilterState filterState;
  final ValueChanged<VideoFilterState> onChanged;
  final bool useDrawer;
  final bool glassGrouped;
  final bool iconOnly;
  final String? tooltip;
  final String keyPrefix;
  final Key? triggerKey;
  final Key? panelKey;
  final Key? drawerKey;
  final Key? fieldControlKey;
  final Key? directionControlKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSortMenuButton<VideoSortField>(
      fields: VideoSortField.values,
      selectedField: filterState.sortField,
      fieldLabelBuilder: (value) => value.labelWith(l10n),
      onFieldChanged: (value) =>
          onChanged(filterState.copyWith(sortField: value!)),
      selectedDirection: filterState.sortDirection,
      onDirectionChanged: (value) =>
          onChanged(filterState.copyWith(sortDirection: value)),
      useDrawer: useDrawer,
      glassGrouped: glassGrouped,
      iconOnly: iconOnly,
      tooltip: tooltip,
      triggerKey: triggerKey,
      panelKey: panelKey,
      drawerKey: drawerKey,
      fieldKeyBuilder: (value) => Key('$keyPrefix-sort-field-${value.name}'),
      directionKeyBuilder: (value) =>
          Key('$keyPrefix-sort-direction-${value.name}'),
      fieldControlKey: fieldControlKey,
      directionControlKey: directionControlKey,
    );
  }
}
