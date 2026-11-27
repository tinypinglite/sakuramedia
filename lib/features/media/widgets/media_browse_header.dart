import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/configuration/data/dto/media_library_dto.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 媒体列表页头：普通态（筛选 / 总数 / 排序 / 刷新 / 搜索）与双端多选态。
class MediaBrowseHeader extends ConsumerWidget {
  const MediaBrowseHeader({
    super.key,
    required this.keyPrefix,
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

  final String keyPrefix;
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
    unawaited(ref.read(mediaBrowseProvider.notifier).applyFilterState(next));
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
      drawerKey: Key('$keyPrefix-filter-drawer'),
      heightFactor: 0.8,
      builder: (_) => _MediaListMobileFilterDrawerContent(
        initial: filter,
        libraries: libraries,
        onChanged: (next) => _applyFilter(ref, next),
        scrollViewKey: Key('$keyPrefix-filter-scroll-view'),
      ),
    );
  }

  Widget _buildSortButton(
    BuildContext context,
    WidgetRef ref, {
    required MediaBrowseFilterState filter,
    required bool useDrawer,
    required bool glassGrouped,
    required bool iconOnly,
    required Key triggerKey,
    Key? panelKey,
    Key? drawerKey,
  }) {
    final l10n = AppLocalizations.of(context);
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final effective = statsEnabled ? filter : filter.withoutStatsFeatures();
    return AppSortMenuButton<MediaBrowseSortField>(
      fields: visibleMediaBrowseSortFields(statsEnabled: statsEnabled),
      selectedField: effective.sortField,
      fieldLabelBuilder: (value) => value.labelWith(l10n: l10n),
      onFieldChanged: (value) =>
          _applyFilter(ref, effective.copyWith(sortField: value)),
      selectedDirection: effective.sortDirection,
      onDirectionChanged: (value) =>
          _applyFilter(ref, effective.copyWith(sortDirection: value)),
      allowDefaultOption: true,
      defaultOptionLabel: l10n.widgetMediaSortDefault,
      directionVisibleWhen: (field) => field != null,
      useDrawer: useDrawer,
      glassGrouped: glassGrouped,
      iconOnly: iconOnly,
      triggerKey: triggerKey,
      panelKey: panelKey,
      drawerKey: drawerKey,
      fieldKeyBuilder: (value) => Key('$keyPrefix-sort-field-${value.name}'),
      directionKeyBuilder: (value) =>
          Key('$keyPrefix-sort-direction-${value.name}'),
      defaultOptionKey: Key('$keyPrefix-sort-default'),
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
    final total = currentState?.paged.total ?? 0;
    final selectionCount = selection.selectedCount;
    final hasSelection = selectionCount > 0;
    final hasItems =
        currentState != null && currentState.paged.items.isNotEmpty;
    final filter = currentState?.filter ?? MediaBrowseFilterState.initial;
    final isInitialLoading = asyncState.isLoading && !asyncState.hasValue;
    final loadedIds =
        currentState?.paged.items
            .map((item) => item.id)
            .toList(growable: false) ??
        const <int>[];
    final allLoadedSelected = selection.isAllSelected(loadedIds);
    final filterUpdate =
        currentState?.paged.filterUpdate ?? const FilterUpdateState.idle();
    void retryFilter() =>
        unawaited(ref.read(mediaBrowseProvider.notifier).retryFilter());
    void refresh() => unawaited((onRefresh ?? () => _defaultRefresh(ref))());

    if (selection.active) {
      if (mobile) {
        return AppMobileSelectionHeader(
          key: Key('$keyPrefix-selection-header'),
          selectionLabel: l10n.mediaListSelectedItems(selectionCount),
          exitKey: Key('$keyPrefix-exit-selection-button'),
          onExitSelection: selection.exitSelection,
          selectAllKey: Key('$keyPrefix-select-all-button'),
          selectAllTooltip: allLoadedSelected
              ? l10n.mediaListClearSelectAllLoaded
              : l10n.mediaListSelectAllLoaded,
          onToggleAll: !hasItems || busy
              ? null
              : () => selection.toggleSelectAll(loadedIds),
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
        countKey: Key('$keyPrefix-selection-count-text'),
        selectAllLabel: allLoadedSelected
            ? l10n.mediaListClearSelectAllLoaded
            : l10n.mediaListSelectAllLoaded,
        selectAllKey: Key('$keyPrefix-select-all-button'),
        onToggleAll: !hasItems || busy
            ? null
            : () => selection.toggleSelectAll(loadedIds),
        actions: <AppGlassSelectionAction>[
          if (hasSelection)
            AppGlassSelectionAction(
              key: Key('$keyPrefix-batch-transfer-button'),
              label: l10n.mediaListBatchTransfer(selectionCount),
              icon: Icons.drive_file_move_outline,
              onTap: busy ? null : onBatchTransfer,
            ),
          if (hasSelection && canResetThumbnails)
            AppGlassSelectionAction(
              key: Key('$keyPrefix-batch-reset-thumbnails-button'),
              label: l10n.mediaListBatchResetThumbnailsCount(
                resetLabel,
                selectionCount,
              ),
              icon: Icons.refresh_rounded,
              onTap: busy ? null : onBatchResetThumbnails,
            ),
          if (hasSelection)
            AppGlassSelectionAction(
              key: Key('$keyPrefix-batch-delete-button'),
              label: l10n.mediaListBatchDelete(selectionCount),
              icon: Icons.delete_outline_rounded,
              foregroundColor: context.appTextPalette.error,
              onTap: busy ? null : onBatchDelete,
            ),
        ],
        exitKey: Key('$keyPrefix-exit-selection-button'),
        onExitSelection: busy ? null : selection.exitSelection,
      );
    }

    final searchTooltip = searchExpanded
        ? l10n.mediaListCollapseSearchTooltip
        : l10n.mediaListSearchFileNameTooltip;
    final searchToggle = AppGlassIconButton(
      key: Key('$keyPrefix-search-toggle'),
      tooltip: searchTooltip,
      semanticLabel: searchTooltip,
      icon: searchExpanded ? Icons.close_rounded : Icons.search_rounded,
      foregroundColor: searchExpanded || filter.hasSearch
          ? Theme.of(context).colorScheme.primary
          : null,
      onPressed: onToggleSearchExpanded,
    );
    final searchField = _MediaFileNameSearchField(
      fieldKey: Key('$keyPrefix-search-field'),
      clearButtonKey: Key('$keyPrefix-search-clear'),
      search: filter.search,
      onSubmitted: (value) => _applyFilter(ref, filter.copyWith(search: value)),
    );

    if (mobile) {
      return AppMobileListHeader(
        key: Key('$keyPrefix-header'),
        leading: searchExpanded
            ? searchField
            : AppMobileHeaderText(
                key: Key('$keyPrefix-total-text'),
                countLabel: l10n.mediaListTotalItems(total),
              ),
        actions: <Widget>[
          AppGlassFilterIconButton(
            key: Key('$keyPrefix-filter-trigger'),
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
            _buildSortButton(
              context,
              ref,
              filter: filter,
              useDrawer: true,
              glassGrouped: false,
              iconOnly: true,
              triggerKey: Key('$keyPrefix-sort-trigger'),
              drawerKey: Key('$keyPrefix-sort-drawer'),
            ),
            AppGlassIconButton(
              key: Key('$keyPrefix-refresh-button'),
              tooltip: isInitialLoading
                  ? l10n.mediaListRefreshing
                  : l10n.commonRefresh,
              icon: Icons.refresh_rounded,
              onPressed: isInitialLoading ? null : refresh,
            ),
          ],
          searchToggle,
        ],
        filterUpdate: filterUpdate,
        hasPreviousFilterItems: hasItems,
        onRetryFilter: retryFilter,
      );
    }

    final totalText = hasSelection
        ? l10n.mediaListTotalItemsWithSelection(total, selectionCount)
        : l10n.mediaListTotalItems(total);
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('media-management-filter-panel'),
        scrollable: true,
        isDefault: !filter.hasActiveFilters,
        onReset: () => _resetFilter(ref),
        triggerKey: const Key('media-management-filter-trigger'),
        label: filter.triggerLabel(l10n),
        tooltip: l10n.mediaListFilterTooltip,
        info: <Widget>[
          AppGlassHeaderText(
            key: const Key('media-management-total-text'),
            label: totalText,
          ),
        ],
        panelBuilder: (context) => MediaBrowseFilterSectionGroup(
          filterState: filter,
          libraries: libraries,
          onChanged: (next) => _applyFilter(ref, next),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: searchExpanded
            ? <Widget>[
                SizedBox(width: 360, child: searchField),
                SizedBox(width: context.appSpacing.sm),
                searchToggle,
              ]
            : <Widget>[
                AppGlassHeaderGroup(
                  children: <Widget>[
                    _buildSortButton(
                      context,
                      ref,
                      filter: filter,
                      useDrawer: false,
                      glassGrouped: true,
                      iconOnly: false,
                      triggerKey: const Key('media-management-sort-trigger'),
                      panelKey: const Key('media-management-sort-panel'),
                    ),
                    if (hasItems)
                      AppGlassHeaderButton(
                        key: const Key(
                          'media-management-enter-selection-button',
                        ),
                        icon: Icons.check_circle_outline,
                        label: l10n.mediaListEnterSelection,
                        enabled: !busy,
                        onTap: selection.enterSelection,
                      ),
                  ],
                ),
                SizedBox(width: context.appSpacing.xs),
                AppGlassIconButton(
                  key: const Key('media-management-refresh-button'),
                  tooltip: isInitialLoading
                      ? l10n.mediaListRefreshing
                      : l10n.commonRefresh,
                  icon: Icons.refresh_rounded,
                  onPressed: isInitialLoading ? null : refresh,
                ),
                SizedBox(width: context.appSpacing.xs),
                searchToggle,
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
    final kindOptions = <(String, MediaBrowseKindFilter, Key)>[
      (l10n.mediaListFilterAll, null, const Key('media-kind-all')),
      (
        l10n.mediaListKindJav,
        MediaListItemKind.jav,
        const Key('media-kind-jav'),
      ),
      (
        MediaListItemKind.video.labelWith(l10n: l10n),
        MediaListItemKind.video,
        const Key('media-kind-video'),
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterChoiceSection<MediaBrowseKindFilter?>(
          title: l10n.mediaListFilterSectionSource,
          controlKey: const Key('media-kind-filter-control'),
          items: [
            for (final (label, kind, itemKey) in kindOptions)
              AppSegmentedItem<MediaBrowseKindFilter?>(
                key: itemKey,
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
          controlKey: const Key('media-library-filter-control'),
          items: [
            AppSegmentedItem<int?>(
              value: null,
              label: l10n.mediaListFilterAllLibraries,
              key: const Key('media-library-filter-all'),
            ),
            for (final library in libraries)
              AppSegmentedItem<int?>(
                value: library.id,
                label: library.name,
                key: Key('media-library-filter-${library.id}'),
              ),
          ],
          selected: selectedLibraryId,
          onChanged: (value) =>
              onChanged(filterState.copyWith(libraryId: value)),
        ),
        SizedBox(height: spacing.lg),
        AppFilterChoiceSection<MediaBrowseThumbnailGenerationFilter?>(
          title: l10n.mediaListFilterSectionThumbnail,
          controlKey: const Key('media-thumbnail-generation-filter-control'),
          items: [
            for (final filter in _thumbnailGenerationOrder)
              AppSegmentedItem<MediaBrowseThumbnailGenerationFilter?>(
                value: filter,
                label: filter?.labelWith(l10n: l10n) ?? l10n.mediaListFilterAll,
                key: Key(
                  'media-thumbnail-generation-filter-${filter?.name ?? 'all'}',
                ),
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
    required this.scrollViewKey,
  });

  final MediaBrowseFilterState initial;
  final List<MediaLibraryDto> libraries;
  final ValueChanged<MediaBrowseFilterState> onChanged;
  final Key scrollViewKey;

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
      scrollViewKey: widget.scrollViewKey,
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
    required this.fieldKey,
    required this.clearButtonKey,
    required this.search,
    required this.onSubmitted,
  });

  final Key fieldKey;
  final Key clearButtonKey;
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
        fieldKey: widget.fieldKey,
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
                key: widget.clearButtonKey,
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
