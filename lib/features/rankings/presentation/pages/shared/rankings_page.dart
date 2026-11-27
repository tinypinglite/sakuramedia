import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/riverpod_page_cache_provider.dart';
import 'package:sakuramedia/app/riverpod_page_cache.dart';
import 'package:sakuramedia/core/format/synced_at_label.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/rankings/data/ranked_movie_list_item_dto.dart';
import 'package:sakuramedia/features/rankings/data/ranking_board_dto.dart';
import 'package:sakuramedia/features/rankings/data/ranking_sort.dart';
import 'package:sakuramedia/features/rankings/data/ranking_source_dto.dart';
import 'package:sakuramedia/features/rankings/presentation/pages/mobile/ranking_filter_drawer.dart';
import 'package:sakuramedia/features/rankings/presentation/providers/ranking_summary_provider.dart';
import 'package:sakuramedia/features/rankings/presentation/providers/ranking_summary_scope.dart';
import 'package:sakuramedia/features/rankings/presentation/providers/ranking_summary_state.dart';
import 'package:sakuramedia/features/rankings/presentation/rankings_placeholders.dart';
import 'package:sakuramedia/features/rankings/presentation/widgets/ranked_movie_summary_grid.dart';
import 'package:sakuramedia/features/rankings/presentation/widgets/rankings_filter_panel.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_view_snapshot.dart';
import 'package:sakuramedia/features/shared/presentation/providers/stable_set_selection.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_batch_selection.dart';
import 'package:sakuramedia/widgets/domain/rankings/ranking_sort_menu_button.dart';

typedef _RankingsPageView = ({
  PagedViewSnapshot<RankedMovieListItemDto> paged,
  RankingFilterState filters,
  DateTime? syncedAt,
  String? initialErrorMessage,
  StableSetSelection<String> subscriptionUpdating,
});

/// 榜单双端共享页：桌面固定顶栏+浮层筛选，移动吸顶顶栏+底部抽屉筛选+贴底批量栏。
class RankingsPage extends ConsumerStatefulWidget {
  const RankingsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<RankingsPage> createState() => _RankingsPageState();
}

class _RankingsPageState extends ConsumerState<RankingsPage>
    with
        MultiSelectStateMixin<RankingsPage, String>,
        MovieBatchSelectionMixin<RankingsPage> {
  static const _desktopScope = RankingSummaryScope.desktop();
  static const _mobileScope = RankingSummaryScope.mobile();

  late final ScrollController _scrollController;
  final GlobalKey _headerKey = GlobalKey();
  RiverpodPageHandle? _pageCacheHandle;

  RankingSummaryScope get _scope =>
      widget.mobile ? _mobileScope : _desktopScope;

  RankingSummary get _ranking =>
      ref.read(rankingSummaryProvider(_scope).notifier);

  RankingsFilterActions get _filterActions => (
    selectSource: _selectSource,
    selectBoard: _selectBoard,
    selectPeriod: _selectPeriod,
    selectInteraction: _selectInteraction,
  );

  MovieCardHoverFeatureActions get _hoverFeatureActions =>
      movieCardHoverFeatureActions(context);

  RankingFilterState get _currentFilters =>
      ref.read(rankingSummaryProvider(_scope)).value?.filters ??
      RankingFilterState.initial;

  bool get _canAutoLoadMore =>
      ref.read(rankingSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
      false;

  @override
  String get batchKeyPrefix =>
      widget.mobile ? 'mobile-rankings' : 'desktop-rankings';

  @override
  MovieBatchToggleExecutor get batchSubscriptionExecutor =>
      _ranking.batchToggleSubscription;

  @override
  List<String> get batchSelectableNumbers =>
      ref
          .read(rankingSummaryProvider(_scope))
          .value
          ?.paged
          .items
          .map((movie) => movie.movieNumber)
          .toList(growable: false) ??
      const <String>[];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _pageCacheHandle = ref
        .read(riverpodPageCacheProvider)
        .obtain(
          key: _scope.cacheKey,
          resolveLinks: () {
            final link = _ranking.cacheLink;
            return link == null ? const [] : [link];
          },
        );
  }

  @override
  void dispose() {
    _pageCacheHandle?.release();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refresh() => _ranking.refresh();
  Future<void> _loadMore() => _ranking.loadMore();
  Future<void> _reload() => _ranking.reloadFiltersAndData();
  void _retryFilter() => unawaited(_ranking.retryFilter());

  Future<void> _toggleSubscription(String movieNumber) async {
    final result = await _ranking.toggleSubscription(movieNumber);
    if (!mounted) {
      return;
    }
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  void _selectSource(RankingSourceDto value) {
    if (_currentFilters.selectedSource?.sourceKey == value.sourceKey) return;
    _applyFilterChange(() => _ranking.selectSource(value));
  }

  void _selectBoard(RankingBoardDto value) {
    if (_currentFilters.selectedBoard?.boardKey == value.boardKey) return;
    _applyFilterChange(() => _ranking.selectBoard(value));
  }

  void _selectPeriod(String value) {
    if (_currentFilters.selectedPeriod == value) return;
    _applyFilterChange(() => _ranking.selectPeriod(value));
  }

  void _selectInteraction(MovieInteractionFilter value) {
    if (value.matches(_currentFilters.interaction)) return;
    _applyFilterChange(() => _ranking.selectInteraction(value));
  }

  void _selectSort(RankingSortField? field, SortDirection direction) =>
      _applyFilterChange(() => _ranking.selectSort(field, direction));

  void _applyFilterChange(Future<void> Function() action) {
    _scrollToStart();
    unawaited(action());
  }

  void _scrollToStart() {
    if (widget.mobile) {
      AppPinnedListHeader.scrollToStart(_headerKey, _scrollController);
      return;
    }
    if (!_scrollController.hasClients) {
      return;
    }
    _scrollController.jumpTo(_scrollController.position.minScrollExtent);
  }

  void _openMovie(RankedMovieListItemDto movie) {
    if (widget.mobile) {
      MobileRoutes.movieDetail(movieNumber: movie.movieNumber).push(context);
      return;
    }
    DesktopRoutes.movieDetail(
      movieNumber: movie.movieNumber,
      fallbackPath: desktopRankingsPath,
    ).push(context);
  }

  Future<void> _openMobileFilterDrawer() async {
    await showMobileRankingFilterDrawer(
      context,
      scope: _scope,
      actions: _filterActions,
    );
  }

  String _boardLabel(RankingFilterState filters, AppLocalizations l10n) =>
      filters.selectedBoard?.name ??
      filters.selectedSource?.name ??
      l10n.rankingAllBoards;

  String? _syncedAtLabel(DateTime? syncedAt, AppLocalizations l10n) =>
      formatSyncedAtLabel(syncedAt, l10n: l10n, withPrefix: false);

  Widget? _buildFilterErrorBanner(_RankingsPageView view) {
    final filters = view.filters;
    if (filters.errorMessage == null || !view.paged.filterUpdate.isIdle) {
      return null;
    }
    return AppInlineErrorBanner(
      message: filters.errorMessage!,
      onRetry: _reload,
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(
      rankingSummaryProvider(_scope).select(
        (async) => (
          paged: pagedViewSnapshot(async, (state) => state.paged),
          filters: async.value?.filters ?? RankingFilterState.initial,
          syncedAt: async.value?.paged.syncedAt,
          initialErrorMessage: async.value?.initialErrorMessage,
          subscriptionUpdating: StableSetSelection<String>(
            async.value?.subscriptionUpdatingMovieNumbers ?? const <String>{},
          ),
        ),
      ),
    );
    return widget.mobile
        ? _buildMobile(context, view)
        : _buildDesktop(context, view);
  }

  Widget _buildDesktop(BuildContext context, _RankingsPageView view) {
    final errorBanner = _buildFilterErrorBanner(view);
    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: AppFixedHeaderLayout(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (selectionMode)
              buildGlassBatchSelectionToolbar()
            else
              _buildDesktopHeader(context, view),
            SizedBox(height: context.appSpacing.md),
            if (errorBanner != null) ...[
              errorBanner,
              SizedBox(height: context.appSpacing.md),
            ],
            SizedBox(height: context.appSpacing.sm),
          ],
        ),
        child: AppFilterResultLoadingOverlay(
          isLoading: view.paged.filterUpdate.isLoading,
          hasPreviousItems: view.paged.items.isNotEmpty,
          child: AppPagedLoadMoreScope(
            canLoadMore: () => _canAutoLoadMore,
            onLoadMore: _loadMore,
            child: CustomScrollView(
              key: const PageStorageKey<String>('desktop:rankings:list'),
              controller: _scrollController,
              slivers: [
                SliverMainAxisGroup(
                  key: const Key('desktop-rankings-page'),
                  slivers: _buildListSlivers(context, view),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobile(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final errorBanner = _buildFilterErrorBanner(view);
    return Column(
      children: [
        Expanded(
          child: AppFilterResultLoadingOverlay(
            surfaceColor: highContrast
                ? context.appColors.surfacePage
                : context.appColors.surfaceCard.withValues(alpha: 0.9),
            protectedHeaderKey: _headerKey,
            scrollController: _scrollController,
            isLoading: view.paged.filterUpdate.isLoading,
            hasPreviousItems: view.paged.items.isNotEmpty,
            child: AppPagedLoadMoreScope(
              canLoadMore: () => _canAutoLoadMore,
              onLoadMore: _loadMore,
              child: AppAdaptiveRefreshScrollView(
                key: const PageStorageKey<String>('mobile:rankings:list'),
                onRefresh: _refresh,
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: <Widget>[
                  AppPinnedSliverSection(
                    key: const Key('mobile-rankings-page'),
                    headerKey: _headerKey,
                    before: <Widget>[
                      SliverToBoxAdapter(
                        child: AppMobilePageTitle(
                          key: const Key('mobile-rankings-large-title'),
                          title: l10n.routeRankingsBoardTitle,
                        ),
                      ),
                    ],
                    header: selectionMode
                        ? buildMobileBatchSelectionHeader()
                        : _buildMobileHeader(context, view),
                    headerBottomSpacing: context.appSpacing.md,
                    after: <Widget>[
                      if (errorBanner != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(
                              bottom: context.appSpacing.md,
                            ),
                            child: errorBanner,
                          ),
                        ),
                      ..._buildListSlivers(context, view),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        // 多选态的批量动作贴底常驻，与影片列表 / PornBox 一致。
        if (selectionMode) buildMobileBatchSelectionBottomBar(),
      ],
    );
  }

  Widget _buildDesktopHeader(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final filters = view.filters;
    final syncedAtLabel = _syncedAtLabel(view.syncedAt, l10n);
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('rankings-filter-panel'),
        scrollable: true,
        showResetFooter: false,
        enabled: filters.sources.isNotEmpty,
        triggerKey: const Key('desktop-rankings-filter-trigger'),
        label: _boardLabel(filters, l10n),
        info: <Widget>[
          AppGlassHeaderText(
            key: const Key('desktop-rankings-page-total'),
            label: l10n.sharedMovieCount(view.paged.total),
          ),
          if (syncedAtLabel != null)
            AppGlassHeaderText(
              key: const Key('desktop-rankings-synced-at'),
              label: syncedAtLabel,
            ),
        ],
        panelBuilder: (context) =>
            RankingsFilterPanel(filters: filters, actions: _filterActions),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          RankingSortMenuButton(
            triggerKey: const Key('rankings-sort-trigger'),
            panelKey: const Key('rankings-sort-panel'),
            filterState: filters,
            glassGrouped: true,
            onSortChanged: _selectSort,
          ),
          if (batchSelectableNumbers.isNotEmpty)
            AppGlassHeaderButton(
              key: Key('$batchKeyPrefix-enter-selection-button'),
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: enterSelection,
            ),
        ],
      ),
      filterUpdate: view.paged.filterUpdate,
      hasPreviousFilterItems: view.paged.items.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  Widget _buildMobileHeader(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final filters = view.filters;
    final syncedAtLabel = _syncedAtLabel(view.syncedAt, l10n);
    final filterActive =
        filters.selectedSource != null ||
        filters.selectedBoard != null ||
        filters.selectedPeriod != null ||
        filters.interaction != MovieInteractionFilter.initial;
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: const Key('mobile-rankings-page-total'),
        title: l10n.rankingListMoviesTitle,
        countLabel: l10n.sharedMovieCount(view.paged.total),
        secondaryLabel: syncedAtLabel,
        secondaryKey: const Key('mobile-rankings-synced-at'),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: const Key('mobile-rankings-filter-button'),
          summary: _boardLabel(filters, l10n),
          isActive: filterActive,
          onPressed: filters.sources.isEmpty ? null : _openMobileFilterDrawer,
        ),
        RankingSortMenuButton(
          triggerKey: const Key('mobile-rankings-sort-trigger'),
          drawerKey: const Key('mobile-rankings-sort-drawer'),
          keyPrefix: 'mobile-rankings',
          filterState: filters,
          useDrawer: true,
          iconOnly: true,
          onSortChanged: _selectSort,
        ),
      ],
      filterUpdate: view.paged.filterUpdate,
      hasPreviousFilterItems: view.paged.items.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  List<Widget> _buildListSlivers(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final paged = view.paged;
    final items = paged.items;
    final loading =
        (paged.isInitialLoading || view.filters.isLoading) && items.isEmpty;
    return <Widget>[
      if (view.filters.hasNoSources &&
          !(paged.filterUpdate.hasFailed && items.isEmpty))
        SliverToBoxAdapter(child: AppEmptyState(message: l10n.rankingNoBoards))
      else if (!paged.filterUpdate.hasFailed || items.isNotEmpty)
        AppSkeletonizer.sliver(
          enabled: loading,
          child: RankedMovieSummarySliver(
            items: loading ? rankedMoviePlaceholders(count: 24) : items,
            errorMessage: view.initialErrorMessage,
            onErrorRetry: () => unawaited(_reload()),
            onMovieTap: (movie) =>
                selectionAwareTap(movie.movieNumber, () => _openMovie(movie))(),
            onMovieLongPress: widget.mobile
                ? (movie) => selectionLongPressHandler(movie.movieNumber).call()
                : null,
            onMovieMenuRequest: (movie, globalPosition) =>
                requestMovieCollectionMenu(
                  context,
                  movie.movieNumber,
                  globalPosition,
                  isSubscribed: movie.isSubscribed,
                  onEnterSelection: widget.mobile
                      ? () => enterSelection(initial: movie.movieNumber)
                      : null,
                ),
            onMovieSubscriptionTap: (movie) =>
                _toggleSubscription(movie.movieNumber),
            onMovieToggleCollectionType:
                _hoverFeatureActions.toggleCollectionType,
            onMovieBlacklist: _hoverFeatureActions.blacklist,
            isMovieSubscriptionUpdating: (movie) =>
                view.subscriptionUpdating.contains(movie.movieNumber),
            selectionMode: selectionMode,
            isMovieSelected: (movie) => isSelected(movie.movieNumber),
            onMovieSelectedChanged: (movie, _) =>
                handleSelectTap(movie.movieNumber),
          ),
        ),
      // loadMore 页脚独立订阅：翻页 loading / 失败只重建页脚。
      PagedLoadMoreFooterSliver(
        watchFooter: (ref) => ref.watch(
          rankingSummaryProvider(
            _scope,
          ).select((state) => pagedLoadMoreFooterSnapshot(state.value?.paged)),
        ),
        onLoadMore: (ref) => unawaited(_loadMore()),
      ),
    ];
  }
}
