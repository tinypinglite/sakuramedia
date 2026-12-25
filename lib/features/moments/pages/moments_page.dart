import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/providers/moment_collections_overview_provider.dart';
import 'package:sakuramedia/features/moments/providers/moments_provider.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/features/moments/widgets/moment_collection_dialogs.dart';
import 'package:sakuramedia/features/moments/widgets/moment_filter_sections.dart';
import 'package:sakuramedia/features/moments/widgets/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/widgets/moment_preview_flow.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_overview_rail.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum _MomentMobileAction { play, openMovie, addToCollection, select, delete }

const List<BatchOperationType> _momentBatchOperations = <BatchOperationType>[
  BatchOperationType.momentCollectionAdd,
  BatchOperationType.momentCollectionRemove,
  BatchOperationType.mediaPointDelete,
];

class MomentsContent extends ConsumerStatefulWidget {
  const MomentsContent({super.key, required this.mobile, this.enabled = true});

  final bool mobile;

  /// 所在 Tab 是否可见；隐藏的 keep-alive Tab 不应继续自动补页。
  final bool enabled;

  @override
  ConsumerState<MomentsContent> createState() => _MomentsContentState();
}

class _MomentsContentState extends ConsumerState<MomentsContent>
    with MultiSelectStateMixin<MomentsContent, int> {
  final _listHeaderKey = GlobalKey();
  final _scrollController = ScrollController();

  bool get _isMobile => widget.mobile;
  String get _fallbackPath =>
      _isMobile ? mobileOverviewPath : desktopMomentsPath;

  @override
  List<int> get selectionOrderedIds =>
      ref
          .read(momentsProvider)
          .value
          ?.paged
          .items
          .map((item) => item.pointId)
          .toList() ??
      const <int>[];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    ref.listen(momentCollectionMutationEventsProvider, (_, next) {
      if (next.value != null) {
        ref.read(momentCollectionsOverviewProvider.notifier).refresh();
        if (ref
                .read(momentsProvider)
                .value
                ?.filter
                .collectionMembership
                .isFiltered ==
            true) {
          ref.read(momentsProvider.notifier).refresh();
        }
      }
    });
    ref.listen(momentsProvider.select((async) => async.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) exitSelection();
    });

    final paged = ref.watch(
      momentsProvider.select(
        (async) => pagedViewSnapshot(async, (state) => state.paged),
      ),
    );
    final collectionsAsync = ref.watch(momentCollectionsOverviewProvider);
    final filter = ref.watch(
      momentsProvider.select(
        (async) => async.value?.filter ?? initialMomentsFilter,
      ),
    );
    final submitting = selectionMode
        ? watchBatchOperationSubmitting(ref, _momentBatchOperations)
        : false;

    final sliver = AppPinnedSliverSection(
      headerKey: _listHeaderKey,
      before: [
        SliverToBoxAdapter(
          child: _buildCollectionsSection(context, collectionsAsync),
        ),
      ],
      header: selectionMode
          ? _buildSelectionHeader(context, paged.items, submitting: submitting)
          : _buildHeader(context, paged, filter),
      headerBottomSpacing: _isMobile
          ? context.appSpacing.md
          : context.appSpacing.lg,
      after: [
        _buildBody(context, paged, filter),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            momentsProvider.select(
              (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
            ),
          ),
          onLoadMore: (ref) => ref.read(momentsProvider.notifier).loadMore(),
        ),
      ],
    );

    final page = AppFilterResultLoadingOverlay(
      surfaceColor: _isMobile
          ? context.appColors.surfaceCard
          : context.appColors.surfacePage,
      protectedHeaderKey: _listHeaderKey,
      scrollController: _scrollController,
      isLoading: paged.filterUpdate.isLoading,
      hasPreviousItems: paged.items.isNotEmpty,
      child: AppPagedLoadMoreScope(
        enabled: widget.enabled,
        canLoadMore: () =>
            ref.read(momentsProvider).value?.paged.canAutoLoadMore ?? false,
        onLoadMore: () => ref.read(momentsProvider.notifier).loadMore(),
        child: _isMobile
            ? AppAdaptiveRefreshScrollView(
                onRefresh: _handleRefresh,
                controller: _scrollController,
                slivers: <Widget>[sliver],
              )
            : CustomScrollView(
                controller: _scrollController,
                slivers: <Widget>[sliver],
              ),
      ),
    );
    final body = _isMobile && selectionMode
        ? Column(
            children: [
              Expanded(child: page),
              CollectionBatchBottomBar(
                enabled: selectedCount > 0 && !submitting,
                addToCollectionLabel: l10n.momentAddToCollection,
                onAddToCollection: _batchAddToCollection,
                deleteLabel: l10n.commonDelete,
                onDelete: _batchDelete,
              ),
            ],
          )
        : page;

    return AppPageRefreshScope(onRefresh: _handleRefresh, child: body);
  }

  Future<void> _handleRefresh() => Future.wait<void>([
    ref.read(momentsProvider.notifier).refresh(),
    ref.read(momentCollectionsOverviewProvider.notifier).refresh(),
  ]);

  Widget _buildCollectionsSection(
    BuildContext context,
    AsyncValue<List<MomentCollectionDto>> collectionsAsync,
  ) {
    final l10n = AppLocalizations.of(context);
    final hasCollections = collectionsAsync.value?.isNotEmpty == true;
    return CollectionOverviewRail<MomentCollectionDto>(
      mobile: _isMobile,
      title: l10n.momentCollectionSectionTitle,
      collections: collectionsAsync,
      placeholders: momentCollectionPlaceholders(count: 4),
      errorFallback: l10n.momentErrorCollectionLoadFailed,
      emptyMessage: l10n.momentCollectionEmptyHint,
      onRetry: ref.read(momentCollectionsOverviewProvider.notifier).refresh,
      headerActions: <Widget>[
        AppTextButton(
          label: l10n.momentNewAction,
          size: AppTextButtonSize.small,
          onPressed: _createCollection,
        ),
        if (hasCollections) ...[
          SizedBox(width: context.appSpacing.xs),
          AppTextButton(
            label: l10n.momentViewAll,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.secondary,
            trailingIcon: const Icon(Icons.chevron_right_rounded),
            onPressed: _viewAllCollections,
          ),
        ],
      ],
      cardBuilder: (context, collection) => CollectionCard(
        title: collection.name,
        count: collection.pointCount,
        countIcon: Icons.bookmarks_rounded,
        coverUrl: collection.coverImage?.origin,
        onTap: () => context.push(
          AppPaths.momentCollectionDetail(collection.id, mobile: _isMobile),
        ),
      ),
    );
  }

  Future<void> _viewAllCollections() async {
    await context.push<void>(AppPaths.momentCollections(mobile: _isMobile));
    if (mounted) {
      await ref.read(momentCollectionsOverviewProvider.notifier).refresh();
    }
  }

  Future<void> _createCollection() async {
    final created = await showMomentCollectionEditor(context);
    if (!mounted || created == null) return;
    ref
        .read(momentCollectionsOverviewProvider.notifier)
        .insertCollection(created);
    showToast(
      AppLocalizations.of(context).momentCollectionCreatedFromMomentsToast,
      tone: AppToastTone.success,
    );
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    List<MomentListItem> items, {
    required bool submitting,
  }) {
    final ids = items.map((item) => item.pointId);
    final canSubmit = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return CollectionSelectionHeader(
      mobile: _isMobile,
      selectionLabel: l10n.momentSelectedCount(selectedCount),
      toggleAllLabel: isAllSelected(ids)
          ? l10n.momentDeselectAll
          : l10n.momentSelectAll,
      onToggleAll: () => toggleSelectAll(ids),
      onExitSelection: exitSelection,
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                label: l10n.momentAddToCollection,
                icon: Icons.playlist_add_rounded,
                onTap: canSubmit ? _batchAddToCollection : null,
              ),
              AppGlassSelectionAction(
                label: l10n.commonDelete,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                onTap: canSubmit ? _batchDelete : null,
              ),
            ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    PagedViewSnapshot<MomentListItem> paged,
    MomentsFilter filter,
  ) {
    final l10n = AppLocalizations.of(context);
    final retryFilter = ref.read(momentsProvider.notifier).retryFilter;
    if (_isMobile) {
      return AppMobileListHeader(
        leading: AppMobileHeaderText(
          title: l10n.routeMomentsTitle,
          countLabel: l10n.momentCountLabel(paged.total),
        ),
        actions: <Widget>[
          AppGlassFilterIconButton(
            summary: filter.collectionMembership.isFiltered
                ? '${filter.kindFilter.label(l10n)} · '
                      '${filter.collectionMembership.label(l10n)}'
                : filter.kindFilter.label(l10n),
            isActive:
                filter.kindFilter != MomentKindFilter.jav ||
                filter.collectionMembership.isFiltered,
            onPressed: () => showMobileMomentFilterDrawer(
              context,
              current: filter,
              onChanged: (next) => _applyFilter((_) => next),
            ),
          ),
          AppGlassIconButton(
            tooltip: filter.sortOrder.label(l10n),
            icon: Icons.swap_vert_rounded,
            onPressed: () => showMobileChoiceSortDrawer<MomentSortOrder>(
              context,
              title: l10n.momentFilterSortTitle,
              items: <AppSegmentedItem<MomentSortOrder>>[
                for (final order in MomentSortOrder.values)
                  AppSegmentedItem(value: order, label: order.label(l10n)),
              ],
              selected: filter.sortOrder,
              onChanged: (next) => _applyFilter(
                (c) => (
                  sortOrder: next,
                  kindFilter: c.kindFilter,
                  collectionMembership: c.collectionMembership,
                ),
              ),
            ),
          ),
          if (paged.items.isNotEmpty)
            AppGlassIconButton(
              tooltip: l10n.momentSelectAction,
              icon: Icons.check_circle_outline,
              onPressed: enterSelection,
            ),
        ],
        filterUpdate: paged.filterUpdate,
        hasPreviousFilterItems: paged.items.isNotEmpty,
        onRetryFilter: retryFilter,
      );
    }

    final isFilterDefault =
        filter.kindFilter == MomentKindFilter.jav &&
        !filter.collectionMembership.isFiltered;
    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.appSpacing.sm,
        children: [
          AppGlassSegmentedStrip<MomentKindFilter>(
            items: <AppSegmentedItem<MomentKindFilter>>[
              for (final kind in MomentKindFilter.values)
                AppSegmentedItem(value: kind, label: kind.label(l10n)),
            ],
            selected: filter.kindFilter,
            onChanged: (next) => _applyFilter(
              (c) => (
                sortOrder: c.sortOrder,
                kindFilter: next,
                collectionMembership: c.collectionMembership,
              ),
            ),
          ),
          AppGlassSegmentedStrip<CollectionMembershipFilter>(
            items: <AppSegmentedItem<CollectionMembershipFilter>>[
              for (final membership in CollectionMembershipFilter.values)
                AppSegmentedItem(
                  value: membership,
                  label: membership.label(l10n),
                ),
            ],
            selected: filter.collectionMembership,
            onChanged: (next) => _applyFilter(
              (c) => (
                sortOrder: c.sortOrder,
                kindFilter: c.kindFilter,
                collectionMembership: next,
              ),
            ),
          ),
          if (!isFilterDefault)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: () => _applyFilter(
                (c) => (
                  sortOrder: c.sortOrder,
                  kindFilter: MomentKindFilter.jav,
                  collectionMembership: CollectionMembershipFilter.all,
                ),
              ),
            ),
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(
        label: l10n.momentCountLabel(paged.total),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          CollectionChoiceSortPopover<MomentSortOrder>(
            title: l10n.momentFilterSortTitle,
            label: filter.sortOrder.label(l10n),
            tooltip: l10n.baseSortTooltip,
            items: <AppSegmentedItem<MomentSortOrder>>[
              for (final order in MomentSortOrder.values)
                AppSegmentedItem(value: order, label: order.label(l10n)),
            ],
            selected: filter.sortOrder,
            onChanged: (next) => _applyFilter(
              (c) => (
                sortOrder: next,
                kindFilter: c.kindFilter,
                collectionMembership: c.collectionMembership,
              ),
            ),
          ),
          if (paged.items.isNotEmpty)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.momentSelectAction,
              onTap: enterSelection,
            ),
        ],
      ),
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: paged.items.isNotEmpty,
      onRetryFilter: retryFilter,
    );
  }

  void _applyFilter(MomentsFilter Function(MomentsFilter current) update) {
    final current =
        ref.read(momentsProvider).value?.filter ?? initialMomentsFilter;
    final next = update(current);
    if (next == current) return;
    if (_scrollController.hasClients) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
    }
    ref.read(momentsProvider.notifier).applyFilterState(next);
  }

  Widget _buildBody(
    BuildContext context,
    PagedViewSnapshot<MomentListItem> paged,
    MomentsFilter filter,
  ) {
    final isLoading = paged.isInitialLoading;
    final l10n = AppLocalizations.of(context);
    if (!isLoading && paged.items.isEmpty) {
      if (paged.initialError != null) {
        return SliverToBoxAdapter(
          child: AppErrorState(
            title: l10n.baseActionFailed,
            message: l10n.errorMomentListLoadFailed,
            onRetry: () => ref.read(momentsProvider.notifier).reload(),
            variant: AppStatePanelVariant.section,
          ),
        );
      }
      if (paged.filterUpdate.hasFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      if (filter.collectionMembership.isFiltered) {
        return SliverToBoxAdapter(
          child: AppEmptyState(message: l10n.momentEmptyFiltered),
        );
      }
      return SliverToBoxAdapter(
        child: FeatureEmptyGuide(
          icon: Icons.auto_awesome_motion_outlined,
          title: l10n.momentEmptyList,
          description: l10n.momentEmptyGuideDescription,
          highlights: <String>[
            _isMobile
                ? l10n.momentEmptyGuideHighlightMobile
                : l10n.momentEmptyGuideHighlightDesktop,
            l10n.momentEmptyGuideHighlightOrganize,
          ],
          actions: <Widget>[
            AppButton(
              label: l10n.featureGuideGoMoviesAction,
              variant: AppButtonVariant.primary,
              onPressed: () =>
                  context.go(_isMobile ? mobileMoviesPath : desktopMoviesPath),
            ),
            AppTextButton(
              label: l10n.featureGuideDocsAction,
              icon: const Icon(Icons.menu_book_outlined),
              emphasis: AppTextButtonEmphasis.secondary,
              onPressed: () =>
                  openWikiGuide(context, ref, 'manual/collections'),
            ),
          ],
        ),
      );
    }
    final items = isLoading ? momentListPlaceholders() : paged.items;
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: MomentSliver(
        items: items,
        onItemTap: (item) => selectionAwareTap(
          item.pointId,
          () => showMomentPreviewFlow(
            context: context,
            item: item,
            fallbackPath: _fallbackPath,
            onPointRemoved: _refreshAfterPointDelete,
          ),
        )(),
        onItemPlay: _isMobile
            ? null
            : (item) => playMomentItem(
                context: context,
                item: item,
                fallbackPath: _fallbackPath,
              ),
        onItemOpenMovie: _isMobile
            ? null
            : (item) => openMomentSourceMovie(
                context: context,
                item: item,
                fallbackPath: _fallbackPath,
              ),
        onItemAddToCollection: _isMobile
            ? null
            : (item) => addMomentItemToCollection(context, item: item),
        onItemDelete: _isMobile ? null : _deleteItem,
        selectionMode: selectionMode,
        isSelected: (item) => isSelected(item.pointId),
        onSelectedChanged: (item) => handleSelectTap(item.pointId),
        onLongPress: _isMobile && !selectionMode
            ? _openMobileItemActions
            : null,
      ),
    );
  }

  Future<void> _openMobileItemActions(MomentListItem item) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MomentMobileAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      title: item.localizedDisplayLabel(l10n),
      items: <AppMenuItem<_MomentMobileAction>>[
        if (item.mediaId > 0)
          AppMenuItem(
            value: _MomentMobileAction.play,
            label: l10n.widgetMomentActionPlay,
            icon: Icons.play_arrow_rounded,
          ),
        if (item.hasSourceMovie)
          AppMenuItem(
            value: _MomentMobileAction.openMovie,
            label: l10n.momentSourceMovie,
            icon: Icons.movie_outlined,
          ),
        AppMenuItem(
          value: _MomentMobileAction.addToCollection,
          label: l10n.widgetMomentActionAddToCollection,
          icon: Icons.playlist_add_rounded,
        ),
        AppMenuItem(
          value: _MomentMobileAction.select,
          label: l10n.baseSelect,
          icon: Icons.check_circle_outline,
        ),
        AppMenuItem(
          value: _MomentMobileAction.delete,
          label: l10n.commonDelete,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
          showDividerBefore: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _MomentMobileAction.play:
        playMomentItem(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _MomentMobileAction.openMovie:
        openMomentSourceMovie(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _MomentMobileAction.addToCollection:
        await addMomentItemToCollection(context, item: item);
      case _MomentMobileAction.select:
        enterSelection();
        handleSelectTap(item.pointId);
      case _MomentMobileAction.delete:
        await _deleteItem(item);
      case null:
        break;
    }
  }

  Future<void> _deleteItem(MomentListItem item) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.momentDeleteTitle,
      message: l10n.momentDeleteMarkerConfirmMessage(
        item.localizedDisplayLabel(l10n),
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!mounted || !confirmed) return;
    try {
      await ref.read(mediaApiProvider).deleteMediaPoint(pointId: item.pointId);
      if (!mounted) return;
      _refreshAfterPointDelete();
      showToast(l10n.momentDeletedToast, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.momentErrorDeleteFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  List<int> _selectedPointIds() =>
      selectionOrderedIds.where(isSelected).toList();

  Future<void> _batchAddToCollection() async {
    final ids = _selectedPointIds();
    if (ids.isEmpty) return;
    final target = await showPickMomentCollectionDialog(context);
    if (!mounted || target == null) return;
    await submitCollectionBatch(
      context: context,
      ref: ref,
      operation: BatchOperationType.momentCollectionAdd,
      ids: ids,
      targetCollectionId: target.id,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedPointIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.momentDeleteTitle,
      message: l10n.momentBatchDeleteMarkerConfirmMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      failureFallback: l10n.momentErrorDeleteFailed,
      operation: BatchOperationType.mediaPointDelete,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _refreshAfterPointDelete() async {
    await ref.read(momentsProvider.notifier).reload();
    await ref.read(momentCollectionsOverviewProvider.notifier).refresh();
  }
}
