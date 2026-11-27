import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/search/providers/catalog_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/actor_candidate_sliver.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

class CatalogSearchPage extends ConsumerStatefulWidget {
  const CatalogSearchPage({
    super.key,
    required this.initialQuery,
    required this.mobile,
    this.initialUseOnlineSearch = false,
  });

  final String initialQuery;
  final bool mobile;
  final bool initialUseOnlineSearch;

  @override
  ConsumerState<CatalogSearchPage> createState() => _CatalogSearchPageState();
}

class _CatalogSearchPageState extends ConsumerState<CatalogSearchPage>
    with SingleTickerProviderStateMixin {
  late final String _scopeKey;
  late final TextEditingController _textController;
  late final TabController _tabController;

  CatalogSearch get _notifier =>
      ref.read(catalogSearchProvider(_scopeKey).notifier);

  @override
  void initState() {
    super.initState();
    _scopeKey = _currentRouteLocationOr(
      _routeLocationFor(
        query: widget.initialQuery,
        useOnlineSearch: widget.initialUseOnlineSearch,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _notifier.bootstrap(
        initialQuery: widget.initialQuery,
        initialUseOnlineSearch: widget.initialUseOnlineSearch,
      );
    });
    _textController = TextEditingController(text: widget.initialQuery);
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex:
          ref.read(catalogSearchProvider(_scopeKey)).activeKind ==
              CatalogSearchKind.movies
          ? 0
          : 1,
    );
  }

  @override
  void didUpdateWidget(covariant CatalogSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final onlineChanged =
        oldWidget.initialUseOnlineSearch != widget.initialUseOnlineSearch;
    if (onlineChanged) {
      _notifier.setUseOnlineSearch(widget.initialUseOnlineSearch);
    }
    if (!onlineChanged && oldWidget.initialQuery == widget.initialQuery) return;
    _textController.text = widget.initialQuery;
    if (widget.initialQuery.trim().isEmpty) return;
    _notifier.submit(
      widget.initialQuery,
      useOnlineSearch: ref
          .read(catalogSearchProvider(_scopeKey))
          .useOnlineSearch,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(catalogSearchProvider(_scopeKey));
    ref.listen(catalogSearchProvider(_scopeKey).select((v) => v.activeKind), (
      _,
      nextKind,
    ) {
      final nextIndex = nextKind == CatalogSearchKind.movies ? 0 : 1;
      if (_tabController.index != nextIndex) {
        _tabController.animateTo(nextIndex);
      }
    });
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    return Material(
      color: Colors.transparent,
      child: AppFixedHeaderLayout(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CatalogSearchField(
              key: const Key('catalog-search-page-field'),
              fieldKey: const Key('catalog-search-page-input'),
              searchButtonKey: const Key('catalog-search-page-submit'),
              onlineToggleKey: const Key('catalog-search-page-online-toggle'),
              controller: _textController,
              hintText: l10n.widgetSearchHint,
              showOnlineToggle: true,
              isOnlineSearchEnabled: state.useOnlineSearch,
              onOnlineSearchToggle: _notifier.setUseOnlineSearch,
              onSubmitted: (_) => _submitSearch(),
              onSearchTap: _submitSearch,
            ),
            SizedBox(height: spacing.xs),
            _buildToolbar(context, state, l10n),
            SizedBox(height: spacing.lg),
          ],
        ),
        child: CustomScrollView(
          slivers: [
            if (state.streamStatus != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: spacing.md),
                  child: CatalogSearchStreamStatusCard(
                    status: state.streamStatus!,
                  ),
                ),
              ),
            if (state.sourceErrors.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: spacing.md),
                  child: AppNoticeCard(
                    leadingIcon: Icons.warning_amber_rounded,
                    description: l10n.searchSourceErrors(
                      state.sourceErrors.map((e) => e.sourceName).join(', '),
                    ),
                  ),
                ),
              ),
            _buildBodySliver(context, state),
            ...bottomSafeAreaSliver(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBodySliver(BuildContext context, CatalogSearchState state) {
    final l10n = AppLocalizations.of(context);
    if (state.query.isEmpty && !state.isLoading) {
      return SliverToBoxAdapter(
        child: AppEmptyState(message: l10n.widgetSearchInputPrompt),
      );
    }
    if (state.errorMessage != null) {
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: state.errorMessage!,
          onRetry: _submitSearch,
          retryKey: const Key('catalog-search-retry'),
        ),
      );
    }

    switch (state.activeKind) {
      case CatalogSearchKind.movies:
        if (!state.isOnlineSearchActive &&
            state.movieResults.isEmpty &&
            !state.isLoading) {
          return _buildLocalEmptyFallback(
            context,
            l10n.widgetSearchLocalNoMovies,
          );
        }
        final hoverActions = movieCardHoverFeatureActions(context);
        return AppSkeletonizer.sliver(
          enabled: state.isLoading,
          child: MovieSummarySliver(
            items: state.isLoading
                ? movieListItemPlaceholders(count: 12)
                : state.movieResults,
            emptyMessage: state.isOnlineSearchActive
                ? l10n.widgetSearchOnlineNoMovie
                : l10n.widgetSearchLocalNoMatchingMovies,
            onMovieTap: (movie) =>
                (widget.mobile
                        ? MobileRoutes.movieDetail(
                            movieNumber: movie.movieNumber,
                          )
                        : DesktopRoutes.movieDetail(
                            movieNumber: movie.movieNumber,
                          ))
                    .push(context),
            onMovieMenuRequest: (movie, pos) => requestMovieCollectionMenu(
              context,
              movie.movieNumber,
              pos,
              isSubscribed: movie.isSubscribed,
            ),
            onMovieToggleCollectionType: hoverActions.toggleCollectionType,
            onMovieBlacklist: hoverActions.blacklist,
            onMovieSubscriptionTap: (movie) =>
                _toggleMovieSubscription(movie.movieNumber),
            isMovieSubscriptionUpdating: (movie) =>
                state.isMovieSubscriptionUpdating(movie.movieNumber),
          ),
        );
      case CatalogSearchKind.actors:
        if (state.isOnlineSearchActive) {
          if (state.isLoading) {
            return AppSkeletonizer.sliver(
              enabled: true,
              child: ActorSummarySliver(
                items: actorListItemPlaceholders(count: 8),
              ),
            );
          }
          if (state.actorCandidates.isEmpty) {
            return ActorSummarySliver(
              items: const [],
              emptyMessage: l10n.widgetSearchOnlineNoActor,
            );
          }
          return ActorCandidateSliver(
            candidates: state.actorCandidates,
            importingCandidateIds: state.importingActorCandidateIds,
            onOpenActor: (c) {
              if (c.existingActorId case final id?) _openActor(id);
            },
            onImport: (c) => _importActorCandidate(c.candidateId),
          );
        }
        if (state.actorResults.isEmpty && !state.isLoading) {
          return _buildLocalEmptyFallback(
            context,
            l10n.widgetSearchLocalNoActors,
          );
        }
        return AppSkeletonizer.sliver(
          enabled: state.isLoading,
          child: ActorSummarySliver(
            items: state.isLoading
                ? actorListItemPlaceholders(count: 12)
                : state.actorResults,
            emptyMessage: l10n.widgetSearchLocalNoMatchingActors,
            onActorTap: (actor) => _openActor(actor.id),
            onActorSubscriptionTap: (actor) =>
                _toggleActorSubscription(actor.id),
            isActorSubscriptionUpdating: (actor) =>
                state.isActorSubscriptionUpdating(actor.id),
          ),
        );
    }
  }

  Widget _buildToolbar(
    BuildContext context,
    CatalogSearchState state,
    AppLocalizations l10n,
  ) {
    final tabs = AppTabBar(
      controller: _tabController,
      tabAlignment: widget.mobile ? TabAlignment.start : null,
      onTap: (index) => _notifier.setActiveKind(
        index == 0 ? CatalogSearchKind.movies : CatalogSearchKind.actors,
      ),
      tabs: [
        Tab(text: l10n.widgetSearchTabMovies),
        Tab(text: l10n.widgetSearchTabActors),
      ],
    );
    final showMovieControls =
        state.activeKind == CatalogSearchKind.movies &&
        !state.isOnlineSearchActive &&
        !state.useOnlineSearch &&
        state.query.isNotEmpty;
    if (!showMovieControls) return tabs;

    final spacing = context.appSpacing;
    final sortButton = _buildMovieSortButton(l10n, state);
    if (widget.mobile) {
      return Row(
        children: [
          Expanded(child: tabs),
          SizedBox(width: spacing.xs),
          AppGlassFilterIconButton(
            key: const Key('catalog-search-filter-trigger'),
            summary: _movieFilterSummary(l10n, state),
            isActive: state.hasActiveMovieFilters,
            onPressed: () => showMobileMovieFilterDrawer(
              context,
              current: state.movieFilter,
              onChanged: _notifier.applyMovieFilter,
              resetBuilder: _resetSearchMovieFilter,
              isDefault: (v) =>
                  !CatalogSearchState.hasActiveMovieFilterConditions(v),
            ),
          ),
          SizedBox(width: spacing.xs),
          sortButton,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: tabs),
        SizedBox(width: spacing.md),
        AppGlassFilterPopover(
          panelKey: const Key('catalog-search-filter-panel'),
          triggerKey: const Key('catalog-search-filter-trigger'),
          label: _movieFilterSummary(l10n, state),
          tooltip: l10n.baseFilterTooltip,
          isDefault: !state.hasActiveMovieFilters,
          onReset: () => _notifier.applyMovieFilter(
            _resetSearchMovieFilter(state.movieFilter),
          ),
          scrollable: true,
          panelBuilder: (context) => MovieFilterSectionGroup(
            filterState: state.movieFilter,
            onChanged: _notifier.applyMovieFilter,
          ),
        ),
        SizedBox(width: spacing.xs),
        AppGlassHeaderGroup(children: [sortButton]),
      ],
    );
  }

  Widget _buildMovieSortButton(
    AppLocalizations l10n,
    CatalogSearchState state,
  ) {
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final selectedField = visibleMovieSortField(
      state.movieSortField ?? MovieSortField.releaseDate,
      statsEnabled: statsEnabled,
    );
    return AppSortMenuButton<MovieSortField>(
      fields: visibleMovieSortFields(statsEnabled: statsEnabled),
      selectedField: state.movieSortField == null ? null : selectedField,
      allowDefaultOption: true,
      defaultOptionLabel: l10n.searchSortRelevance,
      fieldLabelBuilder: (v) => v.labelWith(l10n),
      onFieldChanged: (v) =>
          _notifier.setMovieSort(field: v, direction: state.movieSortDirection),
      selectedDirection: state.movieSortDirection,
      onDirectionChanged: (v) => _notifier.setMovieSort(
        field: state.movieSortField == null ? null : selectedField,
        direction: v,
      ),
      directionVisibleWhen: (v) => v != null,
      useDrawer: widget.mobile,
      iconOnly: widget.mobile,
      glassGrouped: !widget.mobile,
      triggerKey: const Key('catalog-search-sort-trigger'),
      panelKey: const Key('catalog-search-sort-panel'),
      drawerKey: const Key('catalog-search-sort-drawer'),
      fieldKeyBuilder: (v) => Key('catalog-search-sort-field-${v.name}'),
      directionKeyBuilder: (v) =>
          Key('catalog-search-sort-direction-${v.name}'),
      defaultOptionKey: const Key('catalog-search-sort-relevance'),
    );
  }

  String _movieFilterSummary(AppLocalizations l10n, CatalogSearchState state) {
    if (!state.hasActiveMovieFilters) return l10n.baseFilterTooltip;
    final f = state.movieFilter;
    final labels = [
      if (f.status != MovieStatusFilter.all) f.status.labelWith(l10n),
      if (f.watchStatus != MovieWatchStatusFilter.all)
        f.watchStatus.labelWith(l10n),
      if (f.collectionType != MovieCollectionTypeFilter.all)
        f.collectionType.labelWith(l10n),
      if (f.numberSource != MovieNumberSourceFilter.all)
        f.numberSource.labelWith(l10n),
      if (f.years.isNotEmpty) movieFilterYearsLabel(f.years, l10n),
      if (f.hasInteractionRange) f.interaction.localizedSummaryLabel(l10n),
      if (f.hasActorAgeRange)
        movieActorAgeRangeLabel(f.actorAgeMin, f.actorAgeMax, l10n),
      if (f.resolution != null) f.resolution!.label,
    ];
    return labels.isEmpty ? l10n.baseFilterTooltip : labels.join(' · ');
  }

  MovieFilterState _resetSearchMovieFilter(MovieFilterState current) =>
      initialCatalogSearchMovieFilter.copyWith(
        sortField: current.sortField,
        sortDirection: current.sortDirection,
        dimensionSortId: current.dimensionSortId,
      );

  Widget _buildLocalEmptyFallback(BuildContext context, String message) {
    return SliverToBoxAdapter(
      child: AppEmptyState(
        message: message,
        icon: Icons.travel_explore,
        onRetry: () {
          _notifier.setUseOnlineSearch(true);
          _submitSearch();
        },
        retryLabel: AppLocalizations.of(context).widgetSearchFetchExternal,
        retryKey: const Key('catalog-search-online-fallback'),
      ),
    );
  }

  void _openActor(int actorId) {
    final route = widget.mobile
        ? MobileRoutes.actorDetail(actorId: actorId)
        : DesktopRoutes.actorDetail(actorId: actorId);
    route.push(context);
  }

  Future<void> _importActorCandidate(String candidateId) async {
    try {
      final actor = await _notifier.importActorCandidate(candidateId);
      if (!mounted || actor == null) return;
      showToast(
        AppLocalizations.of(context).actorCandidateImportSuccess,
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.actorCandidateImportFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  void _submitSearch() {
    final query = _textController.text;
    final trimmed = query.trim();
    final useOnline = ref
        .read(catalogSearchProvider(_scopeKey))
        .useOnlineSearch;
    final targetLocation = _routeLocationFor(
      query: query,
      useOnlineSearch: useOnline,
    );
    final currentLocation = _currentRouteLocationOr(targetLocation);

    if (widget.mobile &&
        trimmed.isEmpty &&
        currentLocation == mobileSearchPath) {
      return;
    }
    if (targetLocation == currentLocation &&
        widget.initialUseOnlineSearch == useOnline &&
        (widget.mobile || trimmed.isNotEmpty)) {
      _notifier.submit(query, useOnlineSearch: useOnline);
      return;
    }

    final route = widget.mobile
        ? MobileRoutes.search(query: trimmed, useOnlineSearch: useOnline)
        : DesktopRoutes.search(query: query, useOnlineSearch: useOnline);
    route.push(context);
  }

  Future<void> _toggleMovieSubscription(String movieNumber) async {
    final result = await _notifier.toggleMovieSubscription(movieNumber);
    if (mounted) {
      showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
    }
  }

  Future<void> _toggleActorSubscription(int actorId) async {
    final result = await _notifier.toggleActorSubscription(actorId);
    if (mounted) {
      showActorSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
    }
  }

  String _currentRouteLocationOr(String fallback) {
    try {
      return GoRouterState.of(context).uri.toString();
    } catch (_) {
      return fallback;
    }
  }

  String _routeLocationFor({
    required String query,
    required bool useOnlineSearch,
  }) {
    final trimmed = query.trim();
    return widget.mobile
        ? MobileRoutes.search(
            query: trimmed,
            useOnlineSearch: useOnlineSearch,
          ).location
        : DesktopRoutes.search(
            query: trimmed,
            useOnlineSearch: useOnlineSearch,
          ).location;
  }
}
