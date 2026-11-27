import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_collection_type_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_view_snapshot.dart';
import 'package:sakuramedia/features/shared/presentation/providers/stable_set_selection.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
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
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_batch_selection.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_filter_sections.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_sort_menu_button.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_summary_grid.dart';

typedef MovieSummaryListBodyBuilder =
    Widget Function(
      BuildContext context,
      ScrollController scrollController,
      Widget sliver,
      Future<void> Function()? onRefresh,
    );

typedef MovieSummaryListHeaderBuilder =
    Widget Function(BuildContext context, MovieSummaryListHeaderArgs args);

class MovieSummaryListHeaderArgs {
  const MovieSummaryListHeaderArgs({
    required this.filterState,
    required this.onApply,
    required this.total,
    required this.onEnterSelection,
    required this.filterUpdate,
    required this.onRetryFilter,
  });

  final MovieFilterState filterState;
  final ValueChanged<MovieFilterState> onApply;
  final int total;

  /// 当前列表可进入多选的入口；没有可选影片时为 null。
  final VoidCallback? onEnterSelection;

  /// 服务端筛选更新状态；由 Header 内的 AppFilterUpdateBar 唯一展示。
  final FilterUpdateState filterUpdate;

  /// Header 内筛选失败时的重试入口。
  final VoidCallback onRetryFilter;
}

/// Riverpod 版影片列表共用渲染壳。
class MovieSummaryListContent extends ConsumerStatefulWidget {
  const MovieSummaryListContent({
    super.key,
    required this.scope,
    required this.surfaceColor,
    required this.contentKey,
    required this.sectionSpacing,
    required this.onMovieTap,
    this.bodyBuilder,
    this.scrollStorageKey,
    this.batchKeyPrefix = 'movie-list',
    this.totalKey,
    this.emptyMessage,
    this.enableRefresh = false,
    this.registerPageRefresh = false,
    this.onRefreshFailure,
    this.onRefreshOverride,
    this.headerBuilder,
    this.headerLeading,
    this.showHeaderLeadingInSelection = false,
    this.showHeader = true,
    this.useMobileSelectionLayout = false,
    this.usePinnedMobileHeader = false,
    this.trailingLabelForMovie,
  });

  final MovieSummaryScope scope;
  final Color surfaceColor;
  final Key contentKey;
  final Key? totalKey;
  final double sectionSpacing;
  final void Function(BuildContext context, String movieNumber) onMovieTap;
  final MovieSummaryListBodyBuilder? bodyBuilder;
  final Key? scrollStorageKey;
  final String batchKeyPrefix;
  final String? emptyMessage;
  final bool enableRefresh;
  final bool registerPageRefresh;
  final void Function(BuildContext context)? onRefreshFailure;
  final Future<void> Function()? onRefreshOverride;
  final MovieSummaryListHeaderBuilder? headerBuilder;
  final Widget? headerLeading;
  final bool showHeaderLeadingInSelection;
  final bool showHeader;
  final bool useMobileSelectionLayout;
  final bool usePinnedMobileHeader;
  final String? Function(MovieListItemDto movie)? trailingLabelForMovie;

  @override
  ConsumerState<MovieSummaryListContent> createState() =>
      _MovieSummaryListContentState();
}

class _MovieSummaryListContentState
    extends ConsumerState<MovieSummaryListContent>
    with
        MultiSelectStateMixin<MovieSummaryListContent, String>,
        MovieBatchSelectionMixin<MovieSummaryListContent> {
  final ScrollController _scrollController = ScrollController();
  final _listHeaderKey = GlobalKey();

  MovieSummary get _notifier =>
      ref.read(movieSummaryProvider(widget.scope).notifier);

  MovieCardHoverFeatureActions get _hoverFeatureActions =>
      movieCardHoverFeatureActions(
        context,
        onBlacklisted: (movieNumber) =>
            _notifier.removeMovies(<String>[movieNumber]),
      );

  @override
  String get batchKeyPrefix => widget.batchKeyPrefix;

  @override
  MovieBatchToggleExecutor get batchSubscriptionExecutor =>
      _notifier.batchToggleSubscription;

  @override
  MovieBlacklistBatchExecutor get batchBlacklistExecutor =>
      _notifier.blacklistMovies;

  @override
  List<String> get batchSelectableNumbers =>
      ref
          .read(movieSummaryProvider(widget.scope))
          .value
          ?.paged
          .items
          .map((movie) => movie.movieNumber)
          .toList(growable: false) ??
      const <String>[];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToStart() {
    if (!_scrollController.hasClients) return;
    if (_listHeaderKey.currentContext != null) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
      return;
    }
    _scrollController.jumpTo(_scrollController.position.minScrollExtent);
  }

  void _applyFilter(MovieFilterState nextState) {
    final current =
        ref.read(movieSummaryProvider(widget.scope)).value?.filter.movie ??
        widget.scope.initialMovieFilter ??
        MovieFilterState.initial;
    if (nextState.matches(current)) return;
    if (selectionMode) exitSelection();
    _scrollToStart();
    unawaited(_notifier.applyMovieFilter(nextState));
  }

  Future<void> _toggleMovieSubscription(String movieNumber) async {
    final result = await _notifier.toggleSubscription(movieNumber);
    if (!mounted) return;
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  Future<void> _handleRefresh() async {
    final onRefreshOverride = widget.onRefreshOverride;
    if (onRefreshOverride != null) {
      await onRefreshOverride();
      return;
    }
    final error = await _notifier.refresh();
    if (error != null && mounted) {
      widget.onRefreshFailure?.call(context);
    }
  }

  Widget _buildScrollView(
    BuildContext context,
    Widget sliver,
    Future<void> Function()? onRefresh,
  ) {
    final builder = widget.bodyBuilder;
    if (builder != null) {
      return builder(context, _scrollController, sliver, onRefresh);
    }
    if (widget.enableRefresh) {
      return AppAdaptiveRefreshScrollView(
        key: widget.scrollStorageKey,
        onRefresh: onRefresh!,
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[sliver],
      );
    }
    return CustomScrollView(
      key: widget.scrollStorageKey,
      controller: _scrollController,
      slivers: <Widget>[sliver],
    );
  }

  Widget _wrapLoadMoreAndScroll(BuildContext context, Widget sliver) {
    return AppPagedLoadMoreScope(
      canLoadMore: () =>
          ref
              .read(movieSummaryProvider(widget.scope))
              .value
              ?.paged
              .canAutoLoadMore ??
          false,
      onLoadMore: _notifier.loadMore,
      child: _buildScrollView(
        context,
        sliver,
        widget.enableRefresh ? _handleRefresh : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final paged = ref.watch(
      movieSummaryProvider(widget.scope).select(
        (asyncState) => pagedViewSnapshot(asyncState, (state) => state.paged),
      ),
    );
    final filter = ref.watch(
      movieSummaryProvider(widget.scope).select(
        (asyncState) =>
            asyncState.value?.filter.movie ??
            widget.scope.initialMovieFilter ??
            MovieFilterState.initial,
      ),
    );
    final currentPage = ref.watch(
      movieSummaryProvider(
        widget.scope,
      ).select((asyncState) => asyncState.value?.paged.currentPage ?? 0),
    );
    final updating = ref.watch(
      movieSummaryProvider(widget.scope).select(
        (asyncState) => StableSetSelection<String>(
          asyncState.value?.subscriptionUpdatingMovieNumbers ??
              const <String>{},
        ),
      ),
    );
    final items = paged.items;
    final isInitialLoading =
        items.isEmpty &&
        paged.initialError == null &&
        (paged.isInitialLoading || currentPage == 0);
    final initialErrorMessage = paged.initialError != null
        ? widget.scope.errorText(l10n)
        : null;

    ref.listen(movieCollectionTypeEventsProvider, (_, next) {
      final change = next.value;
      if (change == null ||
          change.targetType != MovieCollectionType.collection ||
          filter.collectionType != MovieCollectionTypeFilter.single ||
          !selectionMode ||
          !selectedIds.contains(change.movieNumber)) {
        return;
      }
      removeSelection([change.movieNumber]);
    });

    final header = _buildHeader(context, l10n, filter, paged, items.isNotEmpty);
    final moviesSliver = AppSkeletonizer.sliver(
      enabled: isInitialLoading,
      child: MovieSummarySliver(
        items: isInitialLoading ? movieListItemPlaceholders(count: 24) : items,
        errorMessage: initialErrorMessage,
        onErrorRetry: () => unawaited(_notifier.reload()),
        errorRetryKey: Key('$batchKeyPrefix-initial-error-retry'),
        trailingLabelForMovie: widget.trailingLabelForMovie,
        onMovieTap: (movie) => selectionAwareTap(
          movie.movieNumber,
          () => widget.onMovieTap(context, movie.movieNumber),
        )(),
        onMovieLongPress: widget.useMobileSelectionLayout
            ? (movie) => selectionLongPressHandler(movie.movieNumber).call()
            : null,
        onMovieMenuRequest: (movie, globalPosition) => unawaited(
          showMovieCollectionFeatureActionMenu(
            context: context,
            movieNumber: movie.movieNumber,
            globalPosition: globalPosition,
            isSubscribed: movie.isSubscribed,
            onBlacklisted: () =>
                _notifier.removeMovies(<String>[movie.movieNumber]),
            onEnterSelection: widget.useMobileSelectionLayout
                ? () => enterSelection(initial: movie.movieNumber)
                : null,
          ),
        ),
        onMovieSubscriptionTap: (movie) =>
            _toggleMovieSubscription(movie.movieNumber),
        onMovieToggleCollectionType: _hoverFeatureActions.toggleCollectionType,
        onMovieBlacklist: _hoverFeatureActions.blacklist,
        isMovieSubscriptionUpdating: (movie) =>
            updating.contains(movie.movieNumber),
        emptyMessage:
            widget.emptyMessage ??
            (!filter.hasActiveFilters
                ? l10n.moviePageEmptyNoMovies
                : l10n.moviePageEmptyNoMatches),
        selectionMode: selectionMode,
        isMovieSelected: (movie) => isSelected(movie.movieNumber),
        onMovieSelectedChanged: (movie, _) =>
            handleSelectTap(movie.movieNumber),
      ),
    );

    final listSliver = SliverMainAxisGroup(
      slivers: [
        if (!paged.filterUpdate.hasFailed || items.isNotEmpty) moviesSliver,
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            movieSummaryProvider(
              widget.scope,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
          ),
          onLoadMore: (ref) => unawaited(
            ref.read(movieSummaryProvider(widget.scope).notifier).loadMore(),
          ),
        ),
      ],
    );

    final noHeaderErrorBanner = header == null && paged.filterUpdate.hasFailed
        ? AppInlineErrorBanner(
            message:
                paged.filterUpdate.errorMessage ??
                l10n.baseFilterUpdateFailedMessage,
            onRetry: _notifier.retryFilter,
          )
        : null;
    final showLeading =
        (!selectionMode || widget.showHeaderLeadingInSelection) &&
        widget.headerLeading != null;
    final isFilterLoading = paged.filterUpdate.isLoading && !isInitialLoading;

    final Widget body;
    if (widget.usePinnedMobileHeader) {
      body = AppFilterResultLoadingOverlay(
        surfaceColor: widget.surfaceColor,
        protectedHeaderKey: _listHeaderKey,
        scrollController: _scrollController,
        isLoading: isFilterLoading,
        hasPreviousItems: items.isNotEmpty,
        child: _wrapLoadMoreAndScroll(
          context,
          AppPinnedSliverSection(
            key: widget.contentKey,
            headerKey: _listHeaderKey,
            before: <Widget>[
              if (showLeading) SliverToBoxAdapter(child: widget.headerLeading),
            ],
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [?header, ?noHeaderErrorBanner],
            ),
            headerBottomSpacing: widget.sectionSpacing,
            after: <Widget>[listSliver],
          ),
        ),
      );
    } else {
      body = AppFixedHeaderLayout(
        header: Column(
          key: widget.contentKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showLeading) widget.headerLeading!,
            ?header,
            ?noHeaderErrorBanner,
            SizedBox(height: widget.sectionSpacing),
          ],
        ),
        child: AppFilterResultLoadingOverlay(
          surfaceColor: widget.surfaceColor,
          isLoading: isFilterLoading,
          hasPreviousItems: items.isNotEmpty,
          child: _wrapLoadMoreAndScroll(context, listSliver),
        ),
      );
    }

    final content = widget.useMobileSelectionLayout
        ? Column(
            children: [
              Expanded(child: body),
              if (selectionMode) buildMobileBatchSelectionBottomBar(),
            ],
          )
        : body;
    return widget.registerPageRefresh
        ? AppPageRefreshScope(onRefresh: _handleRefresh, child: content)
        : content;
  }

  Widget? _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    MovieFilterState filter,
    PagedViewSnapshot<MovieListItemDto> paged,
    bool hasItems,
  ) {
    if (selectionMode) {
      return widget.useMobileSelectionLayout
          ? buildMobileBatchSelectionHeader()
          : buildGlassBatchSelectionToolbar();
    }
    if (!widget.showHeader) return null;
    final headerBuilder = widget.headerBuilder;
    if (headerBuilder != null) {
      return headerBuilder(
        context,
        MovieSummaryListHeaderArgs(
          filterState: filter,
          onApply: _applyFilter,
          total: paged.total,
          onEnterSelection: batchSelectableNumbers.isEmpty
              ? null
              : enterSelection,
          filterUpdate: paged.filterUpdate,
          onRetryFilter: () => unawaited(_notifier.retryFilter()),
        ),
      );
    }
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('movies-filter-panel'),
        scrollable: true,
        isDefault: !filter.hasActiveFilters,
        onReset: () => _applyFilter(filter.resetFilters()),
        triggerKey: const Key('movies-filter-trigger'),
        label: filter.triggerLabel(l10n),
        info: <Widget>[
          AppGlassHeaderText(
            key: widget.totalKey,
            label: l10n.moviePageMovieCount(paged.total),
          ),
        ],
        panelBuilder: (context) => MovieFilterSectionGroup(
          filterState: filter,
          onChanged: _applyFilter,
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          MovieSortMenuButton(
            triggerKey: const Key('movies-sort-trigger'),
            panelKey: const Key('movies-sort-panel'),
            filterState: filter,
            glassGrouped: true,
            onChanged: _applyFilter,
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
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: () => unawaited(_notifier.retryFilter()),
    );
  }
}
