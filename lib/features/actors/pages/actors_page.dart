import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_filter_sections.dart';
import 'package:sakuramedia/features/actors/widgets/actor_list_controls.dart';
import 'package:sakuramedia/features/actors/widgets/actor_merge_dialog.dart';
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
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

/// 女优列表双端共享页：桌面固定顶栏+玻璃浮层筛选，移动吸顶顶栏+底部抽屉筛选。
class ActorsPage extends ConsumerStatefulWidget {
  const ActorsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<ActorsPage> createState() => _ActorsPageState();
}

class _ActorsPageState extends ConsumerState<ActorsPage>
    with MultiSelectStateMixin<ActorsPage, int> {
  static const _desktopScope = 'desktop:actors:list';
  static const _mobileScope = 'mobile:actors:list';

  late final ScrollController _scrollController;
  late final TextEditingController _searchController;
  final GlobalKey _listHeaderKey = GlobalKey();
  bool _searchExpanded = false;
  bool _isBatchOperating = false;

  String get _scope => widget.mobile ? _mobileScope : _desktopScope;

  @override
  List<int> get selectionOrderedIds =>
      ref
          .read(actorSummaryProvider(_scope))
          .value
          ?.paged
          .items
          .map((item) => item.id)
          .toList() ??
      const <int>[];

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
    if (selectionMode) {
      exitSelection();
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

  Future<void> _mergeSelectedActors(List<ActorListItemDto> visibleItems) async {
    if (_isBatchOperating) return;
    final selected = visibleItems.where((item) => isSelected(item.id)).toList();
    if (selected.length < 2) return;
    setState(() => _isBatchOperating = true);
    final result = await showActorMergeSelectionDialog(
      context,
      selectedActors: selected,
      api: ref.read(actorsApiProvider),
    );
    if (!mounted) return;
    setState(() => _isBatchOperating = false);
    if (result == null) return;
    ref
        .read(actorMutationEventsProvider.notifier)
        .reportUpdated(result.actor.summary);
    ref
        .read(actorRemovalEventsProvider.notifier)
        .reportRemoved(result.sourceActorIds);
    exitSelection();
    showToast(
      AppLocalizations.of(
        context,
      ).actorMergeCompleted(result.sourceActorIds.length),
      tone: AppToastTone.success,
    );
  }

  Future<void> _deleteSelectedActors(
    List<ActorListItemDto> visibleItems,
  ) async {
    if (_isBatchOperating) return;
    final l10n = AppLocalizations.of(context);
    final selected = visibleItems.where((item) => isSelected(item.id)).toList();
    if (selected.isEmpty) return;
    final deletable = selected.where((item) => item.movieCount == 0).toList();
    final skippedInUse = selected.length - deletable.length;
    if (deletable.isEmpty) {
      showToast(l10n.actorBatchDeleteAllInUse, tone: AppToastTone.warning);
      return;
    }
    final message = skippedInUse > 0
        ? l10n.actorBatchDeleteConfirmSkippedMessage(
            deletable.length,
            skippedInUse,
          )
        : l10n.actorBatchDeleteConfirmMessage(deletable.length);

    setState(() => _isBatchOperating = true);
    final deletedIds = <int>[];
    final failedIds = <int>[];
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.actorBatchDeleteConfirmTitle,
      message: message,
      confirmLabel: l10n.commonDelete,
      danger: true,
      failureFallback: l10n.actorDeleteFailed,
      onConfirm: () async {
        final api = ref.read(actorsApiProvider);
        for (final actor in deletable) {
          try {
            await api.deleteActor(actorId: actor.id);
            deletedIds.add(actor.id);
          } catch (_) {
            failedIds.add(actor.id);
          }
        }
        if (deletedIds.isEmpty && failedIds.isNotEmpty) {
          throw Exception('Batch actor deletion failed');
        }
      },
    );
    if (!mounted) return;
    setState(() => _isBatchOperating = false);
    if (!confirmed || deletedIds.isEmpty) return;
    ref.read(actorRemovalEventsProvider.notifier).reportRemoved(deletedIds);
    final totalSkipped = skippedInUse + failedIds.length;
    if (totalSkipped == 0) {
      exitSelection();
      showToast(
        l10n.actorBatchDeleteSuccessToast(deletedIds.length),
        tone: AppToastTone.success,
      );
    } else {
      removeSelection(deletedIds);
      showToast(
        l10n.actorBatchDeletePartialToast(deletedIds.length, totalSkipped),
        tone: AppToastTone.warning,
      );
    }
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
    final l10n = AppLocalizations.of(context);
    final visibleIds = snapshot.items.map((item) => item.id).toList();

    return MoviePagedListShell(
      mobile: mobile,
      pinned: mobile,
      scrollController: _scrollController,
      headerKey: _listHeaderKey,
      scrollStorageKey: PageStorageKey<String>(_scope),
      surfaceColor: mobile
          ? context.appColors.surfaceCard.withValues(alpha: 0.9)
          : null,
      leading: mobile && !selectionMode
          ? AppMobilePageTitle(title: l10n.routeActorsTitle)
          : null,
      header: selectionMode
          ? (mobile
                ? AppMobileSelectionHeader(
                    selectionLabel: l10n.actorSelectionCount(selectedCount),
                    onExitSelection: _isBatchOperating ? null : exitSelection,
                    selectAllTooltip: isAllSelected(visibleIds)
                        ? l10n.widgetMovieDeselectAll
                        : l10n.widgetMovieSelectAllWithCount(visibleIds.length),
                    onToggleAll: (_isBatchOperating || visibleIds.isEmpty)
                        ? null
                        : () => toggleSelectAll(visibleIds),
                  )
                : ActorListDesktopSelectionHeader(
                    selectedCount: selectedCount,
                    visibleCount: visibleIds.length,
                    allSelected: isAllSelected(visibleIds),
                    busy: _isBatchOperating,
                    onToggleAll: () => toggleSelectAll(visibleIds),
                    onExitSelection: exitSelection,
                    onMergeSelected: () => _mergeSelectedActors(snapshot.items),
                    onDeleteSelected: () =>
                        _deleteSelectedActors(snapshot.items),
                  ))
          : (mobile
                ? ActorListMobileHeader(
                    total: snapshot.total,
                    hasItems: snapshot.items.isNotEmpty,
                    filter: filter,
                    filterUpdate: snapshot.filterUpdate,
                    searchExpanded: _searchExpanded,
                    searchController: _searchController,
                    onToggleSearch: _toggleSearch,
                    onSearchQueryChanged: _applySearchQuery,
                    onOpenFilterDrawer: _openMobileFilterDrawer,
                    onApplyFilter: _applyFilter,
                    onRetryFilter: _retryFilter,
                    onEnterSelection: enterSelection,
                  )
                : ActorListDesktopHeader(
                    total: snapshot.total,
                    hasItems: snapshot.items.isNotEmpty,
                    filter: filter,
                    filterUpdate: snapshot.filterUpdate,
                    onApplyFilter: _applyFilter,
                    onSearchQueryChanged: _applySearchQuery,
                    onResetFilters: _resetFilters,
                    onRetryFilter: _retryFilter,
                    onEnterSelection: enterSelection,
                  )),
      bottomBar: mobile && selectionMode
          ? ActorListMobileSelectionBottomBar(
              selectedCount: selectedCount,
              busy: _isBatchOperating,
              onMergeSelected: () => _mergeSelectedActors(snapshot.items),
              onDeleteSelected: () => _deleteSelectedActors(snapshot.items),
            )
          : null,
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
      if (!filter.hasActiveFilters && !selectionMode)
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
                selectionMode: selectionMode,
                isActorSelected: (actor) => isSelected(actor.id),
                onActorSelectToggle: (actor) => handleSelectTap(actor.id),
                onActorLongPress: widget.mobile && !selectionMode
                    ? (actor) => enterSelection(initial: actor.id)
                    : null,
                onActorTap: (actor) => selectionMode
                    ? handleSelectTap(actor.id)
                    : selectionAwareTap(
                        actor.id,
                        () => _openActorDetail(actor.id),
                      )(),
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
