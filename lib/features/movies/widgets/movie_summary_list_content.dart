import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_batch_selection.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_paged_list_shell.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';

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

class MovieSummaryListHeader {
  const MovieSummaryListHeader({
    required this.builder,
    this.leading,
    this.pinned = false,
    this.showLeadingInSelection = false,
  });

  final MovieSummaryListHeaderBuilder builder;
  final Widget? leading;
  final bool pinned;
  final bool showLeadingInSelection;
}

/// Riverpod 版影片列表共用渲染壳。
class MovieSummaryListContent extends ConsumerStatefulWidget {
  const MovieSummaryListContent({
    super.key,
    required this.scope,
    required this.mobile,
    required this.onMovieTap,
    this.header,
    this.surfaceColor,
    this.scrollStorageKey,
    this.emptyMessage,
    this.emptyBuilder,
    this.registerPageRefresh,
    this.onRefresh,
    this.enableSelection = true,
    this.showActorNames = true,
    this.trailingLabelForMovie,
  });

  final MovieSummaryScope scope;
  final bool mobile;
  final void Function(BuildContext context, String movieNumber) onMovieTap;
  final MovieSummaryListHeader? header;
  final Color? surfaceColor;
  final PageStorageKey<String>? scrollStorageKey;
  final String? emptyMessage;
  final WidgetBuilder? emptyBuilder;
  final bool? registerPageRefresh;
  final Future<void> Function()? onRefresh;
  final bool enableSelection;
  final bool showActorNames;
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

  @override
  MovieBatchToggleExecutor get batchSubscriptionExecutor =>
      _notifier.batchToggleSubscription;

  @override
  MovieBlacklistBatchExecutor get batchBlacklistExecutor =>
      _notifier.blacklistMovies;

  @override
  List<String> get batchSelectableNumbers => [
    for (final movie
        in ref.read(movieSummaryProvider(widget.scope)).value?.paged.items ??
            const <MovieListItemDto>[])
      movie.movieNumber,
  ];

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
    _notifier.applyMovieFilter(nextState);
  }

  Future<void> _toggleMovieSubscription(String movieNumber) async {
    final result = await _notifier.toggleSubscription(movieNumber);
    if (!mounted) return;
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  Future<void> _handleRefresh() async {
    final onRefresh = widget.onRefresh;
    if (onRefresh != null) {
      await onRefresh();
      return;
    }
    await _notifier.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(
      movieSummaryProvider(widget.scope).select((asyncState) {
        final filterState = asyncState.value?.filter;
        final tagIds = filterState?.tagIds ?? widget.scope.initialTagIds;
        final tagMatch = filterState?.tagMatch ?? widget.scope.initialTagMatch;
        return (
          paged: pagedViewSnapshot(asyncState, (state) => state.paged),
          filter:
              filterState?.movie ??
              widget.scope.initialMovieFilter ??
              MovieFilterState.initial,
          hasActiveTagFilter:
              widget.scope.source != MovieSummarySource.tags &&
              (!listEquals(tagIds, widget.scope.initialTagIds) ||
                  (tagIds.isNotEmpty &&
                      tagMatch != widget.scope.initialTagMatch)),
          currentPage: asyncState.value?.paged.currentPage ?? 0,
          updating:
              asyncState.value?.subscriptionUpdatingMovieNumbers ??
              const <String>{},
        );
      }),
    );
    final paged = view.paged;
    final filter = view.filter;
    final hasActiveFilters =
        filter.hasActiveFiltersComparedTo(
          widget.scope.initialMovieFilter ?? MovieFilterState.initial,
        ) ||
        view.hasActiveTagFilter;
    final items = paged.items;
    final isInitialLoading =
        items.isEmpty &&
        paged.initialError == null &&
        (paged.isInitialLoading || view.currentPage == 0);
    final initialErrorMessage = paged.initialError != null
        ? widget.scope.errorText(l10n)
        : null;

    ref.listen(movieCollectionTypeEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null ||
          changes.isEmpty ||
          filter.collectionType != MovieCollectionTypeFilter.single ||
          !selectionMode) {
        return;
      }
      final removed = <String>[
        for (final change in changes)
          if (change.targetType == MovieCollectionType.collection &&
              selectedIds.contains(change.movieNumber))
            change.movieNumber,
      ];
      if (removed.isNotEmpty) {
        removeSelection(removed);
      }
    });

    final header = _buildHeader(filter, paged);
    final moviesSliver = AppSkeletonizer.sliver(
      enabled: isInitialLoading,
      child: MovieSummarySliver(
        items: isInitialLoading ? movieListItemPlaceholders(count: 24) : items,
        errorMessage: initialErrorMessage,
        onErrorRetry: _notifier.reload,
        showActorNames: widget.showActorNames,
        trailingLabelForMovie: widget.trailingLabelForMovie,
        emptyMessage: hasActiveFilters
            ? l10n.moviePageEmptyNoMatches
            : (widget.emptyMessage ?? l10n.moviePageEmptyNoMovies),
        emptyBuilder: hasActiveFilters ? null : widget.emptyBuilder,
        actions: MovieSummaryActions(
          onTap: (movie) => selectionAwareTap(
            movie.movieNumber,
            () => widget.onMovieTap(context, movie.movieNumber),
          )(),
          onMenuRequest: (movie, globalPosition) =>
              showMovieCollectionFeatureActionMenu(
                context: context,
                movieNumber: movie.movieNumber,
                globalPosition: globalPosition,
                isSubscribed: movie.isSubscribed,
                isBlacklisted: movie.isBlacklisted,
                isWatched: movie.watchProgress?.finished ?? false,
                movieTitle: movie.title,
                movieCoverUrl: movie.preferredCoverUrl,
                mobile: widget.mobile,
                onBlacklisted: () =>
                    _notifier.removeMovies(<String>[movie.movieNumber]),
                onEnterSelection: widget.enableSelection && widget.mobile
                    ? () => enterSelection(initial: movie.movieNumber)
                    : null,
              ),
          onSubscriptionTap: (movie) =>
              _toggleMovieSubscription(movie.movieNumber),
          isSubscriptionUpdating: (movie) =>
              view.updating.contains(movie.movieNumber),
          enableFeatureActions: true,
          onBlacklisted: (movie) =>
              _notifier.removeMovies(<String>[movie.movieNumber]),
        ),
        selection: widget.enableSelection
            ? MovieSummarySelection<MovieListItemDto>(
                active: selectionMode,
                isSelected: (movie) => isSelected(movie.movieNumber),
                onToggle: (movie) => handleSelectTap(movie.movieNumber),
                onLongPress: widget.mobile
                    ? (movie) => selectionLongPressHandler(movie.movieNumber)()
                    : null,
              )
            : null,
      ),
    );

    final noHeaderErrorBanner = header == null && paged.filterUpdate.hasFailed
        ? AppInlineErrorBanner(
            message:
                paged.filterUpdate.errorMessage ??
                l10n.baseFilterUpdateFailedMessage,
            onRetry: _notifier.retryFilter,
          )
        : null;
    final headerConfig = widget.header;
    final showLeading =
        headerConfig?.leading != null &&
        (!selectionMode || headerConfig!.showLeadingInSelection);

    return MoviePagedListShell(
      mobile: widget.mobile,
      pinned: headerConfig?.pinned ?? false,
      scrollController: _scrollController,
      headerKey: _listHeaderKey,
      scrollStorageKey: widget.scrollStorageKey,
      surfaceColor:
          widget.surfaceColor ??
          (widget.mobile
              ? context.appColors.surfaceCard
              : context.appColors.surfaceElevated),
      leading: showLeading ? headerConfig!.leading : null,
      header: header ?? noHeaderErrorBanner,
      isFilterLoading: paged.filterUpdate.isLoading && !isInitialLoading,
      hasPreviousItems: items.isNotEmpty,
      canLoadMore: () =>
          ref
              .read(movieSummaryProvider(widget.scope))
              .value
              ?.paged
              .canAutoLoadMore ??
          false,
      onLoadMore: _notifier.loadMore,
      onRefresh: _handleRefresh,
      registerPageRefresh: widget.registerPageRefresh,
      bottomBar: widget.enableSelection && widget.mobile && selectionMode
          ? buildMobileBatchSelectionBottomBar()
          : null,
      slivers: [
        SliverMainAxisGroup(
          slivers: [
            if (!paged.filterUpdate.hasFailed || items.isNotEmpty) moviesSliver,
            PagedLoadMoreFooterSliver(
              watchFooter: (ref) => ref.watch(
                movieSummaryProvider(
                  widget.scope,
                ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
              ),
              onLoadMore: (ref) => ref
                  .read(movieSummaryProvider(widget.scope).notifier)
                  .loadMore(),
            ),
          ],
        ),
      ],
    );
  }

  Widget? _buildHeader(
    MovieFilterState filter,
    PagedViewSnapshot<MovieListItemDto> paged,
  ) {
    if (selectionMode) {
      return widget.mobile
          ? buildMobileBatchSelectionHeader()
          : buildGlassBatchSelectionToolbar();
    }
    final headerBuilder = widget.header?.builder;
    if (headerBuilder == null) return null;
    return headerBuilder(
      context,
      MovieSummaryListHeaderArgs(
        filterState: filter,
        onApply: _applyFilter,
        total: paged.total,
        onEnterSelection:
            widget.enableSelection && batchSelectableNumbers.isNotEmpty
            ? enterSelection
            : null,
        filterUpdate: paged.filterUpdate,
        onRetryFilter: _notifier.retryFilter,
      ),
    );
  }
}
