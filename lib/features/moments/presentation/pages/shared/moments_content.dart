import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/moment_collections/data/dto/moment_collection_dto.dart';
import 'package:sakuramedia/features/moment_collections/presentation/moment_collection_placeholders.dart';
import 'package:sakuramedia/features/moment_collections/presentation/providers/moment_collection_mutation_events_provider.dart';
import 'package:sakuramedia/features/moment_collections/presentation/providers/moment_collections_overview_provider.dart';
import 'package:sakuramedia/features/moment_collections/presentation/widgets/moment_collection_editor.dart';
import 'package:sakuramedia/features/moment_collections/presentation/widgets/pick_moment_collection_dialog.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/moments/presentation/actions/moment_preview_flow.dart';
import 'package:sakuramedia/features/moments/presentation/moment_filter_sections.dart';
import 'package:sakuramedia/features/moments/presentation/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/presentation/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/presentation/providers/moments_provider.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_view_snapshot.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/domain/collections/collection_card.dart';
import 'package:sakuramedia/widgets/domain/collections/collection_hint_box.dart';
import 'package:sakuramedia/widgets/domain/moments/moment_grid.dart';

/// 时刻列表双端共享页面（桌面页与移动概览「时刻」Tab）。
class MomentsContent extends ConsumerStatefulWidget {
  const MomentsContent({super.key, required this.mobile, this.enabled = true});

  final bool mobile;

  /// 所在 Tab 是否可见；隐藏的 keep-alive Tab 不应继续自动补页。
  final bool enabled;

  String get keyPrefix => mobile ? 'mobile-moments' : 'moments';
  Key get rootKey => mobile
      ? const Key('mobile-overview-moments-tab')
      : const Key('moments-page');
  String get previewFallbackPath =>
      mobile ? mobileOverviewPath : desktopMomentsPath;
  Key? get previewDrawerKey =>
      mobile ? const Key('mobile-moments-preview-bottom-sheet') : null;
  bool get enablePullToRefresh => mobile;
  bool get useMobileFilterDrawer => mobile;

  @override
  ConsumerState<MomentsContent> createState() => _MomentsContentState();
}

class _MomentsContentState extends ConsumerState<MomentsContent> {
  late final SelectionController<int> _selection;
  final GlobalKey _listHeaderKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _selection = SelectionController<int>(
      orderedIds: () =>
          (ref.read(momentsProvider).value?.paged.items ??
                  const <MomentListItem>[])
              .map((item) => item.pointId)
              .toList(growable: false),
    )..addListener(_onSelectionChanged);
  }

  @override
  void dispose() {
    _selection.removeListener(_onSelectionChanged);
    _selection.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  void _openCollections() {
    (widget.mobile
            ? MobileRoutes.momentCollections()
            : DesktopRoutes.momentCollections())
        .push(context);
  }

  void _openCollectionDetail(int collectionId) {
    (widget.mobile
            ? MobileRoutes.momentCollectionDetail(collectionId: collectionId)
            : DesktopRoutes.momentCollectionDetail(collectionId: collectionId))
        .push(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final useMobileFilterDrawer = widget.useMobileFilterDrawer;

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
      if (previous != null &&
          next != null &&
          (previous.sortOrder != next.sortOrder ||
              previous.kindFilter != next.kindFilter)) {
        _selection.exitSelection();
      }
    });

    final paged = ref.watch(
      momentsProvider.select(
        (async) => pagedViewSnapshot(async, (state) => state.paged),
      ),
    );
    final collectionsAsync = ref.watch(momentCollectionsOverviewProvider);
    // 筛选变化频率低，与分页快照分开订阅。
    // 首次加载尚无 state 时，从 notifier 读默认筛选。
    final filter =
        ref.watch(momentsProvider.select((async) => async.value?.filter)) ??
        ref.read(momentsProvider.notifier).filter;
    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.momentCollectionAdd,
      BatchOperationType.momentCollectionRemove,
      BatchOperationType.mediaPointDelete,
    ]);

    void batchAddToCollection() =>
        unawaited(_batchAddToCollection(paged.items));
    void batchDelete() => unawaited(_batchDelete(paged.items));

    final sliver = AppPinnedSliverSection(
      key: widget.rootKey,
      headerKey: _listHeaderKey,
      before: [
        SliverToBoxAdapter(
          child: _buildCollectionsSection(context, collectionsAsync),
        ),
      ],
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_selection.active)
            _buildSelectionHeader(
              context,
              paged.items,
              onBatchAddToCollection: batchAddToCollection,
              onBatchDelete: batchDelete,
              submitting: submitting,
            )
          else
            _buildHeader(context, paged, filter),
        ],
      ),
      headerBottomSpacing: useMobileFilterDrawer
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
      surfaceColor: useMobileFilterDrawer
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
        child: widget.enablePullToRefresh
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
    final pageWithSelectionBar = useMobileFilterDrawer && _selection.active
        ? Column(
            children: [
              Expanded(child: page),
              AppSelectionBottomBar(
                actions: [
                  AppButton(
                    key: Key('$keyPrefix-batch-add-collection-button'),
                    label: l10n.momentAddToCollection,
                    variant: AppButtonVariant.secondary,
                    onPressed: _selection.selectedCount == 0 || submitting
                        ? null
                        : batchAddToCollection,
                  ),
                  AppButton(
                    key: Key('$keyPrefix-batch-delete-button'),
                    label: l10n.commonDelete,
                    variant: AppButtonVariant.danger,
                    onPressed: _selection.selectedCount == 0 || submitting
                        ? null
                        : batchDelete,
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
    final keyPrefix = widget.keyPrefix;
    final collections = collectionsAsync.value ?? const <MomentCollectionDto>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.useMobileFilterDrawer) SizedBox(height: spacing.sm),
        Row(
          children: [
            Text(
              l10n.momentCollectionSectionTitle,
              style: context.appText.bodyBold,
            ),
            const Spacer(),
            AppTextButton(
              key: Key('$keyPrefix-create-collection-button'),
              label: l10n.momentNewAction,
              size: AppTextButtonSize.small,
              onPressed: _createCollection,
            ),
            if (collections.isNotEmpty) ...[
              SizedBox(width: spacing.xs),
              AppTextButton(
                key: Key('$keyPrefix-view-all-collections-button'),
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
    final isMobile = widget.useMobileFilterDrawer;
    final spacing = context.appSpacing;
    final itemWidth = isMobile ? 168.0 : 210.0;
    final itemSpacing = isMobile ? spacing.sm : spacing.md;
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
          key: Key('${widget.keyPrefix}-collections-row'),
          scrollDirection: Axis.horizontal,
          itemCount: display.length,
          separatorBuilder: (context, index) => SizedBox(width: itemSpacing),
          itemBuilder: (context, index) {
            final collection = display[index];
            return SizedBox(
              width: itemWidth,
              child: CollectionCard.moment(
                collection: collection,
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
    required VoidCallback onBatchAddToCollection,
    required VoidCallback onBatchDelete,
    required bool submitting,
  }) {
    final keyPrefix = widget.keyPrefix;
    final ids = items.map((item) => item.pointId);
    final allSelected = _selection.isAllSelected(ids);
    final hasSelection = _selection.selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    if (widget.useMobileFilterDrawer) {
      return AppMobileSelectionHeader(
        selectionLabel: l10n.momentSelectedCount(_selection.selectedCount),
        exitKey: Key('$keyPrefix-exit-selection-button'),
        onExitSelection: _selection.exitSelection,
        selectAllKey: Key('$keyPrefix-select-all-button'),
        selectAllTooltip: allSelected
            ? l10n.momentDeselectAll
            : l10n.momentSelectAll,
        onToggleAll: () => _selection.toggleSelectAll(ids),
      );
    }
    return AppGlassSelectionHeader(
      selectionLabel: l10n.momentSelectedCount(_selection.selectedCount),
      selectAllLabel: allSelected
          ? l10n.momentDeselectAll
          : l10n.momentSelectAll,
      selectAllKey: Key('$keyPrefix-select-all-button'),
      onToggleAll: () => _selection.toggleSelectAll(ids),
      onExitSelection: _selection.exitSelection,
      exitKey: Key('$keyPrefix-exit-selection-button'),
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: Key('$keyPrefix-selection-add-collection-button'),
          label: l10n.momentAddToCollection,
          icon: Icons.playlist_add_rounded,
          onTap: hasSelection && !submitting ? onBatchAddToCollection : null,
        ),
        AppGlassSelectionAction(
          key: Key('$keyPrefix-selection-delete-button'),
          label: l10n.commonDelete,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          onTap: hasSelection && !submitting ? onBatchDelete : null,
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
    final keyPrefix = widget.keyPrefix;
    if (!widget.useMobileFilterDrawer) {
      return _buildGlassHeader(context, paged, filter);
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: Key('$keyPrefix-page-total'),
        countLabel: l10n.momentCountLabel(paged.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: Key('$keyPrefix-filter-trigger'),
          summary:
              '${filter.kindFilter.label(l10n)} · '
              '${filter.sortOrder.label(l10n)}',
          isActive:
              filter.kindFilter != MomentsFilter.initial.kindFilter ||
              filter.sortOrder != MomentsFilter.initial.sortOrder,
          onPressed: () => unawaited(_openFilterDrawer(filter)),
        ),
        if (paged.items.isNotEmpty)
          AppGlassIconButton(
            key: Key('$keyPrefix-enter-selection-button'),
            tooltip: l10n.momentSelectAction,
            icon: Icons.check_circle_outline,
            onPressed: _selection.enterSelection,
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
    final keyPrefix = widget.keyPrefix;
    void applyKind(MomentKindFilter next) =>
        _applyFilter((current) => current.copyWith(kindFilter: next));
    void applySort(MomentSortOrder next) =>
        _applyFilter((current) => current.copyWith(sortOrder: next));

    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: Key('$keyPrefix-filter-panel'),
        showResetFooter: false,
        triggerKey: Key('$keyPrefix-filter-trigger'),
        label: filter.kindFilter.label(l10n),
        tooltip: l10n.baseFilterTooltip,
        info: <Widget>[
          AppGlassHeaderText(
            key: Key('$keyPrefix-page-total'),
            label: l10n.momentCountLabel(paged.total),
          ),
        ],
        panelBuilder: (context) => AppFilterChoiceSection<MomentKindFilter>(
          title: l10n.momentFilterKindTitle,
          controlKey: Key('$keyPrefix-filter-kind'),
          items: <AppSegmentedItem<MomentKindFilter>>[
            for (final kind in MomentKindFilter.values)
              AppSegmentedItem(value: kind, label: kind.label(l10n)),
          ],
          selected: filter.kindFilter,
          onChanged: applyKind,
        ),
      ),
      trailing: AppGlassPopover(
        panelKey: Key('$keyPrefix-sort-panel'),
        triggerBuilder: (context, toggle) => AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              key: Key('$keyPrefix-sort-trigger'),
              icon: Icons.swap_vert_rounded,
              label: filter.sortOrder.label(l10n),
              trailingIcon: Icons.expand_more_rounded,
              tooltip: l10n.baseSortTooltip,
              onTap: toggle,
            ),
            if (paged.items.isNotEmpty)
              AppGlassHeaderButton(
                key: Key('$keyPrefix-enter-selection-button'),
                icon: Icons.check_circle_outline,
                label: l10n.momentSelectAction,
                onTap: _selection.enterSelection,
              ),
          ],
        ),
        contentBuilder: (context, close) =>
            AppFilterChoiceSection<MomentSortOrder>(
              title: l10n.momentFilterSortTitle,
              controlKey: Key('$keyPrefix-sort-order'),
              items: <AppSegmentedItem<MomentSortOrder>>[
                for (final order in MomentSortOrder.values)
                  AppSegmentedItem(value: order, label: order.label(l10n)),
              ],
              selected: filter.sortOrder,
              onChanged: applySort,
            ),
      ),
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: paged.items.isNotEmpty,
      onRetryFilter: () =>
          unawaited(ref.read(momentsProvider.notifier).retryFilter()),
    );
  }

  Future<void> _openFilterDrawer(MomentsFilter filter) async {
    await showMobileMomentFilterDrawer(
      context,
      kindFilter: filter.kindFilter,
      sortOrder: filter.sortOrder,
      keyPrefix: widget.keyPrefix,
      onKindChanged: (next) =>
          _applyFilter((current) => current.copyWith(kindFilter: next)),
      onSortChanged: (next) =>
          _applyFilter((current) => current.copyWith(sortOrder: next)),
    );
  }

  void _applyFilter(MomentsFilter Function(MomentsFilter current) update) {
    final notifier = ref.read(momentsProvider.notifier);
    final next = update(notifier.filter);
    // 同值去重在这里做（applyFilterState 内部也会短路），避免同值时误 jumpTo(0)。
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
    if (!isLoading && paged.initialError != null && paged.items.isEmpty) {
      return SliverToBoxAdapter(
        child: AppErrorState(
          title: l10n.baseActionFailed,
          message: l10n.errorMomentListLoadFailed,
          onRetry: () => unawaited(ref.read(momentsProvider.notifier).reload()),
          variant: AppStatePanelVariant.section,
        ),
      );
    }
    if (!isLoading && paged.items.isEmpty && paged.filterUpdate.hasFailed) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    if (!isLoading && paged.items.isEmpty) {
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
        onItemTap: (item) => _selection.tapHandler(
          item.pointId,
          () => _openMomentPreview(item),
        )(),
        onItemPlay: (item) => unawaited(
          playMomentItem(
            context: context,
            item: item,
            fallbackPath: widget.previewFallbackPath,
          ),
        ),
        onItemOpenMovie: (item) => openMomentSourceMovie(
          context: context,
          item: item,
          fallbackPath: widget.previewFallbackPath,
        ),
        onItemAddToCollection: (item) =>
            unawaited(addMomentItemToCollection(context, item: item)),
        onItemDelete: (item) => unawaited(_deleteItem(item)),
        selectionMode: _selection.active,
        isSelected: (item) => _selection.isSelected(item.pointId),
        onSelectedChanged: (item) =>
            _selection.handleSelectionTap(item.pointId),
        onLongPress: widget.useMobileFilterDrawer && !_selection.active
            ? (item) => _selection.longPressHandler(item.pointId)()
            : null,
      ),
    );
  }

  /// 卡片悬停「删除」：删除时刻标记本体（确认后硬删并刷新列表）。
  Future<void> _deleteItem(MomentListItem item) async {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.momentDeleteTitle,
      message: l10n.momentDeleteMarkerConfirmMessage(
        item.localizedDisplayLabel(l10n),
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: Key('$keyPrefix-delete-dialog'),
      confirmKey: Key('$keyPrefix-delete-confirm-button'),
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
      fallbackPath: widget.previewFallbackPath,
      drawerKey: widget.previewDrawerKey,
      onPointRemoved: () => unawaited(_refreshAfterPointDelete()),
    );
  }

  Future<void> _batchAddToCollection(List<MomentListItem> items) async {
    final selected = items
        .where((item) => _selection.isSelected(item.pointId))
        .toList(growable: false);
    if (selected.isEmpty) return;
    final target = await showPickMomentCollectionDialog(context);
    if (!mounted || target == null) return;
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.momentCollectionAdd,
      targetCollectionId: target.id,
      ids: selected.map((item) => item.pointId).toList(growable: false),
    );
    if (!mounted) return;
    if (submitted) _selection.exitSelection();
  }

  Future<void> _batchDelete(List<MomentListItem> items) async {
    final selected = items
        .where((item) => _selection.isSelected(item.pointId))
        .toList(growable: false);
    if (selected.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.momentDeleteTitle,
      message: l10n.momentBatchDeleteMarkerConfirmMessage(selected.length),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: Key('$keyPrefix-batch-delete-dialog'),
      confirmKey: Key('$keyPrefix-batch-delete-confirm-button'),
    );
    if (!mounted || !confirmed) return;
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaPointDelete,
      ids: selected.map((item) => item.pointId).toList(growable: false),
    );
    if (!mounted) return;
    if (submitted) _selection.exitSelection();
  }

  Future<void> _refreshAfterPointDelete() async {
    await ref.read(momentsProvider.notifier).reload();
    await ref.read(momentCollectionsOverviewProvider.notifier).refresh();
  }
}
