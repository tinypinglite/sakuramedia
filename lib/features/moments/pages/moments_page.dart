import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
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
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';

const List<BatchOperationType> _momentBatchOperations = <BatchOperationType>[
  BatchOperationType.momentCollectionAdd,
  BatchOperationType.momentCollectionRemove,
  BatchOperationType.mediaPointDelete,
];

/// 时刻列表双端共享页面（桌面页与移动概览「时刻」Tab）。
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
  final GlobalKey _listHeaderKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  bool get _isMobile => widget.mobile;
  String get _keyPrefix => _isMobile ? 'mobile-moments' : 'moments';
  String get _fallbackPath =>
      _isMobile ? mobileOverviewPath : desktopMomentsPath;

  @override
  List<int> get selectionOrderedIds =>
      (ref.read(momentsProvider).value?.paged.items ?? const <MomentListItem>[])
          .map((item) => item.pointId)
          .toList(growable: false);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _openCollections() {
    (_isMobile
            ? MobileRoutes.momentCollections()
            : DesktopRoutes.momentCollections())
        .push(context);
  }

  void _openCollectionDetail(int collectionId) {
    (_isMobile
            ? MobileRoutes.momentCollectionDetail(collectionId: collectionId)
            : DesktopRoutes.momentCollectionDetail(collectionId: collectionId))
        .push(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    ref.listen(momentCollectionMutationEventsProvider, (_, next) {
      if (next.value != null) {
        unawaited(
          ref.read(momentCollectionsOverviewProvider.notifier).refresh(),
        );
      }
    });
    ref.listen(momentsProvider.select((async) => async.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null) {
        exitSelection();
      }
    });

    final paged = ref.watch(
      momentsProvider.select(
        (async) => pagedViewSnapshot(async, (state) => state.paged),
      ),
    );
    final collectionsAsync = ref.watch(momentCollectionsOverviewProvider);
    // 筛选变化频率低，与分页快照分开订阅；首次加载尚无 state 时从 notifier 读默认值。
    final filter =
        ref.watch(momentsProvider.select((async) => async.value?.filter)) ??
        ref.read(momentsProvider.notifier).filter;
    final submitting = selectionMode
        ? watchBatchOperationSubmitting(ref, _momentBatchOperations)
        : false;

    final sliver = AppPinnedSliverSection(
      key: _isMobile
          ? const Key('mobile-overview-moments-tab')
          : const Key('moments-page'),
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
        _buildBody(context, paged),
        // loadMore 页脚独立订阅：翻页 loading / 失败只重建页脚。
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            momentsProvider.select(
              (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
            ),
          ),
          onLoadMore: (ref) =>
              unawaited(ref.read(momentsProvider.notifier).loadMore()),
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
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: <Widget>[sliver],
              )
            : CustomScrollView(
                controller: _scrollController,
                slivers: <Widget>[sliver],
              ),
      ),
    );
    final canSubmit = selectedCount > 0 && !submitting;
    final pageWithSelectionBar = _isMobile && selectionMode
        ? Column(
            children: [
              Expanded(child: page),
              AppSelectionBottomBar(
                actions: [
                  AppButton(
                    key: Key('$_keyPrefix-batch-add-collection-button'),
                    label: l10n.momentAddToCollection,
                    variant: AppButtonVariant.secondary,
                    onPressed: canSubmit
                        ? () => unawaited(_batchAddToCollection(paged.items))
                        : null,
                  ),
                  AppButton(
                    key: Key('$_keyPrefix-batch-delete-button'),
                    label: l10n.commonDelete,
                    variant: AppButtonVariant.danger,
                    onPressed: canSubmit
                        ? () => unawaited(_batchDelete(paged.items))
                        : null,
                  ),
                ],
              ),
            ],
          )
        : page;

    return AppPageRefreshScope(
      onRefresh: _handleRefresh,
      child: pageWithSelectionBar,
    );
  }

  Future<void> _handleRefresh() async {
    await Future.wait<void>([
      ref.read(momentsProvider.notifier).refresh(),
      ref.read(momentCollectionsOverviewProvider.notifier).refresh(),
    ]);
  }

  Widget _buildCollectionsSection(
    BuildContext context,
    AsyncValue<List<MomentCollectionDto>> collectionsAsync,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final collections = collectionsAsync.value ?? const <MomentCollectionDto>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isMobile) SizedBox(height: spacing.sm),
        Row(
          children: [
            Text(
              l10n.momentCollectionSectionTitle,
              style: context.appText.bodyBold,
            ),
            const Spacer(),
            AppTextButton(
              key: Key('$_keyPrefix-create-collection-button'),
              label: l10n.momentNewAction,
              size: AppTextButtonSize.small,
              onPressed: _createCollection,
            ),
            if (collections.isNotEmpty) ...[
              SizedBox(width: spacing.xs),
              AppTextButton(
                key: Key('$_keyPrefix-view-all-collections-button'),
                label: l10n.momentViewAll,
                size: AppTextButtonSize.small,
                onPressed: _openCollections,
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.sm),
        _buildCollectionsRow(context, collectionsAsync, collections),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  Widget _buildCollectionsRow(
    BuildContext context,
    AsyncValue<List<MomentCollectionDto>> collectionsAsync,
    List<MomentCollectionDto> collections,
  ) {
    final spacing = context.appSpacing;
    final itemWidth = _isMobile ? 168.0 : 210.0;
    final itemSpacing = _isMobile ? spacing.sm : spacing.md;
    if (collectionsAsync.hasError && collections.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return CollectionHintBox.error(
        message: apiErrorMessage(
          collectionsAsync.error!,
          fallback: l10n.momentErrorCollectionLoadFailed,
          l10n: l10n,
        ),
        onRetry: ref.read(momentCollectionsOverviewProvider.notifier).refresh,
      );
    }
    final isLoading = collectionsAsync.isLoading && collections.isEmpty;
    final display = isLoading
        ? momentCollectionPlaceholders(count: 4)
        : collections;
    if (display.isEmpty) {
      return CollectionHintBox(
        message: AppLocalizations.of(context).momentCollectionEmptyHint,
      );
    }
    return AppSkeletonizer(
      enabled: isLoading,
      child: SizedBox(
        height: itemWidth * 9 / 16,
        child: ListView.separated(
          key: Key('$_keyPrefix-collections-row'),
          scrollDirection: Axis.horizontal,
          itemCount: display.length,
          separatorBuilder: (_, _) => SizedBox(width: itemSpacing),
          itemBuilder: (context, index) {
            final collection = display[index];
            return SizedBox(
              width: itemWidth,
              child: CollectionCard(
                tapKey: Key('moment-collection-card-${collection.id}'),
                menuKey: Key('moment-collection-more-${collection.id}'),
                title: collection.name,
                count: collection.pointCount,
                countIcon: Icons.bookmarks_rounded,
                coverUrl: collection.coverImage?.origin,
                coverFit: BoxFit.cover,
                placeholderIcon: Icons.bookmarks_outlined,
                onTap: () => _openCollectionDetail(collection.id),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _createCollection() async {
    final created = await showMomentCollectionEditor(context);
    if (!mounted || created == null) {
      return;
    }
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
      keyPrefix: _keyPrefix,
      selectedCount: selectedCount,
      allSelected: isAllSelected(ids),
      selectionLabel: l10n.momentSelectedCount(selectedCount),
      selectAllLabel: l10n.momentSelectAll,
      deselectAllLabel: l10n.momentDeselectAll,
      onToggleAll: () => toggleSelectAll(ids),
      onExitSelection: exitSelection,
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-selection-add-collection-button'),
          label: l10n.momentAddToCollection,
          icon: Icons.playlist_add_rounded,
          onTap: canSubmit
              ? () => unawaited(_batchAddToCollection(items))
              : null,
        ),
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-selection-delete-button'),
          label: l10n.commonDelete,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          onTap: canSubmit ? () => unawaited(_batchDelete(items)) : null,
        ),
      ],
    );
  }

  /// 桌面与移动共用同一条顶栏：筛选入口（当前内容类型）+ 总数信息槽。
  /// 差别只在筛选面板的容器——桌面就地浮层，移动底部抽屉。
  Widget _buildHeader(
    BuildContext context,
    PagedViewSnapshot<MomentListItem> paged,
    MomentsFilter filter,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!_isMobile) {
      return _buildGlassHeader(context, paged, filter);
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: Key('$_keyPrefix-page-total'),
        countLabel: l10n.momentCountLabel(paged.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: Key('$_keyPrefix-filter-trigger'),
          summary:
              '${filter.kindFilter.label(l10n)} · '
              '${filter.sortOrder.label(l10n)}',
          isActive: filter != MomentsFilter.initial,
          onPressed: () => unawaited(_openFilterDrawer(filter)),
        ),
        if (paged.items.isNotEmpty)
          AppGlassIconButton(
            key: Key('$_keyPrefix-enter-selection-button'),
            tooltip: l10n.momentSelectAction,
            icon: Icons.check_circle_outline,
            onPressed: enterSelection,
          ),
      ],
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: paged.items.isNotEmpty,
      onRetryFilter: () =>
          unawaited(ref.read(momentsProvider.notifier).retryFilter()),
    );
  }

  Widget _buildGlassHeader(
    BuildContext context,
    PagedViewSnapshot<MomentListItem> paged,
    MomentsFilter filter,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: Key('$_keyPrefix-filter-panel'),
        showResetFooter: false,
        triggerKey: Key('$_keyPrefix-filter-trigger'),
        label: filter.kindFilter.label(l10n),
        tooltip: l10n.baseFilterTooltip,
        info: <Widget>[
          AppGlassHeaderText(
            key: Key('$_keyPrefix-page-total'),
            label: l10n.momentCountLabel(paged.total),
          ),
        ],
        panelBuilder: (context) => AppFilterChoiceSection<MomentKindFilter>(
          title: l10n.momentFilterKindTitle,
          controlKey: Key('$_keyPrefix-filter-kind'),
          items: <AppSegmentedItem<MomentKindFilter>>[
            for (final kind in MomentKindFilter.values)
              AppSegmentedItem(value: kind, label: kind.label(l10n)),
          ],
          selected: filter.kindFilter,
          onChanged: (next) =>
              _applyFilter((current) => current.copyWith(kindFilter: next)),
        ),
      ),
      trailing: AppGlassPopover(
        panelKey: Key('$_keyPrefix-sort-panel'),
        triggerBuilder: (context, toggle) => AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              key: Key('$_keyPrefix-sort-trigger'),
              icon: Icons.swap_vert_rounded,
              label: filter.sortOrder.label(l10n),
              trailingIcon: Icons.expand_more_rounded,
              tooltip: l10n.baseSortTooltip,
              onTap: toggle,
            ),
            if (paged.items.isNotEmpty)
              AppGlassHeaderButton(
                key: Key('$_keyPrefix-enter-selection-button'),
                icon: Icons.check_circle_outline,
                label: l10n.momentSelectAction,
                onTap: enterSelection,
              ),
          ],
        ),
        contentBuilder: (context, close) =>
            AppFilterChoiceSection<MomentSortOrder>(
              title: l10n.momentFilterSortTitle,
              controlKey: Key('$_keyPrefix-sort-order'),
              items: <AppSegmentedItem<MomentSortOrder>>[
                for (final order in MomentSortOrder.values)
                  AppSegmentedItem(value: order, label: order.label(l10n)),
              ],
              selected: filter.sortOrder,
              onChanged: (next) =>
                  _applyFilter((current) => current.copyWith(sortOrder: next)),
            ),
      ),
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: paged.items.isNotEmpty,
      onRetryFilter: () =>
          unawaited(ref.read(momentsProvider.notifier).retryFilter()),
    );
  }

  Future<void> _openFilterDrawer(MomentsFilter filter) {
    return showMobileMomentFilterDrawer(
      context,
      kindFilter: filter.kindFilter,
      sortOrder: filter.sortOrder,
      keyPrefix: _keyPrefix,
      onKindChanged: (next) =>
          _applyFilter((current) => current.copyWith(kindFilter: next)),
      onSortChanged: (next) =>
          _applyFilter((current) => current.copyWith(sortOrder: next)),
    );
  }

  void _applyFilter(MomentsFilter Function(MomentsFilter current) update) {
    final notifier = ref.read(momentsProvider.notifier);
    final next = update(notifier.filter);
    // 同值去重在这里做，避免同值时误 jumpTo(0)。
    if (next == notifier.filter) {
      return;
    }
    if (_scrollController.hasClients) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
    }
    unawaited(notifier.applyFilterState(next));
  }

  Widget _buildBody(
    BuildContext context,
    PagedViewSnapshot<MomentListItem> paged,
  ) {
    final isLoading = paged.isInitialLoading;
    final l10n = AppLocalizations.of(context);
    if (!isLoading && paged.items.isEmpty) {
      if (paged.initialError != null) {
        return SliverToBoxAdapter(
          child: AppErrorState(
            title: l10n.baseActionFailed,
            message: l10n.errorMomentListLoadFailed,
            onRetry: () =>
                unawaited(ref.read(momentsProvider.notifier).reload()),
            variant: AppStatePanelVariant.section,
          ),
        );
      }
      if (paged.filterUpdate.hasFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      return SliverToBoxAdapter(
        child: AppEmptyState(message: l10n.momentEmptyList),
      );
    }
    // loading 用占位时刻渲染真实卡片，由 [AppSkeletonizer] 灰化。
    final items = isLoading ? momentListPlaceholders() : paged.items;
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: MomentSliver(
        items: items,
        onItemTap: (item) =>
            selectionAwareTap(item.pointId, () => _openMomentPreview(item))(),
        onItemPlay: (item) => unawaited(
          playMomentItem(
            context: context,
            item: item,
            fallbackPath: _fallbackPath,
          ),
        ),
        onItemOpenMovie: (item) => openMomentSourceMovie(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        ),
        onItemAddToCollection: (item) =>
            unawaited(addMomentItemToCollection(context, item: item)),
        onItemDelete: (item) => unawaited(_deleteItem(item)),
        selectionMode: selectionMode,
        isSelected: (item) => isSelected(item.pointId),
        onSelectedChanged: (item) => handleSelectTap(item.pointId),
        onLongPress: _isMobile && !selectionMode
            ? (item) => selectionLongPressHandler(item.pointId)()
            : null,
      ),
    );
  }

  /// 卡片悬停「删除」：删除时刻标记本体（确认后硬删并刷新列表）。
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
      dialogKey: Key('$_keyPrefix-delete-dialog'),
      confirmKey: Key('$_keyPrefix-delete-confirm-button'),
    );
    if (!mounted || !confirmed) {
      return;
    }
    try {
      await ref.read(mediaApiProvider).deleteMediaPoint(pointId: item.pointId);
      if (!mounted) {
        return;
      }
      unawaited(_refreshAfterPointDelete());
      showToast(l10n.momentDeletedToast, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) {
        return;
      }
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

  Future<void> _openMomentPreview(MomentListItem item) {
    return showMomentPreviewFlow(
      context: context,
      item: item,
      fallbackPath: _fallbackPath,
      drawerKey: _isMobile
          ? const Key('mobile-moments-preview-bottom-sheet')
          : null,
      onPointRemoved: () => unawaited(_refreshAfterPointDelete()),
    );
  }

  List<int> _selectedPointIds(List<MomentListItem> items) => items
      .where((item) => isSelected(item.pointId))
      .map((item) => item.pointId)
      .toList(growable: false);

  Future<void> _batchAddToCollection(List<MomentListItem> items) async {
    final ids = _selectedPointIds(items);
    if (ids.isEmpty) return;
    final target = await showPickMomentCollectionDialog(context);
    if (!mounted || target == null) return;
    await _submitBatch(
      operation: BatchOperationType.momentCollectionAdd,
      ids: ids,
      targetCollectionId: target.id,
    );
  }

  Future<void> _batchDelete(List<MomentListItem> items) async {
    final ids = _selectedPointIds(items);
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.momentDeleteTitle,
      message: l10n.momentBatchDeleteMarkerConfirmMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: Key('$_keyPrefix-batch-delete-dialog'),
      confirmKey: Key('$_keyPrefix-batch-delete-confirm-button'),
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: BatchOperationType.mediaPointDelete,
      ids: ids,
    );
  }

  Future<void> _submitBatch({
    required BatchOperationType operation,
    required List<int> ids,
    int? targetCollectionId,
  }) async {
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: operation,
      targetCollectionId: targetCollectionId,
      ids: ids,
    );
    if (mounted && submitted) exitSelection();
  }

  Future<void> _refreshAfterPointDelete() async {
    await ref.read(momentsProvider.notifier).reload();
    await ref.read(momentCollectionsOverviewProvider.notifier).refresh();
  }
}
