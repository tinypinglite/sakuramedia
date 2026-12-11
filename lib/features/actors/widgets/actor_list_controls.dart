import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/filter_update_state.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_filter_sections.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 女优列表就地展开的搜索输入框：插入即自动聚焦，有内容时显示清空按钮。
class ActorListSearchField extends StatefulWidget {
  const ActorListSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hintText,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hintText;

  @override
  State<ActorListSearchField> createState() => _ActorListSearchFieldState();
}

class _ActorListSearchFieldState extends State<ActorListSearchField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleControllerChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppTextField(
      controller: widget.controller,
      focusNode: _focusNode,
      hintText: widget.hintText ?? l10n.widgetActorSearchHint,
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.appFormTokens.fieldHorizontalPadding,
        vertical: context.appSpacing.sm,
      ),
      tightSuffix: true,
      suffix: widget.controller.text.isEmpty
          ? null
          : AppIconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.widgetActorClearSearch,
              semanticLabel: l10n.widgetActorClearSearch,
              size: AppIconButtonSize.mini,
              onPressed: () {
                widget.controller.clear();
                widget.onChanged('');
              },
            ),
      onChanged: widget.onChanged,
    );
  }
}

/// 桌面端女优列表玻璃顶栏（筛选胶囊、搜索、排序与多选入口）。
class ActorListDesktopHeader extends StatelessWidget {
  const ActorListDesktopHeader({
    super.key,
    required this.total,
    required this.hasItems,
    required this.filter,
    required this.filterUpdate,
    required this.onApplyFilter,
    required this.onSearchQueryChanged,
    required this.onResetFilters,
    required this.onRetryFilter,
    required this.onEnterSelection,
  });

  final int total;
  final bool hasItems;
  final ActorFilterState filter;
  final FilterUpdateState filterUpdate;
  final ValueChanged<ActorFilterState> onApplyFilter;
  final ValueChanged<String> onSearchQueryChanged;
  final VoidCallback onResetFilters;
  final VoidCallback onRetryFilter;
  final VoidCallback onEnterSelection;

  String _formatNumericRange(String title, int? min, int? max, String suffix) {
    if (min != null && max != null) return '$title: $min ~ $max$suffix';
    if (min != null) return '$title: ≥ $min$suffix';
    return '$title: ≤ $max$suffix';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final totalLabel = l10n.actorListTotalCount(total);
    final hasAge = filter.ageMin != null || filter.ageMax != null;
    final hasHeight = filter.heightMin != null || filter.heightMax != null;
    final profileCount =
        (filter.gender != ActorGender.all ? 1 : 0) +
        (hasAge ? 1 : 0) +
        (hasHeight ? 1 : 0) +
        (filter.cups.isNotEmpty ? 1 : 0);

    final secondaryChips = <AppGlassActiveFilterChip>[
      if (filter.gender != ActorGender.all)
        AppGlassActiveFilterChip(
          label:
              '${l10n.widgetActorFilterGenderTitle}: ${filter.gender.label(l10n)}',
          onRemove: () =>
              onApplyFilter(filter.copyWith(gender: ActorGender.all)),
        ),
      if (hasAge)
        AppGlassActiveFilterChip(
          label: _formatNumericRange(
            l10n.widgetActorAgeLabel,
            filter.ageMin,
            filter.ageMax,
            l10n.widgetActorAgeUnit,
          ),
          onRemove: () =>
              onApplyFilter(filter.copyWith(ageMin: null, ageMax: null)),
        ),
      if (hasHeight)
        AppGlassActiveFilterChip(
          label: _formatNumericRange(
            l10n.widgetActorHeightLabel,
            filter.heightMin,
            filter.heightMax,
            ' cm',
          ),
          onRemove: () =>
              onApplyFilter(filter.copyWith(heightMin: null, heightMax: null)),
        ),
      if (filter.cups.isNotEmpty)
        AppGlassActiveFilterChip(
          label: '${l10n.widgetActorCupLabel}: ${filter.cups.join(', ')}',
          onRemove: () =>
              onApplyFilter(filter.copyWith(cups: const <String>[])),
        ),
    ];

    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.appSpacing.sm,
        children: [
          AppGlassSegmentedStrip<ActorSubscriptionStatus>(
            items: [
              for (final status in ActorSubscriptionStatus.values)
                AppSegmentedItem(value: status, label: status.label(l10n)),
            ],
            selected: filter.subscriptionStatus,
            onChanged: (value) =>
                onApplyFilter(filter.copyWith(subscriptionStatus: value)),
          ),
          AppGlassFilterPill(
            label: l10n.widgetActorFilterHasPlayable,
            active: filter.hasPlayableMovies,
            onTap: () => onApplyFilter(
              filter.copyWith(hasPlayableMovies: !filter.hasPlayableMovies),
            ),
          ),
          AppGlassFilterPopoverPill(
            icon: Icons.tune_rounded,
            label: l10n.filterPillProfile,
            active: profileCount > 0,
            badgeCount: profileCount,
            width: AppGlassPopover.defaultWidth,
            scrollable: true,
            showResetFooter: true,
            isDefault: profileCount == 0,
            onReset: () => onApplyFilter(
              filter.copyWith(
                gender: ActorGender.all,
                ageMin: null,
                ageMax: null,
                heightMin: null,
                heightMax: null,
                cups: const <String>[],
              ),
            ),
            contentBuilder: (context, _) => ActorProfileFilterSectionGroup(
              filterState: filter,
              onChanged: onApplyFilter,
            ),
          ),
          AppGlassInlineSearchField(
            value: filter.query ?? '',
            hintText: l10n.widgetActorSearchHint,
            clearTooltip: l10n.widgetActorClearSearch,
            onChanged: onSearchQueryChanged,
          ),
          if (filter.hasActiveFilters && profileCount == 0)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: onResetFilters,
            ),
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(label: totalLabel),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          ActorListSortButton(
            filter: filter,
            mobile: false,
            onApplyFilter: onApplyFilter,
          ),
          if (hasItems)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: onEnterSelection,
            ),
        ],
      ),
      secondaryBar: secondaryChips.isEmpty
          ? null
          : AppGlassActiveFilterBar(
              chips: secondaryChips,
              onResetAll: onResetFilters,
            ),
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: onRetryFilter,
    );
  }
}

/// 移动端女优列表吸顶顶栏（搜索展开、筛选抽屉、排序与多选入口）。
class ActorListMobileHeader extends StatelessWidget {
  const ActorListMobileHeader({
    super.key,
    required this.total,
    required this.hasItems,
    required this.filter,
    required this.filterUpdate,
    required this.searchExpanded,
    required this.searchController,
    required this.onToggleSearch,
    required this.onSearchQueryChanged,
    required this.onOpenFilterDrawer,
    required this.onApplyFilter,
    required this.onRetryFilter,
    required this.onEnterSelection,
  });

  final int total;
  final bool hasItems;
  final ActorFilterState filter;
  final FilterUpdateState filterUpdate;
  final bool searchExpanded;
  final TextEditingController searchController;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onSearchQueryChanged;
  final VoidCallback onOpenFilterDrawer;
  final ValueChanged<ActorFilterState> onApplyFilter;
  final VoidCallback onRetryFilter;
  final VoidCallback onEnterSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isSearchActive = searchExpanded || filter.query != null;
    final searchTooltip = searchExpanded
        ? l10n.actorSearchCollapseTooltip
        : l10n.actorSearchTooltip;
    final searchToggle = AppGlassIconButton(
      icon: Icons.search_rounded,
      tooltip: searchTooltip,
      semanticLabel: searchTooltip,
      foregroundColor: isSearchActive
          ? Theme.of(context).colorScheme.primary
          : null,
      onPressed: onToggleSearch,
    );

    return AppMobileListHeader(
      leading: searchExpanded
          ? ActorListSearchField(
              controller: searchController,
              onChanged: onSearchQueryChanged,
            )
          : AppMobileHeaderText(
              title: l10n.actorListAllTitle,
              countLabel: l10n.actorListTotalCount(total),
            ),
      actions: searchExpanded
          ? <Widget>[searchToggle]
          : <Widget>[
              AppGlassFilterIconButton(
                summary: filter.triggerLabel(l10n),
                isActive: filter.hasActiveFilters,
                onPressed: onOpenFilterDrawer,
              ),
              ActorListSortButton(
                filter: filter,
                mobile: true,
                onApplyFilter: onApplyFilter,
              ),
              AppGlassIconButton(
                icon: Icons.checklist_rounded,
                tooltip: l10n.baseSelect,
                semanticLabel: l10n.baseSelect,
                onPressed: hasItems ? onEnterSelection : null,
              ),
              searchToggle,
            ],
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: onRetryFilter,
    );
  }
}

/// 女优列表排序按钮（双端复用）。
class ActorListSortButton extends StatelessWidget {
  const ActorListSortButton({
    super.key,
    required this.filter,
    required this.mobile,
    required this.onApplyFilter,
  });

  final ActorFilterState filter;
  final bool mobile;
  final ValueChanged<ActorFilterState> onApplyFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = filter.isSearching;
    final relevance = filter.usesRelevanceSort;
    return AppSortMenuButton<ActorSortField>(
      fields: ActorSortField.values,
      selectedField: filter.sortField,
      fieldLabelBuilder: (value) => value.label(l10n),
      selectedDirection: filter.sortDirection,
      onSortChanged: searching
          ? null
          : (field, direction, _) => onApplyFilter(
              filter.copyWith(sortField: field!, sortDirection: direction),
            ),
      useDrawer: mobile,
      glassGrouped: !mobile,
      triggerLabel: relevance ? l10n.widgetActorSortRelevance : null,
      tooltip: relevance
          ? l10n.widgetActorSortRelevanceTooltip
          : (searching
                ? l10n.widgetActorSortDisabledWhileSearching
                : l10n.widgetActorSort),
    );
  }
}

/// 桌面端女优多选操作顶栏。
class ActorListDesktopSelectionHeader extends StatelessWidget {
  const ActorListDesktopSelectionHeader({
    super.key,
    required this.selectedCount,
    required this.visibleCount,
    required this.allSelected,
    required this.busy,
    required this.onToggleAll,
    required this.onExitSelection,
    required this.onMergeSelected,
    required this.onDeleteSelected,
  });

  final int selectedCount;
  final int visibleCount;
  final bool allSelected;
  final bool busy;
  final VoidCallback onToggleAll;
  final VoidCallback onExitSelection;
  final VoidCallback onMergeSelected;
  final VoidCallback onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppGlassSelectionHeader(
      selectionLabel: l10n.actorSelectionCount(selectedCount),
      selectAllLabel: allSelected
          ? l10n.widgetMovieDeselectAll
          : l10n.widgetMovieSelectAllWithCount(visibleCount),
      onToggleAll: (busy || visibleCount == 0) ? null : onToggleAll,
      onExitSelection: busy ? null : onExitSelection,
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          icon: Icons.call_merge_outlined,
          label: l10n.actorBatchMergeAction,
          foregroundColor: context.appTextPalette.accent,
          onTap: (selectedCount < 2 || busy) ? null : onMergeSelected,
        ),
        AppGlassSelectionAction(
          icon: Icons.delete_outline_rounded,
          label: l10n.commonDelete,
          foregroundColor: context.appTextPalette.error,
          onTap: (selectedCount == 0 || busy) ? null : onDeleteSelected,
        ),
      ],
    );
  }
}

/// 移动端女优多选操作底栏。
class ActorListMobileSelectionBottomBar extends StatelessWidget {
  const ActorListMobileSelectionBottomBar({
    super.key,
    required this.selectedCount,
    required this.busy,
    required this.onMergeSelected,
    required this.onDeleteSelected,
  });

  final int selectedCount;
  final bool busy;
  final VoidCallback onMergeSelected;
  final VoidCallback onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      actions: [
        AppButton(
          label: l10n.actorBatchMergeAction,
          icon: const Icon(Icons.call_merge_outlined),
          variant: AppButtonVariant.primary,
          onPressed: (selectedCount < 2 || busy) ? null : onMergeSelected,
        ),
        AppButton(
          label: l10n.commonDelete,
          icon: const Icon(Icons.delete_outline_rounded),
          variant: AppButtonVariant.danger,
          onPressed: (selectedCount == 0 || busy) ? null : onDeleteSelected,
        ),
      ],
    );
  }
}
