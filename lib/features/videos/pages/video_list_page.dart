import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_overview_rail.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_actions_panel.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/features/videos/widgets/video_glass_list_header.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/features/videos/widgets/video_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

const _videoListBatchOperations = <BatchOperationType>[
  BatchOperationType.videoCollectionAdd,
  BatchOperationType.videoDelete,
];

class VideoListPage extends ConsumerStatefulWidget {
  const VideoListPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<VideoListPage> createState() => _VideoListPageState();
}

class _VideoListPageState extends ConsumerState<VideoListPage>
    with MultiSelectStateMixin<VideoListPage, int> {
  final _scrollController = ScrollController();
  final _listHeaderKey = GlobalKey();

  VideoSummaryScope get _scope =>
      widget.mobile ? VideoSummaryScope.mobile : VideoSummaryScope.desktop;

  AppAdaptiveModalVariant get _modalVariant => widget.mobile
      ? AppAdaptiveModalVariant.drawer
      : AppAdaptiveModalVariant.dialog;

  @override
  List<int> get selectionOrderedIds =>
      ref
          .read(videoSummaryProvider(_scope))
          .value
          ?.paged
          .items
          .map((video) => video.id)
          .toList() ??
      const <int>[];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<int> _selectedVideoIds() =>
      selectionOrderedIds.where(isSelected).toList();

  Future<void> _refreshOverview() => Future.wait<void>([
    ref.read(videoSummaryProvider(_scope).notifier).refresh(),
    ref.read(videoCollectionsOverviewProvider.notifier).refresh(),
  ]);

  void _applyFilter(VideoFilterState next) {
    final current =
        ref.read(videoSummaryProvider(_scope)).value?.filter ??
        VideoFilterState.initial;
    if (next.matches(current)) return;
    if (_scrollController.hasClients) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
    }
    ref.read(videoSummaryProvider(_scope).notifier).applyFilter(next);
  }

  void _pushThumbnail(int videoId) {
    context.push<void>(AppPaths.videoThumbnail(videoId, mobile: widget.mobile));
  }

  void _pushCollectionDetail(int collectionId) {
    context.push(
      AppPaths.videoCollectionDetail(collectionId, mobile: widget.mobile),
    );
  }

  void _openActions(VideoItemListItemDto video) {
    showVideoActions(
      context,
      video: video,
      onPlay: () => _playVideo(video),
      onThumbnails: () => _pushThumbnail(video.id),
      onAddToCollection: () => _addToCollection(video),
      onDelete: () => _deleteVideo(video),
      collections: video.collections,
      onCollectionTap: (collectionRef) =>
          _pushCollectionDetail(collectionRef.id),
      variant: _modalVariant,
    );
  }

  Future<void> _playVideo(VideoItemListItemDto video) async {
    if (await tryLaunchExternalVideoPlayback(
      context,
      videoId: video.id,
      title: video.displayTitle(AppLocalizations.of(context)),
    )) {
      return;
    }
    if (!mounted) return;
    await context.push<void>(
      AppPaths.videoPlayer(videoId: video.id, mobile: widget.mobile),
    );
  }

  Future<void> _addToCollection(VideoItemListItemDto video) async {
    await showAddToVideoCollectionDialog(
      context,
      videoItemId: video.id,
      collectedRefs: video.collections,
      presentation: _modalVariant,
    );
    if (!mounted) return;
    ref
        .read(videoMutationEventsProvider.notifier)
        .reportCollectionMembershipChanged(videoId: video.id);
  }

  Future<void> _deleteVideo(VideoItemListItemDto video) async {
    final l10n = AppLocalizations.of(context);
    final title = video.preferredTitle;
    final label = title.isEmpty ? l10n.videoGenericVideo : '“$title”';
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.videoDeleteTitle,
      message: video.isExternalScan
          ? l10n.videoDeleteExternalConfirmMessage(label)
          : l10n.videoDeleteConfirmMessage(label),
      danger: true,
      confirmLabel: l10n.commonDelete,
      onConfirm: () => ref.read(videosApiProvider).deleteVideo(video.id),
      failureFallback: l10n.videoDeleteFailed,
    );
    if (!mounted || !confirmed) return;
    ref.read(videoMutationEventsProvider.notifier).reportDeleted(video.id);
    showToast(l10n.videoDeletedToast, tone: AppToastTone.success);
  }

  Future<void> _batchAddToCollection() async {
    final ids = _selectedVideoIds();
    if (ids.isEmpty) return;
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: _modalVariant,
    );
    if (!mounted || target == null) return;
    await submitCollectionBatch(
      context: context,
      ref: ref,
      operation: BatchOperationType.videoCollectionAdd,
      targetCollectionId: target.id,
      ids: ids,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedVideoIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.videoDeleteTitle,
      message: l10n.videoBatchDeleteConfirmMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      failureFallback: l10n.videoDeleteFailed,
      operation: BatchOperationType.videoDelete,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _createCollection() async {
    final created = await showVideoCollectionDialog(
      context,
      presentation: widget.mobile
          ? CollectionEditorPresentation.bottomFormSheet
          : CollectionEditorPresentation.dialog,
    );
    if (!mounted || created == null) return;
    ref
        .read(videoCollectionsOverviewProvider.notifier)
        .insertCollection(created);
    if (widget.mobile) {
      showToast(
        AppLocalizations.of(context).videoCollectionCreated,
        tone: AppToastTone.success,
      );
    }
  }

  Future<void> _viewAllCollections() async {
    await context.push<void>(AppPaths.videoCollections(mobile: widget.mobile));
    if (mounted) {
      await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(videoMutationEventsProvider, (_, next) {
      if (next.value != null) {
        ref.read(videoCollectionsOverviewProvider.notifier).refresh();
      }
    });
    final paged = ref.watch(
      videoSummaryProvider(_scope).select(
        (asyncState) => pagedViewSnapshot(asyncState, (state) => state.paged),
      ),
    );
    final filter = ref.watch(
      videoSummaryProvider(_scope).select(
        (asyncState) => asyncState.value?.filter ?? VideoFilterState.initial,
      ),
    );
    final l10n = AppLocalizations.of(context);
    final submitting = selectionMode
        ? watchBatchOperationSubmitting(ref, _videoListBatchOperations)
        : false;
    final notifier = ref.read(videoSummaryProvider(_scope).notifier);
    final pinnedSection = AppPinnedSliverSection(
      headerKey: _listHeaderKey,
      before: _buildBeforeSlivers(context, l10n),
      header: selectionMode
          ? _buildSelectionHeader(context, paged.items, submitting: submitting)
          : (widget.mobile
                ? _buildMobileHeader(context, paged, filter)
                : VideoGlassListHeader(
                    filterState: filter,
                    total: paged.total,
                    filterUpdate: paged.filterUpdate,
                    hasPreviousFilterItems: paged.items.isNotEmpty,
                    onFilterChanged: _applyFilter,
                    onRetryFilter: notifier.retryFilter,
                    onEnterSelection: paged.items.isNotEmpty
                        ? enterSelection
                        : null,
                  )),
      headerBottomSpacing: widget.mobile
          ? context.appSpacing.md
          : context.appSpacing.lg,
      after: <Widget>[
        if (!paged.filterUpdate.hasFailed || paged.items.isNotEmpty)
          _buildGridSliver(context, paged),
        PagedLoadMoreFooterSliver(
          hiddenSpacing: widget.mobile
              ? PagedFooterSpacing.lg
              : PagedFooterSpacing.none,
          watchFooter: (ref) => ref.watch(
            videoSummaryProvider(_scope).select(
              (state) => pagedLoadMoreFooterSnapshot(state.value?.paged),
            ),
          ),
          onLoadMore: (ref) =>
              ref.read(videoSummaryProvider(_scope).notifier).loadMore(),
        ),
      ],
    );

    final scrollChild = AppPagedLoadMoreScope(
      canLoadMore: () =>
          ref.read(videoSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
          false,
      onLoadMore: notifier.loadMore,
      child: widget.mobile
          ? AppAdaptiveRefreshScrollView(
              key: const PageStorageKey<String>('mobile:pornbox:list'),
              controller: _scrollController,
              onRefresh: _refreshOverview,
              slivers: <Widget>[pinnedSection],
            )
          : CustomScrollView(
              key: const PageStorageKey<String>('desktop:videos:list'),
              controller: _scrollController,
              slivers: <Widget>[pinnedSection],
            ),
    );

    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final overlay = AppFilterResultLoadingOverlay(
      surfaceColor: widget.mobile
          ? (highContrast
                ? context.appColors.surfacePage
                : context.appColors.surfaceCard.withValues(alpha: 0.9))
          : null,
      protectedHeaderKey: _listHeaderKey,
      scrollController: _scrollController,
      isLoading: paged.filterUpdate.isLoading,
      hasPreviousItems: paged.items.isNotEmpty,
      child: scrollChild,
    );

    if (widget.mobile) {
      return Column(
        children: [
          Expanded(child: overlay),
          if (selectionMode)
            CollectionBatchBottomBar(
              enabled: selectedCount > 0 && !submitting,
              addToCollectionLabel: l10n.videoAddToCollection,
              onAddToCollection: _batchAddToCollection,
              deleteLabel: l10n.commonDelete,
              onDelete: _batchDelete,
            ),
        ],
      );
    }
    return AppPageRefreshScope(onRefresh: _refreshOverview, child: overlay);
  }

  Widget _buildGridSliver(
    BuildContext context,
    PagedViewSnapshot<VideoItemListItemDto> paged,
  ) {
    final l10n = AppLocalizations.of(context);
    final isLoading = paged.isInitialLoading;
    final items = isLoading
        ? videoSummaryPlaceholders(count: widget.mobile ? 8 : 18)
        : paged.items;
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: AppAdaptiveCardSliver<VideoItemListItemDto>(
        items: items,
        errorMessage: paged.initialError != null
            ? l10n.errorVideoListLoadFailed
            : null,
        onErrorRetry: () =>
            ref.read(videoSummaryProvider(_scope).notifier).reload(),
        emptyMessage: l10n.videoEmptyList,
        layout: AppAdaptiveCardGridLayout.masonry,
        tileAspect: (index) => items[index].coverAspectRatio,
        itemBuilder: (context, video, _) => VideoSummaryCard(
          key: ValueKey<int>(video.id),
          video: video,
          onTap: selectionMode
              ? null
              : selectionAwareTap(video.id, () => _openActions(video)),
          onLongPress: widget.mobile && !selectionMode
              ? selectionLongPressHandler(video.id)
              : null,
          onPlay: widget.mobile ? null : () => _playVideo(video),
          onThumbnails: widget.mobile ? null : () => _pushThumbnail(video.id),
          onAddToCollection: widget.mobile
              ? null
              : () => _addToCollection(video),
          onDelete: widget.mobile ? null : () => _deleteVideo(video),
          selectionMode: selectionMode,
          isSelected: isSelected(video.id),
          onSelectedChanged: (_) => handleSelectTap(video.id),
        ),
      ),
    );
  }

  List<Widget> _buildBeforeSlivers(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final collectionsAsync = ref.watch(videoCollectionsOverviewProvider);
    final hasCollections = collectionsAsync.value?.isNotEmpty == true;
    final collectionsSection = CollectionOverviewRail<VideoCollectionDto>(
      mobile: widget.mobile,
      title: l10n.videoCollectionsTitle,
      collections: collectionsAsync,
      placeholders: videoCollectionPlaceholders(count: 4),
      errorFallback: l10n.videoCollectionsLoadFailed,
      emptyMessage: l10n.videoCollectionsEmptyHint,
      onRetry: ref.read(videoCollectionsOverviewProvider.notifier).refresh,
      headerActions: <Widget>[
        if (hasCollections)
          widget.mobile
              ? AppGlassIconButton(
                  tooltip: l10n.videoViewAll,
                  icon: Icons.chevron_right_rounded,
                  onPressed: _viewAllCollections,
                )
              : AppTextButton(
                  label: l10n.videoViewAll,
                  size: AppTextButtonSize.small,
                  trailingIcon: const Icon(Icons.chevron_right_rounded),
                  emphasis: AppTextButtonEmphasis.secondary,
                  onPressed: _viewAllCollections,
                ),
        if (!widget.mobile) ...[
          SizedBox(width: context.appSpacing.sm),
          AppGlassHeaderGroup(
            children: <Widget>[
              AppGlassHeaderButton(
                icon: Icons.add_rounded,
                label: l10n.videoNewCollection,
                onTap: _createCollection,
              ),
            ],
          ),
        ],
      ],
      cardBuilder: (context, collection) => CollectionCard(
        title: collection.name,
        count: collection.itemCount,
        countIcon: Icons.video_collection_rounded,
        coverUrl: collection.coverImage?.origin,
        coverFit: BoxFit.contain,
        coverBackdrop: widget.mobile,
        onTap: () => _pushCollectionDetail(collection.id),
      ),
    );
    return <Widget>[
      if (widget.mobile)
        SliverToBoxAdapter(
          child: AppMobilePageTitle(title: l10n.routeVideosTitle),
        ),
      SliverToBoxAdapter(child: collectionsSection),
    ];
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    List<VideoItemListItemDto> videos, {
    required bool submitting,
  }) {
    final l10n = AppLocalizations.of(context);
    final videoIds = videos.map((video) => video.id);
    final hasSelection = selectedCount > 0;
    final enabled = hasSelection && !submitting;
    return CollectionSelectionHeader(
      mobile: widget.mobile,
      selectionLabel: l10n.videoSelectedCount(selectedCount),
      toggleAllLabel: isAllSelected(videoIds)
          ? l10n.videoDeselectAll
          : l10n.videoSelectAllCount(videos.length),
      onToggleAll: () => toggleSelectAll(videoIds),
      onExitSelection: exitSelection,
      actions: widget.mobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                icon: Icons.playlist_add_rounded,
                label: l10n.videoAddToCollection,
                isLoading: submitting && hasSelection,
                onTap: enabled ? _batchAddToCollection : null,
              ),
              AppGlassSelectionAction(
                icon: Icons.delete_outline_rounded,
                label: l10n.commonDelete,
                foregroundColor: hasSelection
                    ? context.appTextPalette.error
                    : null,
                isLoading: submitting && hasSelection,
                onTap: enabled ? _batchDelete : null,
              ),
            ],
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    PagedViewSnapshot<VideoItemListItemDto> paged,
    VideoFilterState filter,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        title: l10n.videoAllVideosTitle,
        countLabel: l10n.videoTotalCount(paged.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          summary: filter.triggerLabel(l10n),
          isActive: filter.hasActiveFilters,
          onPressed: () => showMobileVideoFilterDrawer(
            context,
            current: filter,
            onChanged: _applyFilter,
          ),
        ),
        VideoSortMenuButton(
          filterState: filter,
          onChanged: _applyFilter,
          useDrawer: true,
        ),
        AppGlassIconButton(
          tooltip: l10n.videoNewCollection,
          icon: Icons.add_rounded,
          onPressed: _createCollection,
        ),
      ],
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: paged.items.isNotEmpty,
      onRetryFilter: ref
          .read(videoSummaryProvider(_scope).notifier)
          .retryFilter,
    );
  }
}
