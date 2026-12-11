import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/load_all_pages_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 媒体列表页头：普通态（筛选 / 总数 / 排序 / 刷新 / 搜索）与双端多选态。
class MediaBrowseHeader extends ConsumerWidget {
  const MediaBrowseHeader({
    super.key,
    required this.mobile,
    required this.selection,
    required this.busy,
    required this.onBatchDelete,
    required this.onBatchTransfer,
    required this.onBatchResetThumbnails,
    required this.onRefresh,
    required this.searchExpanded,
    required this.onToggleSearchExpanded,
  });

  final bool mobile;
  final SelectionController<int> selection;
  final bool busy;
  final Future<void> Function() onBatchDelete;
  final Future<void> Function() onBatchTransfer;
  final Future<void> Function() onBatchResetThumbnails;
  final Future<void> Function()? onRefresh;
  final bool searchExpanded;
  final VoidCallback onToggleSearchExpanded;

  Future<void> _defaultRefresh(WidgetRef ref) async {
    await Future.wait<void>([
      ref.read(mediaBrowseProvider.notifier).refresh(),
      ref.read(mediaLibrariesProvider.notifier).refresh(),
    ]);
  }

  void _applyFilter(WidgetRef ref, MediaBrowseFilterState next) {
    ref.read(mediaBrowseProvider.notifier).applyFilterState(next);
  }

  void _resetFilter(WidgetRef ref) {
    final current =
        ref.read(mediaBrowseProvider).value?.filter ??
        MediaBrowseFilterState.initial;
    _applyFilter(ref, current.resetFilters());
  }

  Future<void> _openMobileFilterDrawer(
    BuildContext context, {
    required MediaBrowseFilterState filter,
    required List<MediaLibraryDto> libraries,
    required WidgetRef ref,
  }) {
    return showAppBottomDrawer(
      context: context,
      heightFactor: 0.8,
      builder: (_) => _MediaListMobileFilterDrawerContent(
        initial: filter,
        libraries: libraries,
        onChanged: (next) => _applyFilter(ref, next),
      ),
    );
  }

  Future<void> _openLoadAllMedia(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final paged = ref.read(mediaBrowseProvider).value?.paged;
    return showLoadAllPagesDialog(
      context,
      title: l10n.mediaListLoadAllTitle,
      initialLoadedCount: paged?.items.length ?? 0,
      initialTotal: paged?.total ?? 0,
      run: ({required onProgress, required isCancelled}) => ref
          .read(mediaBrowseProvider.notifier)
          .loadAllPages(onProgress: onProgress, isCancelled: isCancelled),
    );
  }

  Widget _buildSortButton(
    BuildContext context,
    WidgetRef ref, {
    required MediaBrowseFilterState filter,
  }) {
    final l10n = AppLocalizations.of(context);
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final effective = statsEnabled ? filter : filter.withoutStatsFeatures();
    return AppSortMenuButton<MediaBrowseSortField>(
      fields: visibleMediaBrowseSortFields(statsEnabled: statsEnabled),
      selectedField: effective.sortField,
      fieldLabelBuilder: (value) => value.labelWith(l10n: l10n),
      selectedDirection: effective.sortDirection,
      onSortChanged: (field, direction, _) => _applyFilter(
        ref,
        effective.copyWith(sortField: field, sortDirection: direction),
      ),
      defaultOptionLabel: l10n.widgetMediaSortDefault,
      directionVisibleWhen: (field) => field != null,
      useDrawer: mobile,
      glassGrouped: !mobile,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final asyncState = ref.watch(mediaBrowseProvider);
    final libraries =
        ref.watch(mediaLibrariesProvider).value?.libraries ??
        const <MediaLibraryDto>[];
    final currentState = asyncState.value;
    final paged = currentState?.paged;
    final total = paged?.total ?? 0;
    final selectionCount = selection.selectedCount;
    final hasSelection = selectionCount > 0;
    final hasItems = currentState != null && paged!.items.isNotEmpty;
    final filter = currentState?.filter ?? MediaBrowseFilterState.initial;
    final isInitialLoading = asyncState.isLoading && !asyncState.hasValue;
    final loadedIds = [
      for (final item in paged?.items ?? const <MediaListItemDto>[]) item.id,
    ];
    final allLoadedSelected = isCappedAllSelected(selection, loadedIds);
    final selectAllLabel = allLoadedSelected
        ? l10n.sharedClearSelectAll
        : l10n.sharedSelectAllWithCount(
            math.min(loadedIds.length, maxBatchItems),
          );
    final onToggleAll = !hasItems || busy
        ? null
        : () => toggleCappedSelectAll(context, selection, loadedIds);
    final filterUpdate = paged?.filterUpdate ?? const FilterUpdateState.idle();
    final canLoadAll =
        paged != null &&
        paged.hasMore &&
        filterUpdate.isIdle &&
        !isInitialLoading;
    void retryFilter() => ref.read(mediaBrowseProvider.notifier).retryFilter();
    void refresh() => (onRefresh ?? () => _defaultRefresh(ref))();

    if (selection.active) {
      if (mobile) {
        return AppMobileSelectionHeader(
          selectionLabel: l10n.mediaListSelectedItems(selectionCount),
          onExitSelection: busy ? null : selection.exitSelection,
          selectAllTooltip: selectAllLabel,
          onToggleAll: onToggleAll,
          extraActions: <Widget>[
            if (canLoadAll)
              AppGlassIconButton(
                tooltip: l10n.sharedLoadAllWithProgress(
                  loadedIds.length,
                  total,
                ),
                icon: Icons.keyboard_double_arrow_down_rounded,
                onPressed: busy ? null : () => _openLoadAllMedia(context, ref),
              ),
          ],
        );
      }
      final thumbFilter = filter.thumbnailGenerationState;
      final canResetThumbnails =
          thumbFilter == MediaBrowseThumbnailGenerationFilter.terminal ||
          thumbFilter == MediaBrowseThumbnailGenerationFilter.succeeded;
      final resetLabel =
          thumbFilter == MediaBrowseThumbnailGenerationFilter.succeeded
          ? l10n.mediaListActionRegenerateThumbnails
          : l10n.mediaListActionRetryThumbnails;
      return AppGlassSelectionHeader(
        selectionLabel: l10n.mediaListSelectedItems(selectionCount),
        selectAllLabel: selectAllLabel,
        onToggleAll: onToggleAll,
        leadingActions: <AppGlassSelectionAction>[
          if (canLoadAll)
            AppGlassSelectionAction(
              label: l10n.sharedLoadAllWithProgress(loadedIds.length, total),
              tooltip: l10n.sharedLoadAllTooltip,
              icon: Icons.keyboard_double_arrow_down_rounded,
              onTap: busy ? null : () => _openLoadAllMedia(context, ref),
            ),
        ],
        actions: <AppGlassSelectionAction>[
          if (hasSelection)
            AppGlassSelectionAction(
              label: l10n.mediaListBatchTransfer(selectionCount),
              icon: Icons.drive_file_move_outline,
              onTap: busy ? null : onBatchTransfer,
            ),
          if (hasSelection && canResetThumbnails)
            AppGlassSelectionAction(
              label: l10n.mediaListBatchResetThumbnailsCount(
                resetLabel,
                selectionCount,
              ),
              icon: Icons.refresh_rounded,
              onTap: busy ? null : onBatchResetThumbnails,
            ),
          if (hasSelection)
            AppGlassSelectionAction(
              label: l10n.mediaListBatchDelete(selectionCount),
              icon: Icons.delete_outline_rounded,
              foregroundColor: context.appTextPalette.error,
              onTap: busy ? null : onBatchDelete,
            ),
        ],
        onExitSelection: busy ? null : selection.exitSelection,
      );
    }

    if (mobile) {
      final searchTooltip = searchExpanded
          ? l10n.mediaListCollapseSearchTooltip
          : l10n.mediaListSearchFileNameTooltip;
      return AppMobileListHeader(
        leading: searchExpanded
            ? _MediaFileNameSearchField(
                search: filter.search,
                onSubmitted: (value) =>
                    _applyFilter(ref, filter.copyWith(search: value)),
              )
            : AppMobileHeaderText(countLabel: l10n.mediaListTotalItems(total)),
        actions: <Widget>[
          AppGlassFilterIconButton(
            summary: filter.triggerLabel(l10n),
            isActive: filter.hasActiveFilters,
            onPressed: () => _openMobileFilterDrawer(
              context,
              filter: filter,
              libraries: libraries,
              ref: ref,
            ),
          ),
          if (!searchExpanded) ...[
            _buildSortButton(context, ref, filter: filter),
            AppGlassIconButton(
              tooltip: isInitialLoading
                  ? l10n.mediaListRefreshing
                  : l10n.commonRefresh,
              icon: Icons.refresh_rounded,
              onPressed: isInitialLoading ? null : refresh,
            ),
          ],
          AppGlassIconButton(
            tooltip: searchTooltip,
            semanticLabel: searchTooltip,
            icon: searchExpanded ? Icons.close_rounded : Icons.search_rounded,
            foregroundColor: searchExpanded || filter.hasSearch
                ? Theme.of(context).colorScheme.primary
                : null,
            onPressed: onToggleSearchExpanded,
          ),
        ],
        filterUpdate: filterUpdate,
        hasPreviousFilterItems: hasItems,
        onRetryFilter: retryFilter,
      );
    }

    final totalText = hasSelection
        ? l10n.mediaListTotalItemsWithSelection(total, selectionCount)
        : l10n.mediaListTotalItems(total);
    final selectedLibrary = libraries
        .where((library) => library.id == filter.libraryId)
        .firstOrNull;
    final selectedLibraryId = selectedLibrary?.id;
    final libraryNames = <int, String>{
      for (final library in libraries) library.id: library.name,
    };
    final libraryIds = <int?>[null, ...libraryNames.keys];

    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.appSpacing.sm,
        children: [
          AppGlassSegmentedStrip<MediaBrowseKindFilter?>(
            items: [
              AppSegmentedItem<MediaBrowseKindFilter?>(
                value: null,
                label: l10n.mediaListFilterAll,
              ),
              AppSegmentedItem<MediaBrowseKindFilter?>(
                value: MediaListItemKind.jav,
                label: l10n.mediaListKindJav,
              ),
              AppSegmentedItem<MediaBrowseKindFilter?>(
                value: MediaListItemKind.video,
                label: MediaListItemKind.video.labelWith(l10n: l10n),
              ),
              AppSegmentedItem<MediaBrowseKindFilter?>(
                value: MediaListItemKind.unmatched,
                label: l10n.mediaManagementKindUnmatched,
              ),
            ],
            selected: filter.kind,
            onChanged: (value) => _applyFilter(
              ref,
              filter.copyWith(kind: value, resetKind: value == null),
            ),
          ),
          AppGlassFilterPopoverPill(
            label: selectedLibrary?.name ?? l10n.filterPillLibrary,
            active: selectedLibraryId != null,
            width: AppGlassPopover.compactWidth,
            scrollable: libraries.length > 6,
            contentBuilder: (context, close) => AppFilterOptionSection<int?>(
              title: l10n.mediaListFilterSectionLibrary,
              options: libraryIds,
              selectedValue: selectedLibraryId,
              labelBuilder: (id) => id == null
                  ? l10n.mediaListFilterAllLibraries
                  : libraryNames[id] ?? '',
              onSelected: (value) {
                _applyFilter(ref, filter.copyWith(libraryId: value));
                close();
              },
            ),
          ),
          AppGlassFilterPopoverPill(
            label:
                filter.thumbnailGenerationState?.labelWith(l10n: l10n) ??
                l10n.filterPillThumbnail,
            active: filter.thumbnailGenerationState != null,
            width: AppGlassPopover.compactWidth,
            contentBuilder: (context, close) =>
                AppFilterOptionSection<MediaBrowseThumbnailGenerationFilter?>(
                  title: l10n.mediaListFilterSectionThumbnail,
                  options: const [
                    null,
                    ...MediaBrowseThumbnailGenerationFilter.values,
                  ],
                  selectedValue: filter.thumbnailGenerationState,
                  labelBuilder: (value) =>
                      value?.labelWith(l10n: l10n) ?? l10n.mediaListFilterAll,
                  onSelected: (value) {
                    _applyFilter(
                      ref,
                      filter.copyWith(thumbnailGenerationState: value),
                    );
                    close();
                  },
                ),
          ),
          AppGlassInlineSearchField(
            value: filter.search,
            hintText: l10n.mediaListSearchFileNameHint,
            clearTooltip: l10n.baseClearSearch,
            onSubmitted: (value) =>
                _applyFilter(ref, filter.copyWith(search: value.trim())),
          ),
          if (filter.hasActiveFilters)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: () => _resetFilter(ref),
            ),
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(label: totalText),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppGlassHeaderGroup(
            children: <Widget>[
              _buildSortButton(context, ref, filter: filter),
              if (canLoadAll)
                AppGlassHeaderButton(
                  icon: Icons.keyboard_double_arrow_down_rounded,
                  label: l10n.sharedLoadAllWithProgress(
                    loadedIds.length,
                    total,
                  ),
                  tooltip: l10n.sharedLoadAllTooltip,
                  enabled: !busy,
                  onTap: () => _openLoadAllMedia(context, ref),
                ),
              if (hasItems)
                AppGlassHeaderButton(
                  icon: Icons.check_circle_outline,
                  label: l10n.mediaListEnterSelection,
                  enabled: !busy,
                  onTap: selection.enterSelection,
                ),
            ],
          ),
          SizedBox(width: context.appSpacing.xs),
          AppGlassIconButton(
            tooltip: isInitialLoading
                ? l10n.mediaListRefreshing
                : l10n.commonRefresh,
            icon: Icons.refresh_rounded,
            onPressed: isInitialLoading ? null : refresh,
          ),
        ],
      ),
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: retryFilter,
    );
  }
}

/// 筛选面板内的分节：归属 / 媒体库 / 缩略图。
class MediaBrowseFilterSectionGroup extends StatelessWidget {
  const MediaBrowseFilterSectionGroup({
    super.key,
    required this.filterState,
    required this.libraries,
    required this.onChanged,
  });

  final MediaBrowseFilterState filterState;
  final List<MediaLibraryDto> libraries;
  final ValueChanged<MediaBrowseFilterState> onChanged;

  static const List<MediaBrowseThumbnailGenerationFilter?>
  _thumbnailGenerationOrder = [
    null,
    MediaBrowseThumbnailGenerationFilter.pending,
    MediaBrowseThumbnailGenerationFilter.retryWait,
    MediaBrowseThumbnailGenerationFilter.terminal,
    MediaBrowseThumbnailGenerationFilter.succeeded,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final selectedLibraryId =
        libraries.any((library) => library.id == filterState.libraryId)
        ? filterState.libraryId
        : null;
    final kindOptions = <(String, MediaBrowseKindFilter)>[
      (l10n.mediaListFilterAll, null),
      (l10n.mediaListKindJav, MediaListItemKind.jav),
      (MediaListItemKind.video.labelWith(l10n: l10n), MediaListItemKind.video),
      (l10n.mediaManagementKindUnmatched, MediaListItemKind.unmatched),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterChoiceSection<MediaBrowseKindFilter?>(
          title: l10n.mediaListFilterSectionSource,
          items: [
            for (final (label, kind) in kindOptions)
              AppSegmentedItem<MediaBrowseKindFilter?>(
                label: label,
                value: kind,
              ),
          ],
          selected: filterState.kind,
          onChanged: (value) => onChanged(
            filterState.copyWith(kind: value, resetKind: value == null),
          ),
        ),
        SizedBox(height: spacing.lg),
        AppFilterChoiceSection<int?>(
          title: l10n.mediaListFilterSectionLibrary,
          items: [
            AppSegmentedItem<int?>(
              value: null,
              label: l10n.mediaListFilterAllLibraries,
            ),
            for (final library in libraries)
              AppSegmentedItem<int?>(value: library.id, label: library.name),
          ],
          selected: selectedLibraryId,
          onChanged: (value) =>
              onChanged(filterState.copyWith(libraryId: value)),
        ),
        SizedBox(height: spacing.lg),
        AppFilterChoiceSection<MediaBrowseThumbnailGenerationFilter?>(
          title: l10n.mediaListFilterSectionThumbnail,
          items: [
            for (final filter in _thumbnailGenerationOrder)
              AppSegmentedItem<MediaBrowseThumbnailGenerationFilter?>(
                value: filter,
                label: filter?.labelWith(l10n: l10n) ?? l10n.mediaListFilterAll,
              ),
          ],
          selected: filterState.thumbnailGenerationState,
          onChanged: (value) =>
              onChanged(filterState.copyWith(thumbnailGenerationState: value)),
        ),
      ],
    );
  }
}

class _MediaListMobileFilterDrawerContent extends StatefulWidget {
  const _MediaListMobileFilterDrawerContent({
    required this.initial,
    required this.libraries,
    required this.onChanged,
  });

  final MediaBrowseFilterState initial;
  final List<MediaLibraryDto> libraries;
  final ValueChanged<MediaBrowseFilterState> onChanged;

  @override
  State<_MediaListMobileFilterDrawerContent> createState() =>
      _MediaListMobileFilterDrawerContentState();
}

class _MediaListMobileFilterDrawerContentState
    extends State<_MediaListMobileFilterDrawerContent> {
  late MediaBrowseFilterState _local = widget.initial;

  void _apply(MediaBrowseFilterState next) {
    setState(() => _local = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return AppMobileFilterDrawerScaffold(
      footer: AppGlassFilterFooter(
        isDefault: !_local.hasActiveFilters,
        onReset: () => _apply(_local.resetFilters()),
      ),
      child: MediaBrowseFilterSectionGroup(
        filterState: _local,
        libraries: widget.libraries,
        onChanged: _apply,
      ),
    );
  }
}

/// 文件名搜索固定回车提交，避免每次输入都触发带前导通配符的分页计数查询。
class _MediaFileNameSearchField extends StatefulWidget {
  const _MediaFileNameSearchField({
    required this.search,
    required this.onSubmitted,
  });

  final String search;
  final ValueChanged<String> onSubmitted;

  @override
  State<_MediaFileNameSearchField> createState() =>
      _MediaFileNameSearchFieldState();
}

class _MediaFileNameSearchFieldState extends State<_MediaFileNameSearchField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.search);
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant _MediaFileNameSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search &&
        _controller.text != widget.search) {
      _controller.value = TextEditingValue(
        text: widget.search,
        selection: TextSelection.collapsed(offset: widget.search.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit(String value) {
    final normalized = value.trim();
    if (_controller.text != normalized) {
      _controller.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(offset: normalized.length),
      );
    }
    widget.onSubmitted(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final formTokens = context.appFormTokens;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) => AppTextField(
        controller: _controller,
        focusNode: _focusNode,
        hintText: l10n.mediaListSearchFileNameHint,
        textInputAction: TextInputAction.search,
        height: formTokens.compactFieldHeight,
        borderRadius: context.appRadius.smBorder,
        contentPadding: EdgeInsets.symmetric(
          horizontal: formTokens.fieldHorizontalPadding,
        ),
        prefix: Icon(
          Icons.search_rounded,
          size: context.appComponentTokens.iconSizeSm,
          color: context.appTextPalette.muted,
        ),
        suffix: value.text.isEmpty
            ? null
            : AppIconButton(
                tooltip: l10n.baseClearSearch,
                semanticLabel: l10n.baseClearSearch,
                icon: const Icon(Icons.close_rounded),
                size: AppIconButtonSize.mini,
                onPressed: () {
                  _controller.clear();
                  widget.onSubmitted('');
                },
              ),
        tightSuffix: true,
        onFieldSubmitted: _submit,
      ),
    );
  }
}
