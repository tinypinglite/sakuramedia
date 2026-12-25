import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/player/providers/collection_playback_handoff.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collection_detail_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_actions_panel.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_detail_sections.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

const _collectionDetailBatchOperations = <BatchOperationType>[
  BatchOperationType.videoCollectionAdd,
  BatchOperationType.videoCollectionRemove,
  BatchOperationType.videoDelete,
];

class VideoCollectionDetailContent extends ConsumerStatefulWidget {
  const VideoCollectionDetailContent({
    super.key,
    required this.collectionId,
    required this.mobile,
  });

  final int collectionId;
  final bool mobile;

  @override
  ConsumerState<VideoCollectionDetailContent> createState() =>
      _VideoCollectionDetailContentState();
}

class _VideoCollectionDetailContentState
    extends ConsumerState<VideoCollectionDetailContent>
    with MultiSelectStateMixin<VideoCollectionDetailContent, int> {
  final _itemsScrollController = ScrollController();
  final _listHeaderKey = GlobalKey();

  AsyncNotifierProvider<VideoCollectionDetail, VideoCollectionDetailState>
  get _providerRef => videoCollectionDetailProvider(widget.collectionId);

  VideoMutationEvents get _mutationBroadcaster =>
      ref.read(videoMutationEventsProvider.notifier);

  bool get _isMobile => widget.mobile;

  AppAdaptiveModalVariant get _modalVariant => _isMobile
      ? AppAdaptiveModalVariant.drawer
      : AppAdaptiveModalVariant.dialog;

  @override
  List<int> get selectionOrderedIds =>
      ref
          .read(_providerRef)
          .value
          ?.items
          .map((item) => item.video.id)
          .toList() ??
      const <int>[];

  @override
  void dispose() {
    _itemsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_providerRef);
    final state = async.value;
    if (_isMobile) {
      syncMobileSubpageTitle(context, state?.collection.name);
    }

    final Widget content;
    final isLoading = async.isLoading && state == null;
    if (!isLoading && async.hasError && state == null) {
      final l10n = AppLocalizations.of(context);
      content = AppErrorState(
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.videoCollectionsLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => ref.read(_providerRef.notifier).refresh(),
      );
    } else if (!isLoading && state == null) {
      content = const SizedBox.shrink();
    } else {
      final displayState = isLoading
          ? videoCollectionDetailPlaceholder()
          : state!;
      content = AppSkeletonizer(
        enabled: isLoading,
        child: _buildLayout(context, displayState),
      );
    }

    if (_isMobile) return content;
    return AppPageRefreshScope(
      onRefresh: ref.read(_providerRef.notifier).refresh,
      child: content,
    );
  }

  Widget _buildLayout(BuildContext context, VideoCollectionDetailState state) {
    final spacing = context.appSpacing;
    final hasListHeader = state.items.isNotEmpty || !state.filterUpdate.isIdle;
    final submitting = selectionMode
        ? watchBatchOperationSubmitting(ref, _collectionDetailBatchOperations)
        : false;
    final header = selectionMode
        ? _buildSelectionHeader(context, state, submitting: submitting)
        : VideoCollectionListHeader(
            mobile: _isMobile,
            state: state,
            onSortChanged: (field, direction) =>
                _applySort(field: field, direction: direction),
            onRetrySort: ref.read(_providerRef.notifier).retrySort,
            onPlayAll: () => _playFrom(0),
            onEnterSelection: enterSelection,
          );
    final bodySlivers = _buildBodySlivers(context, state);
    final description = state.collection.description.trim();

    final List<Widget> slivers;
    if (_isMobile) {
      final heroSlivers = <Widget>[
        SliverToBoxAdapter(
          child: VideoCollectionMobileHero(
            collection: state.collection,
            canPlay: state.items.isNotEmpty,
            onPlayAll: () => _playFrom(0),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
      ];
      slivers = hasListHeader
          ? <Widget>[
              AppPinnedSliverSection(
                headerKey: _listHeaderKey,
                before: heroSlivers,
                header: header,
                headerBottomSpacing: spacing.md,
                after: bodySlivers,
              ),
            ]
          : <Widget>[...heroSlivers, ...bodySlivers];
    } else {
      slivers = bodySlivers;
    }

    return Column(
      crossAxisAlignment: _isMobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (!_isMobile) ...[
          if (!hasListHeader)
            Text(
              state.collection.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.title,
            )
          else
            header,
          if ((!hasListHeader || !selectionMode) && description.isNotEmpty) ...[
            SizedBox(height: spacing.sm),
            Text(description, style: context.appText.bodySoft),
          ],
          SizedBox(height: spacing.lg),
        ],
        Expanded(
          child: AppFilterResultLoadingOverlay(
            surfaceColor: _isMobile
                ? context.appColors.surfaceCard
                : context.appColors.surfaceElevated,
            isLoading: state.filterUpdate.isLoading,
            hasPreviousItems: state.items.isNotEmpty,
            child: _isMobile
                ? AppAdaptiveRefreshScrollView(
                    controller: _itemsScrollController,
                    onRefresh: ref.read(_providerRef.notifier).refresh,
                    slivers: slivers,
                  )
                : CustomScrollView(
                    controller: _itemsScrollController,
                    slivers: slivers,
                  ),
          ),
        ),
        if (_isMobile && selectionMode)
          CollectionBatchBottomBar(
            enabled: selectedCount > 0 && !submitting,
            addToCollectionLabel: AppLocalizations.of(
              context,
            ).videoAddToCollection,
            onAddToCollection: _batchAddToOtherCollection,
            removeLabel: AppLocalizations.of(context).videoRemove,
            onRemove: _batchRemove,
            deleteLabel: AppLocalizations.of(context).commonDelete,
            onDelete: _batchDelete,
          ),
      ],
    );
  }

  void _applySort({required VideoSortField? field, SortDirection? direction}) {
    if (_itemsScrollController.hasClients) {
      if (_isMobile && _listHeaderKey.currentContext != null) {
        AppPinnedListHeader.scrollToStart(
          _listHeaderKey,
          _itemsScrollController,
        );
      } else {
        _itemsScrollController.jumpTo(
          _itemsScrollController.position.minScrollExtent,
        );
      }
    }
    ref
        .read(_providerRef.notifier)
        .applySort(field: field, direction: direction);
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    VideoCollectionDetailState state, {
    required bool submitting,
  }) {
    final videoIds = state.items.map((it) => it.video.id);
    final hasSelection = selectedCount > 0;
    final enabled = hasSelection && !submitting;
    final l10n = AppLocalizations.of(context);
    return CollectionSelectionHeader(
      mobile: _isMobile,
      selectionLabel: l10n.videoSelectedCount(selectedCount),
      toggleAllLabel: isAllSelected(videoIds)
          ? l10n.videoDeselectAll
          : l10n.videoSelectAll,
      onToggleAll: () => toggleSelectAll(videoIds),
      onExitSelection: exitSelection,
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          label: l10n.videoAddToCollection,
          icon: Icons.playlist_add_rounded,
          isLoading: submitting && hasSelection,
          onTap: enabled ? _batchAddToOtherCollection : null,
        ),
        AppGlassSelectionAction(
          label: l10n.videoRemoveFromCollectionTitle,
          icon: Icons.playlist_remove_rounded,
          isLoading: submitting && hasSelection,
          onTap: enabled ? _batchRemove : null,
        ),
        AppGlassSelectionAction(
          label: l10n.videoDeleteTitle,
          icon: Icons.delete_outline_rounded,
          foregroundColor: hasSelection ? context.appTextPalette.error : null,
          isLoading: submitting && hasSelection,
          onTap: enabled ? _batchDelete : null,
        ),
      ],
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    if (state.items.isEmpty && state.filterUpdate.hasFailed) {
      return const <Widget>[SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    if (state.items.isEmpty) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            message: AppLocalizations.of(context).videoCollectionEmptyHint,
          ),
        ),
      ];
    }
    final items = state.items;
    final grid = AppAdaptiveCardSliver<VideoCollectionItemDto>(
      items: items,
      layout: AppAdaptiveCardGridLayout.masonry,
      tileAspect: (index) => items[index].video.coverAspectRatio,
      itemBuilder: (context, item, _) => _buildMemberCard(context, item.video),
    );
    if (!_isMobile) return <Widget>[grid];
    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.only(bottom: context.appSpacing.lg),
        sliver: grid,
      ),
    ];
  }

  Widget _buildMemberCard(BuildContext context, VideoItemListItemDto video) {
    final l10n = AppLocalizations.of(context);
    return CollectionMemberCard(
      key: ValueKey<int>(video.id),
      onLongPress: _isMobile && !selectionMode
          ? () => _openMemberActions(context, video)
          : null,
      coverUrl: video.coverImage?.origin,
      coverAspectRatio: null,
      title: video.displayTitle(l10n),
      subtitle: video.releaseDate == null
          ? null
          : formatAppDate(video.releaseDate!),
      onTap: selectionAwareTap(video.id, () => _playSingle(video)),
      selectionMode: selectionMode,
      isSelected: isSelected(video.id),
      actions: _isMobile
          ? const []
          : [
              CollectionMemberAction(
                icon: Icons.play_arrow_rounded,
                tooltip: l10n.widgetCollectionMemberPlay,
                menuLabel: l10n.widgetCollectionMemberPlay,
                primary: true,
                onTap: () => _playSingle(video),
              ),
              CollectionMemberAction(
                icon: Icons.photo_library_outlined,
                tooltip: l10n.widgetCollectionMemberThumbnails,
                menuLabel: l10n.widgetCollectionMemberThumbnails,
                onTap: () => _openThumbnails(video.id),
              ),
              CollectionMemberAction(
                icon: Icons.playlist_add_rounded,
                tooltip: l10n.widgetCollectionMemberAddToCollection,
                menuLabel: l10n.widgetCollectionMemberAddToCollection,
                onTap: () => _addToOtherCollection(video.id),
              ),
              CollectionMemberAction(
                icon: Icons.playlist_remove_rounded,
                tooltip: l10n.widgetCollectionMemberRemoveFromCollection,
                menuLabel: l10n.widgetCollectionMemberRemoveFromCollection,
                showMenuDividerBefore: true,
                onTap: () => _removeVideo(video.id),
              ),
              CollectionMemberAction(
                icon: Icons.delete_outline_rounded,
                tooltip: l10n.widgetCollectionMemberDeleteVideo,
                menuLabel: l10n.widgetCollectionMemberDeleteVideo,
                destructive: true,
                onTap: () => _deleteVideo(video),
              ),
            ],
    );
  }

  void _openMemberActions(BuildContext context, VideoItemListItemDto video) {
    showVideoActions(
      context,
      video: video,
      onPlay: () => _playSingle(video),
      onThumbnails: () => _openThumbnails(video.id),
      onAddToCollection: () => _addToOtherCollection(video.id),
      onRemoveFromCollection: () => _removeVideo(video.id),
      onEnterSelection: () {
        enterSelection();
        handleSelectTap(video.id);
      },
      onDelete: () => _deleteVideo(video),
      collections: video.collections
          .where((ref) => ref.id != widget.collectionId)
          .toList(),
      onCollectionTap: (ref) => context.push(
        AppPaths.videoCollectionDetail(ref.id, mobile: _isMobile),
      ),
      variant: AppAdaptiveModalVariant.drawer,
    );
  }

  void _openThumbnails(int videoId) {
    context.push<void>(AppPaths.videoThumbnail(videoId, mobile: _isMobile));
  }

  Future<void> _playSingle(VideoItemListItemDto video) async {
    if (await tryLaunchExternalVideoPlayback(
      context,
      videoId: video.id,
      title: video.displayTitle(AppLocalizations.of(context)),
    )) {
      return;
    }
    if (!mounted) return;
    await context.push<void>(
      AppPaths.videoPlayer(videoId: video.id, mobile: _isMobile),
    );
  }

  Future<void> _removeVideo(int videoId) async {
    final error = await ref.read(_providerRef.notifier).removeVideo(videoId);
    if (!mounted) return;
    if (error == null) {
      _mutationBroadcaster.reportCollectionMembershipChanged(
        videoId: videoId,
        collectionId: widget.collectionId,
      );
    }
    showToast(
      error ?? AppLocalizations.of(context).videoRemovedFromCollection,
      tone: error == null ? AppToastTone.success : AppToastTone.error,
    );
  }

  Future<void> _deleteVideo(VideoItemListItemDto video) async {
    final l10n = AppLocalizations.of(context);
    final title = video.preferredTitle;
    final label = title.isEmpty ? l10n.videoGenericVideo : '“$title”';
    final notifier = ref.read(_providerRef.notifier);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.videoDeleteTitle,
      message: video.isExternalScan
          ? l10n.videoDeleteExternalConfirmMessage(label)
          : l10n.videoDeleteConfirmMessage(label),
      danger: true,
      confirmLabel: l10n.commonDelete,
      onConfirm: () => notifier.deleteVideo(video.id),
      failureFallback: l10n.videoDeleteFailed,
    );
    if (!mounted || !confirmed) return;
    _mutationBroadcaster.reportDeleted(video.id);
    showToast(l10n.videoDeletedToast, tone: AppToastTone.success);
  }

  Future<void> _addToOtherCollection(int videoId) async {
    final l10n = AppLocalizations.of(context);
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) return;
    await runCollectionMutationWithToast(
      context: context,
      action: () => ref
          .read(videoCollectionsApiProvider)
          .addVideoToCollection(collectionId: target.id, videoItemId: videoId),
      successMessage: l10n.videoAddedToCollection(target.name),
      errorFallback: l10n.videoAddToCollectionFailed,
      onSuccess: () => _mutationBroadcaster.reportCollectionMembershipChanged(
        videoId: videoId,
        collectionId: target.id,
      ),
    );
  }

  void _playFrom(int index) {
    final state = ref.read(_providerRef).value;
    if (state == null) return;
    final sort = state.sort.apiValue;
    ref
        .read(collectionPlaybackHandoffProvider)
        .offerVideoItems(
          collectionId: widget.collectionId,
          sort: sort,
          items: state.items,
        );
    context.push(
      AppPaths.videoCollectionPlay(
        collectionId: widget.collectionId,
        startIndex: index,
        sort: sort,
        mobile: _isMobile,
      ),
    );
  }

  List<int> _selectedIds() => selectionOrderedIds.where(isSelected).toList();

  Future<void> _batchAddToOtherCollection() async {
    final ids = _selectedIds();
    if (ids.isEmpty) return;
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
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

  Future<void> _batchRemove() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.videoRemoveFromCollectionTitle,
      message: l10n.videoBatchRemoveConfirmMessage(ids.length),
      confirmLabel: l10n.videoRemove,
      failureFallback: l10n.videoDeleteFailed,
      operation: BatchOperationType.videoCollectionRemove,
      targetCollectionId: widget.collectionId,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedIds();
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
}
