import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_filter_sections.dart';
import 'package:sakuramedia/features/actors/widgets/actor_list_controls.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/actors/widgets/actor_taste_recommendation_rail.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/home/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_paged_list_shell.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 女优列表双端共享页：桌面固定顶栏+玻璃浮层筛选，移动吸顶顶栏+底部抽屉筛选。
class ActorsPage extends ConsumerStatefulWidget {
  const ActorsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<ActorsPage> createState() => _ActorsPageState();
}

class _ActorsPageState extends ConsumerState<ActorsPage> {
  static const _desktopScope = 'desktop:actors:list';
  static const _mobileScope = 'mobile:actors:list';

  late final ScrollController _scrollController;
  late final TextEditingController _searchController;
  final GlobalKey _listHeaderKey = GlobalKey();
  bool _searchExpanded = false;

  String get _scope => widget.mobile ? _mobileScope : _desktopScope;

  bool get _canAutoLoadMore =>
      ref.read(actorSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
      false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _searchController = TextEditingController(
      text: ref.read(actorSummaryProvider(_scope)).value?.filter.query ?? '',
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMore() =>
      ref.read(actorSummaryProvider(_scope).notifier).loadMore();

  void _applyFilter(ActorFilterState nextState) {
    final current = ref.read(actorSummaryProvider(_scope)).value?.filter;
    if (current == nextState) {
      return;
    }
    if ((nextState.query ?? '').isEmpty && _searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    _scrollToStart();
    ref.read(actorSummaryProvider(_scope).notifier).applyFilter(nextState);
  }

  void _applySearchQuery(String value) {
    final current =
        ref.read(actorSummaryProvider(_scope)).value?.filter ??
        ActorFilterState.initial;
    _applyFilter(current.withSearchQuery(value));
  }

  void _toggleSearch() => setState(() => _searchExpanded = !_searchExpanded);

  void _resetFilters() {
    final current =
        ref.read(actorSummaryProvider(_scope)).value?.filter ??
        ActorFilterState.initial;
    _applyFilter(current.resetFilters());
  }

  void _retryFilter() =>
      ref.read(actorSummaryProvider(_scope).notifier).retryFilter();

  void _scrollToStart() {
    if (!_scrollController.hasClients) {
      return;
    }
    if (widget.mobile && _listHeaderKey.currentContext != null) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
      return;
    }
    _scrollController.jumpTo(_scrollController.position.minScrollExtent);
  }

  Future<void> _refresh() async {
    await Future.wait<void>([
      ref.read(actorSummaryProvider(_scope).notifier).refresh(),
      ref.read(tasteProfileProvider.notifier).refresh(),
    ]);
  }

  Future<void> _toggleSubscription(int actorId) async {
    final result = await ref
        .read(actorSummaryProvider(_scope).notifier)
        .toggleSubscription(actorId);
    if (!mounted) return;
    showActorSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  Future<void> _openMobileFilterDrawer() async {
    final current =
        ref.read(actorSummaryProvider(_scope)).value?.filter ??
        ActorFilterState.initial;
    await showMobileActorFilterDrawer(
      context,
      current: current,
      onChanged: _applyFilter,
    );
  }

  void _openActorDetail(int actorId) {
    context.push(
      AppPaths.actorDetail(actorId, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopActorsPath,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(actorSummaryProvider(_scope));
    final snapshot = pagedViewSnapshot(
      summaryAsync,
      (summary) => summary.paged,
    );
    final summary = summaryAsync.value;
    final filter = summary?.filter ?? ActorFilterState.initial;
    final updatingIds = summary?.subscriptionUpdatingActorIds ?? const <int>{};
    final mobile = widget.mobile;

    return MoviePagedListShell(
      mobile: mobile,
      pinned: mobile,
      scrollController: _scrollController,
      headerKey: _listHeaderKey,
      scrollStorageKey: PageStorageKey<String>(_scope),
      surfaceColor: mobile
          ? context.appColors.surfaceCard.withValues(alpha: 0.9)
          : null,
      leading: mobile
          ? AppMobilePageTitle(
              title: AppLocalizations.of(context).routeActorsTitle,
            )
          : null,
      header: mobile
          ? _buildMobileHeader(context, snapshot, filter)
          : _buildDesktopHeader(context, snapshot, filter),
      isFilterLoading: snapshot.filterUpdate.isLoading,
      hasPreviousItems: snapshot.items.isNotEmpty,
      canLoadMore: () => _canAutoLoadMore,
      onLoadMore: _loadMore,
      onRefresh: _refresh,
      slivers: _buildListSlivers(
        context,
        snapshot: snapshot,
        filter: filter,
        updatingIds: updatingIds,
      ),
    );
  }

  Widget _buildSearchToggle(
    BuildContext context, {
    required bool isActive,
    required String tooltip,
  }) {
    return AppGlassIconButton(
      icon: Icons.search_rounded,
      tooltip: tooltip,
      semanticLabel: tooltip,
      foregroundColor: isActive ? Theme.of(context).colorScheme.primary : null,
      onPressed: _toggleSearch,
    );
  }

  String _formatActorNumericRange(
    String title,
    int? min,
    int? max,
    String suffix,
  ) {
    if (min != null && max != null) return '$title: $min ~ $max$suffix';
    if (min != null) return '$title: ≥ $min$suffix';
    return '$title: ≤ $max$suffix';
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
  ) {
    final l10n = AppLocalizations.of(context);
    final totalLabel = l10n.actorListTotalCount(snapshot.total);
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
              _applyFilter(filter.copyWith(gender: ActorGender.all)),
        ),
      if (hasAge)
        AppGlassActiveFilterChip(
          label: _formatActorNumericRange(
            l10n.widgetActorAgeLabel,
            filter.ageMin,
            filter.ageMax,
            l10n.widgetActorAgeUnit,
          ),
          onRemove: () =>
              _applyFilter(filter.copyWith(ageMin: null, ageMax: null)),
        ),
      if (hasHeight)
        AppGlassActiveFilterChip(
          label: _formatActorNumericRange(
            l10n.widgetActorHeightLabel,
            filter.heightMin,
            filter.heightMax,
            ' cm',
          ),
          onRemove: () =>
              _applyFilter(filter.copyWith(heightMin: null, heightMax: null)),
        ),
      if (filter.cups.isNotEmpty)
        AppGlassActiveFilterChip(
          label: '${l10n.widgetActorCupLabel}: ${filter.cups.join(', ')}',
          onRemove: () => _applyFilter(filter.copyWith(cups: const <String>[])),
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
                _applyFilter(filter.copyWith(subscriptionStatus: value)),
          ),
          AppGlassFilterPill(
            label: l10n.widgetActorFilterHasPlayable,
            active: filter.hasPlayableMovies,
            onTap: () => _applyFilter(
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
            onReset: () => _applyFilter(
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
              onChanged: _applyFilter,
            ),
          ),
          AppGlassInlineSearchField(
            value: filter.query ?? '',
            hintText: l10n.widgetActorSearchHint,
            clearTooltip: l10n.widgetActorClearSearch,
            onChanged: _applySearchQuery,
          ),
          if (filter.hasActiveFilters && profileCount == 0)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: _resetFilters,
            ),
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(label: totalLabel),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[_buildSortButton(context, filter, mobile: false)],
      ),
      secondaryBar: secondaryChips.isEmpty
          ? null
          : AppGlassActiveFilterBar(
              chips: secondaryChips,
              onResetAll: _resetFilters,
            ),
      filterUpdate: snapshot.filterUpdate,
      hasPreviousFilterItems: snapshot.items.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  Widget _buildSortButton(
    BuildContext context,
    ActorFilterState filter, {
    required bool mobile,
  }) {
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
          : (field, direction, _) => _applyFilter(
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

  Widget _buildMobileHeader(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
  ) {
    final l10n = AppLocalizations.of(context);
    final searchToggle = _buildSearchToggle(
      context,
      isActive: _searchExpanded || filter.query != null,
      tooltip: _searchExpanded
          ? l10n.actorSearchCollapseTooltip
          : l10n.actorSearchTooltip,
    );
    return AppMobileListHeader(
      leading: _searchExpanded
          ? ActorListSearchField(
              controller: _searchController,
              onChanged: _applySearchQuery,
            )
          : AppMobileHeaderText(
              title: l10n.actorListAllTitle,
              countLabel: l10n.actorListTotalCount(snapshot.total),
            ),
      actions: _searchExpanded
          ? <Widget>[searchToggle]
          : <Widget>[
              AppGlassFilterIconButton(
                summary: filter.triggerLabel(l10n),
                isActive: filter.hasActiveFilters,
                onPressed: _openMobileFilterDrawer,
              ),
              _buildSortButton(context, filter, mobile: true),
              searchToggle,
            ],
      filterUpdate: snapshot.filterUpdate,
      hasPreviousFilterItems: snapshot.items.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  List<Widget> _buildListSlivers(
    BuildContext context, {
    required PagedViewSnapshot<ActorListItemDto> snapshot,
    required ActorFilterState filter,
    required Set<int> updatingIds,
  }) {
    final l10n = AppLocalizations.of(context);
    final items = snapshot.items;
    final initialErrorMessage = snapshot.initialError != null
        ? l10n.errorActorListLoadFailed
        : null;
    return <Widget>[
      if (!filter.hasActiveFilters)
        SliverToBoxAdapter(
          child: ActorTasteRecommendationRail(onActorTap: _openActorDetail),
        ),
      SliverMainAxisGroup(
        slivers: <Widget>[
          if (!snapshot.filterUpdate.hasFailed || items.isNotEmpty)
            AppSkeletonizer.sliver(
              enabled: snapshot.isInitialLoading,
              child: ActorSummarySliver(
                items: snapshot.isInitialLoading
                    ? actorListItemPlaceholders(count: 24)
                    : items,
                errorMessage: initialErrorMessage,
                onErrorRetry: () =>
                    ref.read(actorSummaryProvider(_scope).notifier).reload(),
                onActorTap: (actor) => _openActorDetail(actor.id),
                onActorSubscriptionTap: (actor) =>
                    _toggleSubscription(actor.id),
                isActorSubscriptionUpdating: (actor) =>
                    updatingIds.contains(actor.id),
                emptyMessage: !filter.hasActiveFilters
                    ? l10n.actorListEmpty
                    : l10n.actorListEmptyFiltered,
              ),
            ),
          PagedLoadMoreFooterSliver(
            watchFooter: (ref) => ref.watch(
              actorSummaryProvider(_scope).select(
                (state) => pagedLoadMoreFooterSnapshot(state.value?.paged),
              ),
            ),
            onLoadMore: (ref) => _loadMore(),
          ),
        ],
      ),
    ];
  }
}
