import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

List<MediaLibraryDto> _videoFilterLibraries(WidgetRef ref) {
  return (ref.watch(mediaLibrariesProvider).value ?? const <MediaLibraryDto>[])
      .where((lib) => lib.isManaged || lib.isVideoScan)
      .toList();
}

Widget _buildVideoLibraryOptionSection(
  BuildContext context,
  List<MediaLibraryDto> libraries, {
  required int? selectedLibraryId,
  required ValueChanged<int?> onSelected,
}) {
  final l10n = AppLocalizations.of(context);
  final libraryNames = <int, String>{
    for (final lib in libraries) lib.id: lib.name,
  };
  final resolvedId = libraryNames.containsKey(selectedLibraryId)
      ? selectedLibraryId
      : null;
  return AppFilterOptionSection<int?>(
    title: l10n.mediaListFilterSectionLibrary,
    options: <int?>[null, ...libraryNames.keys],
    selectedValue: resolvedId,
    labelBuilder: (id) =>
        id == null ? l10n.mediaListFilterAllLibraries : libraryNames[id] ?? '',
    onSelected: onSelected,
  );
}

/// 桌面视频列表的玻璃控制条。
class VideoGlassListHeader extends ConsumerWidget {
  const VideoGlassListHeader({
    super.key,
    required this.filterState,
    required this.total,
    required this.filterUpdate,
    required this.hasPreviousFilterItems,
    required this.onFilterChanged,
    required this.onRetryFilter,
    this.onEnterSelection,
  });

  final VideoFilterState filterState;
  final int total;
  final FilterUpdateState filterUpdate;
  final bool hasPreviousFilterItems;
  final ValueChanged<VideoFilterState> onFilterChanged;
  final VoidCallback onRetryFilter;
  final VoidCallback? onEnterSelection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final libraries = _videoFilterLibraries(ref);
    final selectedLibraryId = filterState.libraryId;
    final libraryNames = <int, String>{
      for (final lib in libraries) lib.id: lib.name,
    };
    final selectedLibraryLabel = selectedLibraryId == null
        ? l10n.filterPillLibrary
        : (libraryNames[selectedLibraryId] ?? l10n.filterPillLibrary);

    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppGlassSegmentedStrip<bool>(
            items: <AppSegmentedItem<bool>>[
              AppSegmentedItem(value: false, label: l10n.videoFilterAll),
              AppSegmentedItem(
                value: true,
                label: l10n.videoFilterNotInCollection,
              ),
            ],
            selected: filterState.uncollected,
            onChanged: (uncollected) =>
                onFilterChanged(filterState.copyWith(uncollected: uncollected)),
          ),
          if (libraries.isNotEmpty) ...[
            SizedBox(width: spacing.sm),
            AppGlassFilterPopoverPill(
              label: selectedLibraryLabel,
              active: selectedLibraryId != null,
              width: AppGlassPopover.compactWidth,
              scrollable: libraries.length > 6,
              contentBuilder: (context, close) =>
                  _buildVideoLibraryOptionSection(
                    context,
                    libraries,
                    selectedLibraryId: selectedLibraryId,
                    onSelected: (value) {
                      onFilterChanged(filterState.copyWith(libraryId: value));
                      close();
                    },
                  ),
            ),
          ],
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(label: l10n.videoTotalCount(total)),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          VideoSortMenuButton(
            filterState: filterState,
            onChanged: onFilterChanged,
            glassGrouped: true,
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

class _VideoFilterSection extends ConsumerWidget {
  const _VideoFilterSection({
    required this.filterState,
    required this.onChanged,
  });

  final VideoFilterState filterState;
  final ValueChanged<VideoFilterState> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final libraries = _videoFilterLibraries(ref);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterChoiceSection<bool>(
          title: l10n.videoFilterSectionCollectionOwnership,
          items: <AppSegmentedItem<bool>>[
            AppSegmentedItem(value: false, label: l10n.videoFilterAll),
            AppSegmentedItem(
              value: true,
              label: l10n.videoFilterNotInCollection,
            ),
          ],
          selected: filterState.uncollected,
          onChanged: (uncollected) =>
              onChanged(filterState.copyWith(uncollected: uncollected)),
        ),
        if (libraries.isNotEmpty) ...[
          SizedBox(height: spacing.lg),
          _buildVideoLibraryOptionSection(
            context,
            libraries,
            selectedLibraryId: filterState.libraryId,
            onSelected: (value) =>
                onChanged(filterState.copyWith(libraryId: value)),
          ),
        ],
      ],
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
    maxHeightFactor: 0.55,
    builder: (sheetContext) => AppMobileFilterDrawer<VideoFilterState>(
      current: current,
      initial: current.resetFilters(),
      onChanged: onChanged,
      isDefault: (value) => !value.hasActiveFilters,
      contentBuilder: (context, local, onApply) =>
          _VideoFilterSection(filterState: local, onChanged: onApply),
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
  });

  final VideoFilterState filterState;
  final ValueChanged<VideoFilterState> onChanged;
  final bool useDrawer;
  final bool glassGrouped;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSortMenuButton<VideoSortField>(
      fields: VideoSortField.values,
      selectedField: filterState.sortField,
      fieldLabelBuilder: (value) => value.labelWith(l10n),
      selectedDirection: filterState.sortDirection,
      onSortChanged: (field, direction, _) => onChanged(
        filterState.copyWith(sortField: field!, sortDirection: direction),
      ),
      useDrawer: useDrawer,
      glassGrouped: glassGrouped,
    );
  }
}
