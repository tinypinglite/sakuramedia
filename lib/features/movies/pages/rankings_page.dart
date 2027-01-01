import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/synced_at_label.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/providers/ranking_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/movie_paged_list_shell.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/movies/widgets/ranking_filter_widgets.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:sakuramedia/features/movies/widgets/movie_batch_selection.dart';

typedef _RankingsPageView = ({
  PagedViewSnapshot<RankedMovieListItemDto> paged,
  RankingFilterState filters,
  DateTime? syncedAt,
  String? initialErrorMessage,
  Set<String> subscriptionUpdating,
});

/// 榜单双端共享页：桌面固定顶栏+浮层筛选，移动吸顶顶栏+底部抽屉筛选+贴底批量栏。
class RankingsPage extends ConsumerStatefulWidget {
  const RankingsPage({super.key, required this.mobile, this.embedded = false});

  final bool mobile;

  /// 嵌在「发现 → 榜单」Tab 或移动二级壳时隐藏重复页面标题，桌面返回落点指向发现页。
  final bool embedded;

  @override
  ConsumerState<RankingsPage> createState() => _RankingsPageState();
}

class _RankingsPageState extends ConsumerState<RankingsPage>
    with
        MultiSelectStateMixin<RankingsPage, String>,
        MovieBatchSelectionMixin<RankingsPage> {
  static const _desktopScope = 'desktop:rankings:list';
  static const _mobileScope = 'mobile:rankings:list';

  late final ScrollController _scrollController = ScrollController();
  final GlobalKey _headerKey = GlobalKey();

  String get _scope => widget.mobile ? _mobileScope : _desktopScope;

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
      extra: widget.mobile
          ? null
          : (widget.embedded ? desktopDiscoverPath : desktopRankingsPath),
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
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(
      rankingSummaryProvider(_scope).select(
        (async) => (
          paged: pagedViewSnapshot(async, (state) => state.paged),
          filters: async.value?.filters ?? RankingFilterState.initial,
          syncedAt: async.value?.paged.syncedAt,
          initialErrorMessage: async.value?.initialErrorMessage,
          subscriptionUpdating:
              async.value?.subscriptionUpdatingMovieNumbers ?? const <String>{},
        ),
      ),
    );
    final mobile = widget.mobile;
    final errorBanner = _buildFilterErrorBanner(view);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final header = mobile
        ? (selectionMode
              ? buildMobileBatchSelectionHeader()
              : _buildMobileHeader(context, view))
        : (selectionMode
              ? buildGlassBatchSelectionToolbar()
              : _buildDesktopHeader(context, view));

    return MoviePagedListShell(
      mobile: mobile,
      pinned: mobile,
      scrollController: _scrollController,
      headerKey: _headerKey,
      scrollStorageKey: PageStorageKey<String>(_scope),
      surfaceColor: mobile
          ? (highContrast
                ? context.appColors.surfacePage
                : context.appColors.surfaceCard.withValues(alpha: 0.9))
          : null,
      leading: mobile && !widget.embedded
          ? AppMobilePageTitle(title: l10n.routeRankingsBoardTitle)
          : null,
      header: !mobile && errorBanner != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                SizedBox(height: context.appSpacing.md),
                errorBanner,
              ],
            )
          : header,
      isFilterLoading: view.paged.filterUpdate.isLoading,
      hasPreviousItems: view.paged.items.isNotEmpty,
      canLoadMore: () => _canAutoLoadMore,
      onLoadMore: _ranking.loadMore,
      onRefresh: _ranking.refresh,
      bottomBar: mobile && selectionMode
          ? buildMobileBatchSelectionBottomBar()
          : null,
      slivers: [
        if (mobile && errorBanner != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: context.appSpacing.md),
              child: errorBanner,
            ),
          ),
        SliverMainAxisGroup(slivers: _buildListSlivers(context, view)),
      ],
    );
  }

  Widget _buildDesktopHeader(BuildContext context, _RankingsPageView view) {
    final l10n = AppLocalizations.of(context);
    final filters = view.filters;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final syncedAtLabel = formatSyncedAtLabel(
      view.syncedAt,
      l10n: l10n,
      withPrefix: false,
    );
    final boardOptions = filters.isLoading
        ? rankingBoardPlaceholders()
        : filters.boards;
    final periodOptions = filters.isLoading
        ? rankingPeriodPlaceholders()
        : (filters.selectedBoard?.supportedPeriods ?? const <String>[]);

    final leadingControls = <Widget>[
      if (filters.sources.length >= 2)
        AppGlassFilterPopoverPill(
          key: const Key('rankings-filter-source'),
          label: filters.selectedSource?.name ?? l10n.rankingFilterSource,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          enabled: !filters.isLoading,
          contentBuilder: (context, close) => AppFilterOptionSection<String>(
            title: l10n.rankingFilterSource,
            options: [for (final source in filters.sources) source.sourceKey],
            selectedValue: filters.selectedSource?.sourceKey,
            labelBuilder: (key) => filters.sources
                .firstWhere((source) => source.sourceKey == key)
                .name,
            onSelected: (key) {
              final source = filters.sources
                  .where((item) => item.sourceKey == key)
                  .firstOrNull;
              if (source != null) {
                _filterActions.selectSource(source);
              }
              close();
            },
          ),
        ),
      if (boardOptions.isNotEmpty && boardOptions.length <= 4)
        AppSkeletonizer(
          enabled: filters.isLoading,
          child: AppGlassSegmentedStrip<String>(
            items: [
              for (final board in boardOptions)
                AppSegmentedItem<String>(
                  value: board.boardKey,
                  label: board.name,
                ),
            ],
            selected:
                boardOptions.any(
                  (board) => board.boardKey == filters.selectedBoard?.boardKey,
                )
                ? filters.selectedBoard!.boardKey
                : boardOptions.first.boardKey,
            enabled: !filters.isLoading,
            onChanged: (key) {
              final board = filters.boards
                  .where((item) => item.boardKey == key)
                  .firstOrNull;
              if (board != null) {
                _filterActions.selectBoard(board);
              }
            },
          ),
        )
      else if (boardOptions.length > 4)
        AppGlassFilterPopoverPill(
          key: const Key('rankings-filter-board'),
          label: filters.selectedBoard?.name ?? l10n.rankingFilterBoard,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          enabled: !filters.isLoading,
          contentBuilder: (context, close) => AppFilterOptionSection<String>(
            title: l10n.rankingFilterBoard,
            options: [for (final board in filters.boards) board.boardKey],
            selectedValue: filters.selectedBoard?.boardKey,
            labelBuilder: (key) => filters.boards
                .firstWhere((board) => board.boardKey == key)
                .name,
            onSelected: (key) {
              final board = filters.boards
                  .where((item) => item.boardKey == key)
                  .firstOrNull;
              if (board != null) {
                _filterActions.selectBoard(board);
              }
              close();
            },
          ),
        ),
      if (periodOptions.isNotEmpty && periodOptions.length <= 5)
        AppSkeletonizer(
          enabled: filters.isLoading,
          child: AppGlassSegmentedStrip<String>(
            items: [
              for (final period in periodOptions)
                AppSegmentedItem<String>(
                  value: period,
                  label: rankingPeriodLabel(period, l10n),
                ),
            ],
            selected: periodOptions.contains(filters.selectedPeriod)
                ? filters.selectedPeriod!
                : periodOptions.first,
            enabled: !filters.isLoading,
            onChanged: _filterActions.selectPeriod,
          ),
        )
      else if (periodOptions.length > 5)
        AppGlassFilterPopoverPill(
          key: const Key('rankings-filter-period'),
          label: filters.selectedPeriod != null
              ? rankingPeriodLabel(filters.selectedPeriod!, l10n)
              : l10n.rankingFilterPeriod,
          width: AppGlassPopover.mediumWidth,
          scrollable: true,
          enabled: !filters.isLoading,
          contentBuilder: (context, close) => AppFilterOptionSection<String>(
            title: l10n.rankingFilterPeriod,
            options: periodOptions,
            selectedValue: filters.selectedPeriod,
            labelBuilder: (period) => rankingPeriodLabel(period, l10n),
            onSelected: (period) {
              _filterActions.selectPeriod(period);
              close();
            },
          ),
        ),
      if (statsEnabled && !filters.hasNoSources)
        AppGlassFilterPopoverPill(
          key: const Key('rankings-filter-interaction'),
          icon: Icons.tune_rounded,
          label: l10n.widgetMovieFilterInteractionTitle,
          active: !filters.interaction.isDefault,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          enabled: filters.sources.isNotEmpty,
          contentBuilder: (context, _) =>
              MovieInteractionRangeFilterSectionGroup(
                filter: filters.interaction,
                onChanged: _filterActions.selectInteraction,
              ),
        ),
    ];

    final countLabel = l10n.sharedMovieCount(view.paged.total);
    final metaLabel = syncedAtLabel != null
        ? '$countLabel · $syncedAtLabel'
        : countLabel;
    return AppGlassListHeader(
      leading: leadingControls.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: context.appSpacing.sm,
              children: leadingControls,
            ),
      trailingMeta: AppGlassHeaderMetaText(label: metaLabel),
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
      secondaryBar: statsEnabled && !filters.interaction.isDefault
          ? AppGlassActiveFilterBar(
              chips: [
                AppGlassActiveFilterChip(
                  label: filters.interaction.localizedSummaryLabel(l10n),
                  onRemove: () => _filterActions.selectInteraction(
                    MovieInteractionFilter.initial,
                  ),
                ),
              ],
              onResetAll: () => _filterActions.selectInteraction(
                MovieInteractionFilter.initial,
              ),
            )
          : null,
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
        title: l10n.rankingListMoviesTitle,
        countLabel: l10n.sharedMovieCount(view.paged.total),
        secondaryLabel: syncedAtLabel,
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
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
    final rankedItems = loading ? rankedMoviePlaceholders(count: 24) : items;
    final ranksByMovieNumber = <String, int>{
      for (final item in rankedItems) item.movieNumber: item.rank,
    };
    return <Widget>[
      if (view.filters.hasNoSources &&
          !(paged.filterUpdate.hasFailed && items.isEmpty))
        SliverToBoxAdapter(child: AppEmptyState(message: l10n.rankingNoBoards))
      else if (!paged.filterUpdate.hasFailed || items.isNotEmpty)
        AppSkeletonizer.sliver(
          enabled: loading,
          child: MovieSummarySliver(
            items: [for (final item in rankedItems) item.movie],
            errorMessage: view.initialErrorMessage,
            onErrorRetry: _ranking.reloadFiltersAndData,
            emptyMessage: l10n.rankingEmptyData,
            rankForMovie: (movie) => ranksByMovieNumber[movie.movieNumber],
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
                    isBlacklisted: movie.isBlacklisted,
                    isWatched: movie.watchProgress?.finished ?? false,
                    movieTitle: movie.title,
                    movieCoverUrl: movie.preferredCoverUrl,
                    mobile: widget.mobile,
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
            selection: MovieSummarySelection<MovieListItemDto>(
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
