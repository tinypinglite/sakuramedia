import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/riverpod_page_cache_provider.dart';
import 'package:sakuramedia/app/riverpod_page_cache.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_list_item_dto.dart';
import 'package:sakuramedia/features/actors/presentation/actor_placeholders.dart';
import 'package:sakuramedia/features/actors/presentation/controllers/listing/actor_filter_state.dart';
import 'package:sakuramedia/features/actors/presentation/pages/mobile/actor_filter_drawer.dart';
import 'package:sakuramedia/features/actors/presentation/pages/shared/actor_filter_sections.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_summary_provider.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_summary_scope.dart';
import 'package:sakuramedia/features/actors/presentation/widgets/actor_taste_recommendation_rail.dart';
import 'package:sakuramedia/features/discovery/presentation/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_view_snapshot.dart';
import 'package:sakuramedia/features/shared/presentation/providers/stable_set_selection.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/domain/actors/actor_list_search_field.dart';
import 'package:sakuramedia/widgets/domain/actors/actor_sort_menu_button.dart';
import 'package:sakuramedia/widgets/domain/actors/actor_summary_grid.dart';

/// 女优列表双端共享页：桌面固定顶栏+玻璃浮层筛选，移动吸顶顶栏+底部抽屉筛选。
class ActorsPage extends ConsumerStatefulWidget {
  const ActorsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<ActorsPage> createState() => _ActorsPageState();
}

class _ActorsPageState extends ConsumerState<ActorsPage> {
  static const _desktopScope = ActorSummaryScope.desktop();
  static const _mobileScope = ActorSummaryScope.mobile();

  late final ScrollController _scrollController;
  late final TextEditingController _searchController;
  final GlobalKey _listHeaderKey = GlobalKey();
  RiverpodPageHandle? _pageCacheHandle;
  bool _searchExpanded = false;

  ActorSummaryScope get _scope => widget.mobile ? _mobileScope : _desktopScope;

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
    _pageCacheHandle = ref
        .read(riverpodPageCacheProvider)
        .obtain(
          key: _scope.cacheKey,
          resolveLinks: () {
            final link = ref
                .read(actorSummaryProvider(_scope).notifier)
                .cacheLink;
            return link == null ? const [] : [link];
          },
        );
  }

  @override
  void dispose() {
    _pageCacheHandle?.release();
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
    unawaited(
      ref.read(actorSummaryProvider(_scope).notifier).applyFilter(nextState),
    );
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
      unawaited(ref.read(actorSummaryProvider(_scope).notifier).retryFilter());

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
    if (!mounted) {
      return;
    }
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
    if (widget.mobile) {
      MobileRoutes.actorDetail(actorId: actorId).push(context);
      return;
    }
    DesktopRoutes.actorDetail(
      actorId: actorId,
      fallbackPath: desktopActorsPath,
    ).push(context);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(
      actorSummaryProvider(
        _scope,
      ).select((state) => pagedViewSnapshot(state, (summary) => summary.paged)),
    );
    final filter = ref.watch(
      actorSummaryProvider(
        _scope,
      ).select((state) => state.value?.filter ?? ActorFilterState.initial),
    );
    final subscriptionUpdating = ref.watch(
      actorSummaryProvider(_scope).select(
        (state) => StableSetSelection<int>(
          state.value?.subscriptionUpdatingActorIds ?? const <int>{},
        ),
      ),
    );

    if (widget.mobile) {
      return _buildMobile(context, snapshot, filter, subscriptionUpdating);
    }
    return _buildDesktop(context, snapshot, filter, subscriptionUpdating);
  }

  Widget _buildDesktop(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
    StableSetSelection<int> subscriptionUpdating,
  ) {
    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: AppFixedHeaderLayout(
        header: Column(
          key: const Key('actors-page'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDesktopHeader(context, snapshot, filter),
            SizedBox(height: context.appSpacing.lg),
          ],
        ),
        child: AppFilterResultLoadingOverlay(
          isLoading: snapshot.filterUpdate.isLoading,
          hasPreviousItems: snapshot.items.isNotEmpty,
          child: AppPagedLoadMoreScope(
            canLoadMore: () => _canAutoLoadMore,
            onLoadMore: _loadMore,
            child: CustomScrollView(
              key: const PageStorageKey<String>('desktop:actors:list'),
              controller: _scrollController,
              slivers: _buildListSlivers(
                context,
                snapshot: snapshot,
                filter: filter,
                subscriptionUpdating: subscriptionUpdating,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobile(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
    StableSetSelection<int> subscriptionUpdating,
  ) {
    return AppFilterResultLoadingOverlay(
      surfaceColor: context.appColors.surfaceCard.withValues(alpha: 0.9),
      protectedHeaderKey: _listHeaderKey,
      scrollController: _scrollController,
      isLoading: snapshot.filterUpdate.isLoading,
      hasPreviousItems: snapshot.items.isNotEmpty,
      child: AppPagedLoadMoreScope(
        canLoadMore: () => _canAutoLoadMore,
        onLoadMore: _loadMore,
        child: AppAdaptiveRefreshScrollView(
          key: const PageStorageKey<String>('mobile:actors:list'),
          onRefresh: _refresh,
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            AppPinnedSliverSection(
              key: const Key('mobile-actors-page'),
              headerKey: _listHeaderKey,
              before: <Widget>[
                SliverToBoxAdapter(
                  child: AppMobilePageTitle(
                    key: const Key('mobile-actors-large-title'),
                    title: AppLocalizations.of(context).routeActorsTitle,
                  ),
                ),
              ],
              header: _buildMobileHeader(context, snapshot, filter),
              headerBottomSpacing: context.appSpacing.md,
              after: _buildListSlivers(
                context,
                snapshot: snapshot,
                filter: filter,
                subscriptionUpdating: subscriptionUpdating,
                sliverGroupKey: const Key('mobile-actors-page'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
  ) {
    final l10n = AppLocalizations.of(context);
    final totalLabel = l10n.actorListTotalCount(snapshot.total);
    final searchToggle = AppGlassIconButton(
      key: const Key('actors-search-toggle'),
      tooltip: _searchExpanded
          ? l10n.actorSearchCollapseTooltip
          : l10n.actorSearchTooltip,
      icon: Icons.search_rounded,
      foregroundColor: _searchExpanded || filter.query != null
          ? Theme.of(context).colorScheme.primary
          : null,
      onPressed: _toggleSearch,
    );
    if (_searchExpanded) {
      return AppGlassListHeader(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppGlassHeaderText(
              key: const Key('actors-page-total'),
              label: totalLabel,
            ),
            SizedBox(width: context.appSpacing.md),
            SizedBox(
              width: 360,
              child: ActorListSearchField(
                fieldKey: const Key('actors-search-field'),
                clearButtonKey: const Key('actors-search-clear'),
                controller: _searchController,
                onChanged: _applySearchQuery,
              ),
            ),
          ],
        ),
        trailing: searchToggle,
      );
    }
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('actors-filter-panel'),
        scrollable: true,
        isDefault: !filter.hasActiveFilters,
        onReset: _resetFilters,
        triggerKey: const Key('actors-filter-trigger'),
        label: filter.triggerLabel(l10n),
        info: <Widget>[
          AppGlassHeaderText(
            key: const Key('actors-page-total'),
            label: totalLabel,
          ),
        ],
        panelBuilder: (context) => ActorFilterSectionGroup(
          filterState: filter,
          onChanged: _applyFilter,
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          ActorSortMenuButton(
            triggerKey: const Key('actors-sort-trigger'),
            panelKey: const Key('actors-sort-panel'),
            filterState: filter,
            glassGrouped: true,
            onChanged: _applyFilter,
          ),
          searchToggle,
        ],
      ),
      filterUpdate: snapshot.filterUpdate,
      hasPreviousFilterItems: snapshot.items.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    PagedViewSnapshot<ActorListItemDto> snapshot,
    ActorFilterState filter,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppMobileListHeader(
      leading: _searchExpanded
          ? ActorListSearchField(
              fieldKey: const Key('mobile-actors-search-field'),
              clearButtonKey: const Key('mobile-actors-search-clear'),
              controller: _searchController,
              onChanged: _applySearchQuery,
            )
          : AppMobileHeaderText(
              key: const Key('mobile-actors-total'),
              title: l10n.actorListAllTitle,
              countLabel: l10n.actorListTotalCount(snapshot.total),
            ),
      actions: _searchExpanded
          ? <Widget>[
              ActorListSearchToggle(
                key: const Key('mobile-actors-search-toggle'),
                isActive: true,
                tooltip: l10n.actorSearchCollapseTooltip,
                onTap: _toggleSearch,
              ),
            ]
          : <Widget>[
              AppGlassFilterIconButton(
                key: const Key('mobile-actors-filter-button'),
                summary: filter.triggerLabel(l10n),
                isActive: filter.hasActiveFilters,
                onPressed: _openMobileFilterDrawer,
              ),
              ActorSortMenuButton(
                triggerKey: const Key('mobile-actors-sort-trigger'),
                drawerKey: const Key('mobile-actors-sort-drawer'),
                keyPrefix: 'mobile-actors',
                filterState: filter,
                onChanged: _applyFilter,
                useDrawer: true,
                iconOnly: true,
              ),
              ActorListSearchToggle(
                key: const Key('mobile-actors-search-toggle'),
                isActive: filter.query != null,
                tooltip: l10n.actorSearchTooltip,
                onTap: _toggleSearch,
              ),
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
    required StableSetSelection<int> subscriptionUpdating,
    Key? sliverGroupKey,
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
        key: sliverGroupKey,
        slivers: <Widget>[
          if (!snapshot.filterUpdate.hasFailed || items.isNotEmpty)
            AppSkeletonizer.sliver(
              enabled: snapshot.isInitialLoading,
              child: ActorSummarySliver(
                items: snapshot.isInitialLoading
                    ? actorListItemPlaceholders(count: 24)
                    : items,
                errorMessage: initialErrorMessage,
                onErrorRetry: () => unawaited(
                  ref.read(actorSummaryProvider(_scope).notifier).reload(),
                ),
                onActorTap: (actor) => _openActorDetail(actor.id),
                onActorSubscriptionTap: (actor) =>
                    _toggleSubscription(actor.id),
                isActorSubscriptionUpdating: (actor) =>
                    subscriptionUpdating.contains(actor.id),
                emptyMessage: !filter.hasActiveFilters
                    ? l10n.actorListEmpty
                    : l10n.actorListEmptyFiltered,
              ),
            ),
          // loadMore 页脚独立订阅：翻页 loading / 失败只重建页脚。
          PagedLoadMoreFooterSliver(
            watchFooter: (ref) => ref.watch(
              actorSummaryProvider(_scope).select(
                (state) => pagedLoadMoreFooterSnapshot(state.value?.paged),
              ),
            ),
            onLoadMore: (ref) => unawaited(_loadMore()),
          ),
        ],
      ),
    ];
  }
}
