import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/page_cache_keys.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/riverpod_page_cache_provider.dart';
import 'package:sakuramedia/app/riverpod_page_cache.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_view_snapshot.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/videos/data/dto/video_item_list_item_dto.dart';
import 'package:sakuramedia/features/videos/presentation/actions/video_playback_launcher.dart';
import 'package:sakuramedia/features/videos/presentation/controllers/listing/video_filter_state.dart';
import 'package:sakuramedia/features/videos/presentation/pages/mobile/video_filter_drawer.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_actions_modal.dart';
import 'package:sakuramedia/features/videos/presentation/pages/shared/video_overview_collections_section.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_summary_provider.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_summary_scope.dart';
import 'package:sakuramedia/features/videos/presentation/video_display_title.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/collections/add_to_video_collection_dialog.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/collections/create_video_collection_dialog.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/collections/pick_video_collection_dialog.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/listing/video_glass_list_header.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/listing/video_overview_grid_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/domain/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/widgets/domain/videos/video_sort_menu_button.dart';

/// PornBox 首页双端共享页：合集横滑区 + 吸顶视频瀑布流 + 单条/批量动作。
class VideoListPage extends ConsumerStatefulWidget {
  const VideoListPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<VideoListPage> createState() => _VideoListPageState();
}

class _VideoListPageState extends ConsumerState<VideoListPage>
    with MultiSelectStateMixin<VideoListPage, int> {
  late final ScrollController _scrollController;
  final GlobalKey _listHeaderKey = GlobalKey();
  RiverpodPageHandle? _pageCacheHandle;
  bool _railRefreshScheduled = false;

  VideoSummaryScope get _scope =>
      widget.mobile ? VideoSummaryScope.mobile : VideoSummaryScope.desktop;

  String get _cacheKey =>
      widget.mobile ? mobilePornboxPageCacheKey() : desktopVideosPageCacheKey();

  List<VideoItemListItemDto> get _loadedVideos =>
      ref.read(videoSummaryProvider(_scope)).value?.paged.items ??
      const <VideoItemListItemDto>[];

  VideoFilterState get _currentFilter =>
      ref.read(videoSummaryProvider(_scope)).value?.filter ??
      VideoFilterState.initial;

  bool get _canAutoLoadMore =>
      ref.read(videoSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
      false;

  @override
  List<int> get selectionOrderedIds =>
      _loadedVideos.map((video) => video.id).toList(growable: false);

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _pageCacheHandle = ref
        .read(riverpodPageCacheProvider)
        .obtain(
          key: _cacheKey,
          resolveLinks: () {
            final link = ref
                .read(videoSummaryProvider(_scope).notifier)
                .cacheLink;
            return link == null ? const [] : [link];
          },
        );
  }

  @override
  void dispose() {
    _pageCacheHandle?.release();
    _scrollController.dispose();
    super.dispose();
  }

  List<VideoItemListItemDto> _selectedVideos() => _loadedVideos
      .where((video) => isSelected(video.id))
      .toList(growable: false);

  Future<void> _loadMore() =>
      ref.read(videoSummaryProvider(_scope).notifier).loadMore();

  void _scheduleCollectionsRefresh() {
    if (_railRefreshScheduled) {
      return;
    }
    _railRefreshScheduled = true;
    scheduleMicrotask(() {
      _railRefreshScheduled = false;
      if (!mounted) {
        return;
      }
      unawaited(ref.read(videoCollectionsOverviewProvider.notifier).refresh());
    });
  }

  Future<void> _refreshOverview() async {
    await Future.wait<void>([
      ref.read(videoSummaryProvider(_scope).notifier).refresh(),
      ref.read(videoCollectionsOverviewProvider.notifier).refresh(),
    ]);
  }

  void _applyFilter(VideoFilterState next) {
    if (next.matches(_currentFilter)) {
      return;
    }
    if (_scrollController.hasClients) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
    }
    unawaited(
      ref.read(videoSummaryProvider(_scope).notifier).applyFilter(next),
    );
  }

  void _retryFilter() {
    unawaited(ref.read(videoSummaryProvider(_scope).notifier).retryFilter());
  }

  void _openActions(VideoItemListItemDto video) {
    showVideoActions(
      context,
      video: video,
      onPlay: widget.mobile
          ? () => _playVideo(video)
          : () => unawaited(_playVideo(video)),
      onThumbnails: widget.mobile
          ? () => MobileRoutes.videoThumbnail(
              videoId: video.id,
            ).push<void>(context)
          : () => DesktopRoutes.videoThumbnail(videoId: video.id).push(context),
      onAddToCollection: () => _addToCollection(video),
      onDelete: () => _deleteVideo(video),
      collections: video.collections,
      onCollectionTap: (collectionRef) => widget.mobile
          ? MobileRoutes.videoCollectionDetail(
              collectionId: collectionRef.id,
            ).push(context)
          : DesktopRoutes.videoCollectionDetail(
              collectionId: collectionRef.id,
            ).push(context),
      variant: widget.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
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
    if (!mounted) {
      return;
    }
    if (widget.mobile) {
      await MobileRoutes.videoPlayer(videoId: video.id).push<void>(context);
      return;
    }
    DesktopRoutes.videoPlayer(videoId: video.id).push(context);
  }

  Future<void> _addToCollection(VideoItemListItemDto video) async {
    await showAddToVideoCollectionDialog(
      context,
      videoItemId: video.id,
      collectedRefs: video.collections,
      presentation: widget.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
    );
    if (!mounted) {
      return;
    }
    ref
        .read(videoMutationEventsProvider.notifier)
        .reportCollectionMembershipChanged(videoId: video.id);
  }

  Future<void> _deleteVideo(VideoItemListItemDto video) async {
    final l10n = AppLocalizations.of(context);
    final title = video.preferredTitle.trim();
    final label = title.isEmpty ? l10n.videoGenericVideo : '“$title”';
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.videoDeleteTitle,
      message: l10n.videoDeleteConfirmMessage(label),
      danger: true,
      confirmLabel: l10n.commonDelete,
      dialogKey: widget.mobile ? const Key('mobile-video-delete-drawer') : null,
      confirmKey: Key(
        widget.mobile
            ? 'mobile-video-delete-confirm-button'
            : 'video-delete-confirm-button',
      ),
      onConfirm: () => ref.read(videosApiProvider).deleteVideo(video.id),
      failureFallback: l10n.videoDeleteFailed,
    );
    if (!mounted || !confirmed) {
      return;
    }
    ref.read(videoMutationEventsProvider.notifier).reportDeleted(video.id);
    showToast(l10n.videoDeletedToast, tone: AppToastTone.success);
  }

  Future<void> _batchAddToCollection() async {
    final selected = _selectedVideos();
    if (selected.isEmpty) {
      return;
    }
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: widget.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
    );
    if (!mounted || target == null) {
      return;
    }
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.videoCollectionAdd,
      targetCollectionId: target.id,
      ids: selected.map((video) => video.id).toList(growable: false),
    );
    if (!mounted) {
      return;
    }
    if (submitted) exitSelection();
  }

  Future<void> _batchDelete() async {
    final selected = _selectedVideos();
    if (selected.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.videoDeleteTitle,
      message: l10n.videoBatchDeleteConfirmMessage(selected.length),
      danger: true,
      confirmLabel: l10n.commonDelete,
      dialogKey: widget.mobile
          ? const Key('mobile-videos-batch-delete-drawer')
          : null,
      confirmKey: Key(
        widget.mobile
            ? 'mobile-videos-batch-delete-confirm-button'
            : 'videos-batch-delete-confirm-button',
      ),
    );
    if (!mounted || !confirmed) {
      return;
    }
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.videoDelete,
      ids: selected.map((video) => video.id).toList(growable: false),
    );
    if (!mounted) {
      return;
    }
    if (submitted) exitSelection();
  }

  Future<void> _createCollection() async {
    final created = await showVideoCollectionDialog(
      context,
      presentation: widget.mobile
          ? CollectionEditorPresentation.bottomFormSheet
          : CollectionEditorPresentation.dialog,
    );
    if (!mounted || created == null) {
      return;
    }
    await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
    if (widget.mobile && mounted) {
      showToast(
        AppLocalizations.of(context).videoCollectionCreated,
        tone: AppToastTone.success,
      );
    }
  }

  Future<void> _viewAllCollections() async {
    if (widget.mobile) {
      await MobileRoutes.videoCollections().push<void>(context);
    } else {
      await DesktopRoutes.videoCollections().push<void>(context);
    }
    if (!mounted) {
      return;
    }
    await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
  }

  Future<void> _openFilterDrawer() async {
    await showMobileVideoFilterDrawer(
      context,
      current: _currentFilter,
      onChanged: _applyFilter,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(videoMutationEventsProvider, (_, next) {
      if (next.value != null) {
        _scheduleCollectionsRefresh();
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
    final pinnedSection = AppPinnedSliverSection(
      key: widget.mobile ? null : const Key('videos-page-list'),
      headerKey: _listHeaderKey,
      before: _buildBeforeSlivers(context, l10n),
      header: widget.mobile
          ? _buildMobileHeader(context, paged, filter)
          : VideoGlassListHeader(
              filterState: filter,
              total: paged.total,
              filterUpdate: paged.filterUpdate,
              hasPreviousFilterItems: paged.items.isNotEmpty,
              onFilterChanged: _applyFilter,
              onRetryFilter: _retryFilter,
              onEnterSelection: !selectionMode && paged.items.isNotEmpty
                  ? enterSelection
                  : null,
              selectionHeader: selectionMode
                  ? _buildDesktopSelectionHeader(context)
                  : null,
              totalKey: const Key('videos-page-total'),
            ),
      headerBottomSpacing: widget.mobile
          ? context.appSpacing.md
          : context.appSpacing.lg,
      after: <Widget>[
        if (!paged.filterUpdate.hasFailed || paged.items.isNotEmpty)
          VideoOverviewGridSliver(
            gridKey: widget.mobile
                ? const Key('mobile-pornbox-grid')
                : const Key('video-summary-grid'),
            videos: paged.items,
            isLoading: paged.isInitialLoading,
            placeholderCount: widget.mobile ? 8 : 18,
            errorMessage: paged.initialError != null
                ? l10n.errorVideoListLoadFailed
                : null,
            onErrorRetry: () => unawaited(
              ref.read(videoSummaryProvider(_scope).notifier).reload(),
            ),
            emptyMessage: l10n.videoEmptyList,
            onVideoTap: (video) =>
                selectionAwareTap(video.id, () => _openActions(video))(),
            onVideoLongPress: widget.mobile
                ? (video) => selectionLongPressHandler(video.id).call()
                : null,
            onVideoPlay: widget.mobile
                ? null
                : (video) => unawaited(_playVideo(video)),
            onVideoThumbnails: widget.mobile
                ? null
                : (video) => DesktopRoutes.videoThumbnail(
                    videoId: video.id,
                  ).push(context),
            onVideoAddToCollection: widget.mobile
                ? null
                : (video) => unawaited(_addToCollection(video)),
            onVideoDelete: widget.mobile
                ? null
                : (video) => unawaited(_deleteVideo(video)),
            selectionMode: selectionMode,
            selectedIds: selectedIds,
            onVideoToggleSelect: (video) => handleSelectTap(video.id),
          ),
        PagedLoadMoreFooterSliver(
          hiddenSpacing: widget.mobile
              ? PagedFooterSpacing.lg
              : PagedFooterSpacing.none,
          watchFooter: (ref) => ref.watch(
            videoSummaryProvider(_scope).select(
              (state) => pagedLoadMoreFooterSnapshot(state.value?.paged),
            ),
          ),
          onLoadMore: (ref) => unawaited(
            ref.read(videoSummaryProvider(_scope).notifier).loadMore(),
          ),
        ),
      ],
    );

    final scrollChild = AppPagedLoadMoreScope(
      canLoadMore: () => _canAutoLoadMore,
      onLoadMore: _loadMore,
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
          if (selectionMode) _buildMobileBatchBar(context),
        ],
      );
    }
    return AppPageRefreshScope(onRefresh: _refreshOverview, child: overlay);
  }

  List<Widget> _buildBeforeSlivers(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    if (widget.mobile) {
      return <Widget>[
        SliverToBoxAdapter(
          child: AppMobilePageTitle(
            key: const Key('mobile-pornbox-large-title'),
            title: l10n.routeVideosTitle,
          ),
        ),
        SliverToBoxAdapter(
          child: VideoOverviewCollectionsSection(
            mobile: true,
            onViewAll: _viewAllCollections,
            onCollectionTap: (collection) => MobileRoutes.videoCollectionDetail(
              collectionId: collection.id,
            ).push(context),
          ),
        ),
      ];
    }
    return <Widget>[
      SliverToBoxAdapter(
        child: Column(
          key: const Key('videos-page'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VideoOverviewCollectionsSection(
              mobile: false,
              onViewAll: _viewAllCollections,
              onCreate: _createCollection,
              onCollectionTap: (collection) =>
                  DesktopRoutes.videoCollectionDetail(
                    collectionId: collection.id,
                  ).push(context),
            ),
            SizedBox(height: context.appSpacing.lg),
          ],
        ),
      ),
    ];
  }

  Widget _buildDesktopSelectionHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final videoIds = _loadedVideos.map((video) => video.id);
    final allSelected = isAllSelected(videoIds);
    final hasSelection = selectedCount > 0;
    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.videoCollectionAdd,
      BatchOperationType.videoDelete,
    ]);

    return AppGlassSelectionHeader(
      selectionLabel: l10n.videoSelectedCount(selectedCount),
      countKey: const Key('videos-selection-count-text'),
      selectAllLabel: allSelected
          ? l10n.videoDeselectAll
          : l10n.videoSelectAllCount(_loadedVideos.length),
      selectAllKey: const Key('videos-select-all-button'),
      onToggleAll: _loadedVideos.isEmpty
          ? null
          : () => toggleSelectAll(videoIds),
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: const Key('videos-batch-add-collection-button'),
          icon: Icons.playlist_add_rounded,
          label: l10n.videoAddToCollection,
          isLoading: submitting && hasSelection,
          onTap: hasSelection && !submitting ? _batchAddToCollection : null,
        ),
        AppGlassSelectionAction(
          key: const Key('videos-batch-delete-button'),
          icon: Icons.delete_outline_rounded,
          label: l10n.commonDelete,
          foregroundColor: hasSelection ? context.appTextPalette.error : null,
          isLoading: submitting && hasSelection,
          onTap: hasSelection && !submitting ? _batchDelete : null,
        ),
      ],
      exitKey: const Key('videos-exit-selection-button'),
      onExitSelection: exitSelection,
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    PagedViewSnapshot<VideoItemListItemDto> paged,
    VideoFilterState filter,
  ) {
    final videos = paged.items;
    final l10n = AppLocalizations.of(context);
    if (selectionMode) {
      final videoIds = videos.map((video) => video.id);
      final allSelected = isAllSelected(videoIds);
      return AppMobileSelectionHeader(
        selectionLabel: l10n.videoSelectedCount(selectedCount),
        countKey: const Key('mobile-pornbox-selection-count'),
        exitKey: const Key('mobile-pornbox-exit-selection-button'),
        onExitSelection: exitSelection,
        selectAllKey: const Key('mobile-pornbox-select-all-button'),
        selectAllTooltip: allSelected
            ? l10n.videoDeselectAll
            : l10n.videoSelectAllCount(videos.length),
        onToggleAll: videos.isEmpty ? null : () => toggleSelectAll(videoIds),
      );
    }

    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: const Key('mobile-pornbox-total'),
        title: l10n.videoAllVideosTitle,
        countLabel: l10n.videoTotalCount(paged.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: const Key('mobile-pornbox-filter-button'),
          summary: filter.triggerLabel(l10n),
          isActive: filter.hasActiveFilters,
          onPressed: _openFilterDrawer,
        ),
        VideoSortMenuButton(
          triggerKey: const Key('mobile-pornbox-sort-trigger'),
          drawerKey: const Key('mobile-pornbox-sort-drawer'),
          keyPrefix: 'mobile-pornbox',
          filterState: filter,
          onChanged: _applyFilter,
          useDrawer: true,
          iconOnly: true,
        ),
        AppGlassIconButton(
          key: const Key('mobile-pornbox-create-collection-button'),
          tooltip: l10n.videoNewCollection,
          icon: Icons.add_rounded,
          onPressed: _createCollection,
        ),
      ],
      filterUpdate: paged.filterUpdate,
      hasPreviousFilterItems: videos.isNotEmpty,
      onRetryFilter: _retryFilter,
    );
  }

  Widget _buildMobileBatchBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasSelection = selectedCount > 0;
    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.videoCollectionAdd,
      BatchOperationType.videoDelete,
    ]);
    return AppSelectionBottomBar(
      key: const Key('mobile-pornbox-batch-bottom-bar'),
      actions: [
        AppButton(
          key: const Key('mobile-pornbox-batch-add-collection-button'),
          label: l10n.videoAddToCollection,
          variant: AppButtonVariant.secondary,
          onPressed: hasSelection && !submitting ? _batchAddToCollection : null,
        ),
        AppButton(
          key: const Key('mobile-pornbox-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          onPressed: hasSelection && !submitting ? _batchDelete : null,
        ),
      ],
    );
  }
}
