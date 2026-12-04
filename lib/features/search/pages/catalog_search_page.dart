import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/desktop_movie_filter_bar.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/search/providers/catalog_search_provider.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/actor_candidate_sliver.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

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
    final imageSearchEnabled = ref.watch(imageSearchEnabledProvider);

    return Material(
      color: Colors.transparent,
      child: AppFixedHeaderLayout(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CatalogSearchField(
              controller: _textController,
              hintText: l10n.widgetSearchHint,
              onSubmitted: (_) => _submitSearch(),
              onSearchTap: _submitSearch,
              extraActions: <Widget>[
                if (imageSearchEnabled) ...<Widget>[
                  AppIconButton(
                    key: const Key('catalog-search-text-image-button'),
                    tooltip: l10n.widgetSearchTextImageTooltip,
                    semanticLabel: l10n.widgetSearchTextImageTooltip,
                    icon: const Icon(Icons.text_fields_rounded),
                    onPressed: _openTextImageSearch,
                  ),
                  AppIconButton(
                    key: const Key('catalog-search-image-button'),
                    tooltip: l10n.widgetSearchImageSearchTooltip,
                    semanticLabel: l10n.widgetSearchImageSearchTooltip,
                    icon: const Icon(Icons.image_search_outlined),
                    onPressed: _openImageSearch,
                  ),
                ],
                AppIconButton(
                  tooltip: l10n.widgetSearchOnlineToggleTooltip,
                  semanticLabel: l10n.widgetSearchOnlineToggleTooltip,
                  icon: const Icon(Icons.public_rounded),
                  isSelected: state.useOnlineSearch,
                  onPressed: () =>
                      _notifier.setUseOnlineSearch(!state.useOnlineSearch),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            _buildToolbar(context, state, l10n),
            SizedBox(height: spacing.lg),
          ],
        ),
        child: AppPagedLoadMoreScope(
          canLoadMore: () {
            final current = ref.read(catalogSearchProvider(_scopeKey));
            return switch (current.activeKind) {
              CatalogSearchKind.movies =>
                current.hasMoreMovies &&
                    !current.isLoadingMoreMovies &&
                    current.movieLoadMoreError == null,
              CatalogSearchKind.actors =>
                current.hasMoreActors &&
                    !current.isLoadingMoreActors &&
                    current.actorLoadMoreError == null,
            };
          },
          onLoadMore: () {
            final current = ref.read(catalogSearchProvider(_scopeKey));
            return switch (current.activeKind) {
              CatalogSearchKind.movies => _notifier.loadMoreMovies(),
              CatalogSearchKind.actors => _notifier.loadMoreActors(),
            };
          },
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
              if (!state.isOnlineSearchActive &&
                  state.query.isNotEmpty &&
                  !state.isLoading &&
                  state.errorMessage == null)
                SliverToBoxAdapter(
                  child: switch (state.activeKind) {
                    CatalogSearchKind.movies => AppPagedLoadMoreFooter(
                      isLoading: state.isLoadingMoreMovies,
                      errorMessage: state.movieLoadMoreError,
                      onRetry: _notifier.loadMoreMovies,
                    ),
                    CatalogSearchKind.actors => AppPagedLoadMoreFooter(
                      isLoading: state.isLoadingMoreActors,
                      errorMessage: state.actorLoadMoreError,
                      onRetry: _notifier.loadMoreActors,
                    ),
                  },
                ),
              ...bottomSafeAreaSliver(context),
            ],
          ),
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
        return AppSkeletonizer.sliver(
          enabled: state.isLoading,
          child: MovieSummarySliver(
            items: state.isLoading
                ? movieListItemPlaceholders(count: 12)
                : state.movieResults,
            emptyMessage: state.isOnlineSearchActive
                ? l10n.widgetSearchOnlineNoMovie
                : l10n.widgetSearchLocalNoMatchingMovies,
            actions: MovieSummaryActions(
              onTap: (movie) => context.push(
                AppPaths.movieDetail(movie.movieNumber, mobile: widget.mobile),
              ),
              onMenuRequest: (movie, pos) => requestMovieCollectionMenu(
                context,
                movie.movieNumber,
                pos,
                isSubscribed: movie.isSubscribed,
                isBlacklisted: movie.isBlacklisted,
                isWatched: movie.watchProgress?.finished ?? false,
                movieTitle: movie.title,
                movieCoverUrl: movie.preferredCoverUrl,
                mobile: widget.mobile,
              ),
              onSubscriptionTap: (movie) =>
                  _toggleMovieSubscription(movie.movieNumber),
              isSubscriptionUpdating: (movie) =>
                  state.isMovieSubscriptionUpdating(movie.movieNumber),
              enableFeatureActions: true,
            ),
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
    final showCounts =
        !state.isOnlineSearchActive &&
        !state.useOnlineSearch &&
        state.query.isNotEmpty &&
        !state.isLoading &&
        state.errorMessage == null;
    final tabs = AppTabBar(
      controller: _tabController,
      tabAlignment: widget.mobile ? TabAlignment.start : null,
      onTap: (index) => _notifier.setActiveKind(
        index == 0 ? CatalogSearchKind.movies : CatalogSearchKind.actors,
      ),
      tabs: [
        Tab(
          text: showCounts
              ? l10n.widgetSearchTabMoviesCount(state.movieTotal)
              : l10n.widgetSearchTabMovies,
        ),
        Tab(
          text: showCounts
              ? l10n.widgetSearchTabActorsCount(state.actorTotal)
              : l10n.widgetSearchTabActors,
        ),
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

    void resetSearch() =>
        _notifier.applyMovieFilter(_resetSearchMovieFilter(state.movieFilter));
    final secondaryBar = DesktopMovieFilterBar.buildSecondaryBar(
      context,
      ref,
      filterState: state.movieFilter,
      onChanged: _notifier.applyMovieFilter,
      onResetAll: resetSearch,
      compact: true,
      defaultCollectionType: MovieCollectionTypeFilter.all,
    );

    final filterAndSort = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DesktopMovieFilterBar(
          filterState: state.movieFilter,
          onChanged: _notifier.applyMovieFilter,
          onResetAll: resetSearch,
          compact: true,
          defaultCollectionType: MovieCollectionTypeFilter.all,
        ),
        SizedBox(width: spacing.xs),
        AppGlassHeaderGroup(children: [sortButton]),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 680) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tabs,
                  SizedBox(height: spacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: filterAndSort,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: tabs),
                SizedBox(width: spacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: filterAndSort,
                  ),
                ),
              ],
            );
          },
        ),
        if (secondaryBar != null) ...[
          SizedBox(height: spacing.sm),
          secondaryBar,
        ],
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
      defaultOptionLabel: l10n.searchSortRelevance,
      fieldLabelBuilder: (v) => v.labelWith(l10n),
      selectedDirection: state.movieSortDirection,
      onSortChanged: (field, direction, _) =>
          _notifier.setMovieSort(field: field, direction: direction),
      directionVisibleWhen: (v) => v != null,
      useDrawer: widget.mobile,
      glassGrouped: !widget.mobile,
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
      ),
    );
  }

  void _openTextImageSearch() {
    context.push(
      AppPaths.imageSearch(
        mode: ImageSearchInputKind.text.name,
        mobile: widget.mobile,
      ),
    );
  }

  Future<void> _openImageSearch() async {
    final l10n = AppLocalizations.of(context);
    try {
      final pickedFile = widget.mobile
          ? await pickMobileImageSearchFile(l10n: l10n)
          : await pickImageSearchFile(l10n: l10n);
      if (pickedFile == null || !mounted) return;
      final draftId = saveImageSearchDraft(
        context,
        fileName: pickedFile.fileName,
        bytes: pickedFile.bytes,
        mimeType: pickedFile.mimeType,
      );
      context.push(
        AppPaths.imageSearch(draftId: draftId, mobile: widget.mobile),
      );
    } on ImageSearchFilePickerException catch (error) {
      if (mounted) showToast(error.message, tone: AppToastTone.error);
    } catch (_) {
      if (mounted) {
        showToast(
          widget.mobile
              ? l10n.overviewImagePickFailed
              : l10n.shellImagePickFailed,
          tone: AppToastTone.error,
        );
      }
    }
  }

  void _openActor(int actorId) {
    context.push(AppPaths.actorDetail(actorId, mobile: widget.mobile));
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

    context.push(
      AppPaths.search(
        query: query,
        useOnlineSearch: useOnline,
        mobile: widget.mobile,
      ),
    );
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
  }) => AppPaths.search(
    query: query,
    useOnlineSearch: useOnlineSearch,
    mobile: widget.mobile,
  );
}
