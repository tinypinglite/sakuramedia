import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/synced_at_label.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/providers/ranking_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/movies/widgets/ranked_movie_summary_grid.dart';
import 'package:sakuramedia/features/movies/widgets/ranking_filter_widgets.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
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
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/features/movies/widgets/movie_batch_selection.dart';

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

  late final ScrollController _scrollController = ScrollController();
  final GlobalKey _headerKey = GlobalKey();

  RankingSummaryScope get _scope =>
      widget.mobile ? _mobileScope : _desktopScope;

  RankingSummary get _ranking =>
      ref.read(rankingSummaryProvider(_scope).notifier);

  RankingFilterState get _currentFilters =>
      ref.read(rankingSummaryProvider(_scope)).value?.filters ??
      RankingFilterState.initial;

  RankingsFilterActions get _filterActions => (
    selectSource: (value) {
      if (_currentFilters.selectedSource?.sourceKey == value.sourceKey) return;
      _applyFilterChange(() => _ranking.selectSource(value));
    },
    selectBoard: (value) {
      if (_currentFilters.selectedBoard?.boardKey == value.boardKey) return;
      _applyFilterChange(() => _ranking.selectBoard(value));
    },
    selectPeriod: (value) {
      if (_currentFilters.selectedPeriod == value) return;
      _applyFilterChange(() => _ranking.selectPeriod(value));
    },
    selectInteraction: (value) {
      if (value.matches(_currentFilters.interaction)) return;
      _applyFilterChange(() => _ranking.selectInteraction(value));
    },
  );

  bool get _canAutoLoadMore =>
      ref.read(rankingSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
      false;

  @override
  MovieBatchToggleExecutor get batchSubscriptionExecutor =>
      _ranking.batchToggleSubscription;

  @override
  List<String> get batchSelectableNumbers => [
    for (final movie
        in ref.read(rankingSummaryProvider(_scope)).value?.paged.items ??
            const <RankedMovieListItemDto>[])
      movie.movieNumber,
  ];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggleSubscription(String movieNumber) async {
    final result = await _ranking.toggleSubscription(movieNumber);
    if (!mounted) {
      return;
    }
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  void _selectSort(RankingSortField? field, SortDirection direction, bool _) =>
      _applyFilterChange(() => _ranking.selectSort(field, direction));

  void _applyFilterChange(Future<void> Function() action) {
    if (widget.mobile) {
      AppPinnedListHeader.scrollToStart(_headerKey, _scrollController);
    } else if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.minScrollExtent);
    }
    action();
  }

  void _openMovie(String movieNumber) {
    context.push(
      AppPaths.movieDetail(movieNumber, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopRankingsPath,
    );
  }

  String _boardLabel(RankingFilterState filters, AppLocalizations l10n) =>
      filters.selectedBoard?.name ??
      filters.selectedSource?.name ??
      l10n.rankingAllBoards;

  Widget? _buildFilterErrorBanner(_RankingsPageView view) {
    final message = view.filters.errorMessage;
    if (message == null || !view.paged.filterUpdate.isIdle) {
      return null;
    }
    return AppInlineErrorBanner(
      message: message,
      onRetry: _ranking.reloadFiltersAndData,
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
      onRefresh: _ranking.refresh,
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
            onLoadMore: _ranking.loadMore,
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
              onLoadMore: _ranking.loadMore,
              child: AppAdaptiveRefreshScrollView(
                key: const PageStorageKey<String>('mobile:rankings:list'),
                onRefresh: _ranking.refresh,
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
    final syncedAtLabel = formatSyncedAtLabel(
      view.syncedAt,
      l10n: l10n,
      withPrefix: false,
    );
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        scrollable: true,
        showResetFooter: false,
        enabled: filters.sources.isNotEmpty,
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
          _buildSortButton(context, filters, mobile: false),
          if (batchSelectableNumbers.isNotEmpty)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: enterSelection,
            ),
        ],
      ),
      filterUpdate: view.paged.filterUpdate,
      hasPreviousFilterItems: view.paged.items.isNotEmpty,
      onRetryFilter: _ranking.retryFilter,
    );
  }

  Widget _buildSortButton(
    BuildContext context,
    RankingFilterState filterState, {
    required bool mobile,
  }) {
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final effectiveState = statsEnabled
        ? filterState
        : filterState.withoutStatsFeatures();
    final l10n = AppLocalizations.of(context);
    return AppSortMenuButton<RankingSortField>(
      fields: [
        for (final field in RankingSortField.values)
          if (field != RankingSortField.rank &&
              (statsEnabled || field != RankingSortField.heat))
            field,
      ],
      selectedField: effectiveState.selectedSortField,
      fieldLabelBuilder: (value) => value.label(l10n),
      selectedDirection: effectiveState.selectedSortDirection,
      onSortChanged: _selectSort,
      defaultOptionLabel: l10n.widgetRankingSortDefault,
      directionVisibleWhen: (field) => field != null,
      useDrawer: mobile,
      glassGrouped: !mobile,
    );
  }

  Widget _buildMobileHeader(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final filters = view.filters;
    final syncedAtLabel = formatSyncedAtLabel(
      view.syncedAt,
      l10n: l10n,
      withPrefix: false,
    );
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
          onPressed: filters.sources.isEmpty
              ? null
              : () => showMobileRankingFilterDrawer(
                  context,
                  scope: _scope,
                  actions: _filterActions,
                ),
        ),
        _buildSortButton(context, filters, mobile: true),
      ],
      filterUpdate: view.paged.filterUpdate,
      hasPreviousFilterItems: view.paged.items.isNotEmpty,
      onRetryFilter: _ranking.retryFilter,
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
            onErrorRetry: _ranking.reloadFiltersAndData,
            actions: MovieSummaryActions(
              onTap: (movie) => selectionAwareTap(
                movie.movieNumber,
                () => _openMovie(movie.movieNumber),
              )(),
              onMenuRequest: (movie, globalPosition) =>
                  requestMovieCollectionMenu(
                    context,
                    movie.movieNumber,
                    globalPosition,
                    isSubscribed: movie.isSubscribed,
                    onEnterSelection: widget.mobile
                        ? () => enterSelection(initial: movie.movieNumber)
                        : null,
                  ),
              onSubscriptionTap: (movie) =>
                  _toggleSubscription(movie.movieNumber),
              isSubscriptionUpdating: (movie) =>
                  view.subscriptionUpdating.contains(movie.movieNumber),
              enableFeatureActions: true,
            ),
            selection: MovieSummarySelection<RankedMovieListItemDto>(
              active: selectionMode,
              isSelected: (movie) => isSelected(movie.movieNumber),
              onToggle: (movie) => handleSelectTap(movie.movieNumber),
              onLongPress: widget.mobile
                  ? (movie) =>
                        selectionLongPressHandler(movie.movieNumber).call()
                  : null,
            ),
          ),
        ),
      // loadMore 页脚独立订阅：翻页 loading / 失败只重建页脚。
      PagedLoadMoreFooterSliver(
        watchFooter: (ref) => ref.watch(
          rankingSummaryProvider(
            _scope,
          ).select((state) => pagedLoadMoreFooterSnapshot(state.value?.paged)),
        ),
        onLoadMore: (ref) => _ranking.loadMore(),
      ),
    ];
  }
}
