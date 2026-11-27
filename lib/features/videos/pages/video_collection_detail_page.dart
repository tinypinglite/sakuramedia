import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/collection_playback_handoff.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collection_detail_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_actions_panel.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_selection_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

const _collectionDetailBatchOperations = <BatchOperationType>[
  BatchOperationType.videoCollectionAdd,
  BatchOperationType.videoCollectionRemove,
  BatchOperationType.videoDelete,
];

/// 视频合集详情双端共享页。
class VideoCollectionDetailContent extends ConsumerStatefulWidget {
  const VideoCollectionDetailContent({
    super.key,
    required this.collectionId,
    required this.mobile,
    this.surfaceColor,
    String? keyPrefix,
  }) : keyPrefix =
           keyPrefix ??
           (mobile ? 'mobile-video-collection' : 'video-collection');

  final int collectionId;
  final Color? surfaceColor;
  final String keyPrefix;
  final bool mobile;

  @override
  ConsumerState<VideoCollectionDetailContent> createState() =>
      _VideoCollectionDetailContentState();
}

class _VideoCollectionDetailContentState
    extends ConsumerState<VideoCollectionDetailContent>
    with MultiSelectStateMixin<VideoCollectionDetailContent, int> {
  late final ScrollController _itemsScrollController;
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
          .toList(growable: false) ??
      const <int>[];

  @override
  void initState() {
    super.initState();
    _itemsScrollController = ScrollController();
  }

  @override
  void dispose() {
    _itemsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_providerRef);
    final state = async.value;
    final notifier = ref.read(_providerRef.notifier);
    if (_isMobile) {
      _reportTitle(state);
    }

    final content = _buildContent(context, async);
    if (_isMobile) {
      return content;
    }
    return AppPageRefreshScope(onRefresh: notifier.refresh, child: content);
  }

  Widget _buildContent(
    BuildContext context,
    AsyncValue<VideoCollectionDetailState> async,
  ) {
    final state = async.value;
    final isLoading = async.isLoading && state == null;
    if (!isLoading && async.hasError && state == null) {
      final l10n = AppLocalizations.of(context);
      return AppErrorState(
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.videoCollectionsLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => ref.read(_providerRef.notifier).refresh(),
      );
    }
    if (!isLoading && state == null) {
      return const SizedBox.shrink();
    }

    final displayState = isLoading
        ? videoCollectionDetailPlaceholder()
        : state!;
    final hasListHeader =
        displayState.items.isNotEmpty || !displayState.filterUpdate.isIdle;
    return AppSkeletonizer(
      enabled: isLoading,
      child: _isMobile
          ? _buildMobileLayout(
              context,
              displayState,
              hasListHeader: hasListHeader,
            )
          : _buildDesktopLayout(
              context,
              displayState,
              hasListHeader: hasListHeader,
            ),
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    VideoCollectionDetailState state, {
    required bool hasListHeader,
  }) {
    final description = state.collection.description.trim();
    return Column(
      key: Key('${widget.keyPrefix}-detail-page'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!hasListHeader) _buildTitleBlock(context, state),
        if (hasListHeader)
          selectionMode
              ? _buildSelectionHeader(context, state)
              : _buildDesktopGlassListHeader(context, state),
        if (hasListHeader && !selectionMode && description.isNotEmpty) ...[
          SizedBox(height: context.appSpacing.sm),
          Text(description, style: context.appText.bodySoft),
        ],
        SizedBox(height: context.appSpacing.lg),
        Expanded(
          child: AppFilterResultLoadingOverlay(
            surfaceColor:
                widget.surfaceColor ?? context.appColors.surfaceElevated,
            isLoading: state.filterUpdate.isLoading,
            hasPreviousItems: state.items.isNotEmpty,
            child: CustomScrollView(
              controller: _itemsScrollController,
              slivers: _buildBodySlivers(context, state),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    VideoCollectionDetailState state, {
    required bool hasListHeader,
  }) {
    final spacing = context.appSpacing;
    final heroSlivers = <Widget>[
      SliverToBoxAdapter(
        child: _MobileCollectionHero(
          state: state,
          onPlayAll: state.items.isEmpty ? null : () => _playFrom(0),
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
    ];
    return Column(
      key: Key('${widget.keyPrefix}-detail-page'),
      children: [
        Expanded(
          child: AppFilterResultLoadingOverlay(
            surfaceColor: widget.surfaceColor ?? context.appColors.surfaceCard,
            isLoading: state.filterUpdate.isLoading,
            hasPreviousItems: state.items.isNotEmpty,
            child: CustomScrollView(
              key: Key('${widget.keyPrefix}-detail-scroll'),
              controller: _itemsScrollController,
              slivers: hasListHeader
                  ? <Widget>[
                      AppPinnedSliverSection(
                        headerKey: _listHeaderKey,
                        before: heroSlivers,
                        header: selectionMode
                            ? _buildSelectionHeader(context, state)
                            : _buildMobileListHeader(context, state),
                        headerBottomSpacing: spacing.md,
                        after: _buildBodySlivers(context, state),
                      ),
                    ]
                  : <Widget>[
                      ...heroSlivers,
                      ..._buildBodySlivers(context, state),
                    ],
            ),
          ),
        ),
        if (selectionMode) _buildBatchBar(context, state),
      ],
    );
  }

  Widget _buildTitleBlock(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final description = state.collection.description.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          state.collection.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.title,
        ),
        if (description.isNotEmpty) ...[
          SizedBox(height: context.appSpacing.sm),
          Text(description, style: context.appText.bodySoft),
        ],
      ],
    );
  }

  void _reportTitle(VideoCollectionDetailState? state) {
    final name = state?.collection.name.trim() ?? '';
    if (name.isEmpty) {
      return;
    }
    final notifier = AppMobileSubpageTitle.read(context);
    if (notifier == null || notifier.value == name) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        notifier.value = name;
      }
    });
  }

  int _displayItemCount(VideoCollectionDetailState state) =>
      state.collection.itemCount == 0
      ? state.items.length
      : state.collection.itemCount;

  Widget _buildMobileListHeader(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: Key('${widget.keyPrefix}-total'),
        countLabel: l10n.videoCollectionVideoCount(_displayItemCount(state)),
      ),
      actions: <Widget>[
        _buildSortMenuButton(context, state.sort),
        if (state.items.isNotEmpty)
          AppGlassIconButton(
            key: const Key('mobile-video-collection-play-all-button'),
            tooltip: l10n.videoPlayAll,
            icon: Icons.play_arrow_rounded,
            onPressed: () => _playFrom(0),
          ),
        AppGlassIconButton(
          key: Key('${widget.keyPrefix}-enter-selection-button'),
          tooltip: l10n.videoSelect,
          icon: Icons.check_circle_outline,
          onPressed: enterSelection,
        ),
      ],
      filterUpdate: state.filterUpdate,
      hasPreviousFilterItems: state.items.isNotEmpty,
      onRetryFilter: () =>
          unawaited(ref.read(_providerRef.notifier).retrySort()),
    );
  }

  Widget _buildDesktopGlassListHeader(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final collection = state.collection;
    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Tooltip(
            message: collection.name,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.appLayoutTokens.filterFieldWidthXl,
              ),
              child: Text(
                collection.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.title,
              ),
            ),
          ),
          SizedBox(width: context.appSpacing.md),
          AppGlassHeaderGroup(
            children: <Widget>[
              _buildSortMenuButton(context, state.sort),
              AppGlassHeaderText(
                key: Key('${widget.keyPrefix}-total'),
                label: l10n.videoCollectionVideoCount(_displayItemCount(state)),
              ),
            ],
          ),
        ],
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          AppGlassHeaderButton(
            key: const Key('video-collection-play-all-button'),
            icon: Icons.play_arrow_rounded,
            label: l10n.videoPlayAll,
            enabled: state.items.isNotEmpty,
            onTap: () => _playFrom(0),
            foregroundColor: Theme.of(context).colorScheme.primary,
          ),
          AppGlassHeaderButton(
            key: Key('${widget.keyPrefix}-enter-selection-button'),
            icon: Icons.check_circle_outline,
            label: l10n.videoSelect,
            onTap: enterSelection,
          ),
        ],
      ),
      filterUpdate: state.filterUpdate,
      hasPreviousFilterItems: state.items.isNotEmpty,
      onRetryFilter: () =>
          unawaited(ref.read(_providerRef.notifier).retrySort()),
    );
  }

  Widget _buildSortMenuButton(BuildContext context, VideoCollectionSort sort) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    return AppSortMenuButton<VideoSortField>(
      fields: VideoSortField.values,
      selectedField: sort.field,
      fieldLabelBuilder: (value) => value.labelWith(l10n),
      onFieldChanged: (value) => _applySort(field: value),
      selectedDirection: sort.direction,
      onDirectionChanged: (value) =>
          _applySort(field: sort.field, direction: value),
      allowDefaultOption: true,
      defaultOptionLabel: l10n.widgetVideoSortManual,
      directionVisibleWhen: (field) => field != null,
      useDrawer: _isMobile,
      glassGrouped: !_isMobile,
      iconOnly: _isMobile,
      triggerKey: Key('$keyPrefix-sort-trigger'),
      panelKey: Key('$keyPrefix-sort-panel'),
      drawerKey: _isMobile
          ? const Key('mobile-video-collection-sort-drawer')
          : null,
      fieldKeyBuilder: (value) => Key('$keyPrefix-sort-field-${value.name}'),
      directionKeyBuilder: (value) =>
          Key('$keyPrefix-sort-direction-${value.name}'),
      defaultOptionKey: Key('$keyPrefix-sort-default'),
      fieldControlKey: _isMobile ? null : Key('$keyPrefix-sort-field'),
      directionControlKey: _isMobile ? null : Key('$keyPrefix-sort-direction'),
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
    VideoCollectionDetailState state,
  ) {
    final videoIds = state.items.map((it) => it.video.id);
    final hasSelection = selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    final submitting = watchBatchOperationSubmitting(
      ref,
      _collectionDetailBatchOperations,
    );
    return CollectionSelectionHeader(
      mobile: _isMobile,
      keyPrefix: widget.keyPrefix,
      selectedCount: selectedCount,
      allSelected: isAllSelected(videoIds),
      selectionLabel: l10n.videoSelectedCount(selectedCount),
      selectAllLabel: l10n.videoSelectAll,
      deselectAllLabel: l10n.videoDeselectAll,
      countKey: Key('${widget.keyPrefix}-selection-count-text'),
      onToggleAll: () => toggleSelectAll(videoIds),
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: Key('${widget.keyPrefix}-batch-add-collection-button'),
          label: l10n.videoAddToCollection,
          icon: Icons.playlist_add_rounded,
          isLoading: submitting && hasSelection,
          onTap: hasSelection && !submitting
              ? () => _batchAddToOtherCollection(state)
              : null,
        ),
        AppGlassSelectionAction(
          key: Key('${widget.keyPrefix}-batch-remove-button'),
          label: l10n.videoRemoveFromCollectionTitle,
          icon: Icons.playlist_remove_rounded,
          isLoading: submitting && hasSelection,
          onTap: hasSelection && !submitting ? () => _batchRemove(state) : null,
        ),
        AppGlassSelectionAction(
          key: Key('${widget.keyPrefix}-batch-delete-button'),
          label: l10n.videoDeleteTitle,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          isLoading: submitting && hasSelection,
          onTap: hasSelection && !submitting ? () => _batchDelete(state) : null,
        ),
      ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final hasSelection = selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    final submitting = watchBatchOperationSubmitting(
      ref,
      _collectionDetailBatchOperations,
    );
    final enabled = hasSelection && !submitting;
    return AppSelectionBottomBar(
      key: Key('${widget.keyPrefix}-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('${widget.keyPrefix}-batch-add-collection-button'),
          label: l10n.videoAddToCollection,
          variant: AppButtonVariant.secondary,
          onPressed: enabled ? () => _batchAddToOtherCollection(state) : null,
        ),
        AppButton(
          key: Key('${widget.keyPrefix}-batch-remove-button'),
          label: l10n.videoRemove,
          variant: AppButtonVariant.secondary,
          onPressed: enabled ? () => _batchRemove(state) : null,
        ),
        AppButton(
          key: Key('${widget.keyPrefix}-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          onPressed: enabled ? () => _batchDelete(state) : null,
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
      gridKey: Key('${widget.keyPrefix}-detail-grid'),
      items: items,
      layout: AppAdaptiveCardGridLayout.masonry,
      tileAspect: (index) => items[index].video.coverAspectRatio,
      itemBuilder: (context, item, _) => _buildMemberCard(context, item),
    );
    if (!_isMobile) {
      return <Widget>[grid];
    }
    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.only(
          bottom: context.appSpacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        sliver: grid,
      ),
    ];
  }

  Widget _buildMemberCard(BuildContext context, VideoCollectionItemDto item) {
    final video = item.video;
    final prefix = widget.keyPrefix;
    return CollectionMemberCard(
      key: ValueKey<int>(video.id),
      onLongPress: _isMobile && !selectionMode
          ? selectionLongPressHandler(video.id)
          : null,
      coverUrl: video.coverImage?.origin,
      coverAspectRatio: kVideoFallbackCoverAspect,
      title: video.displayTitle(AppLocalizations.of(context)),
      subtitle: video.releaseDate == null
          ? null
          : formatAppDate(video.releaseDate!),
      onTap: selectionAwareTap(
        video.id,
        () => _openMemberActions(context, video),
      ),
      menuKey: Key('$prefix-grid-menu-${video.id}'),
      onPlay: _isMobile ? null : () => unawaited(_playSingle(video)),
      playButtonKey: Key('$prefix-grid-play-${video.id}'),
      onThumbnails: _isMobile ? null : () => _openThumbnails(video.id),
      thumbnailsButtonKey: Key('$prefix-grid-thumbnails-${video.id}'),
      onAddToCollection: _isMobile
          ? null
          : () => unawaited(_addToOtherCollection(video.id)),
      addToCollectionButtonKey: Key('$prefix-grid-add-collection-${video.id}'),
      onRemove: _isMobile ? null : () => unawaited(_removeVideo(video.id)),
      removeButtonKey: Key('$prefix-grid-remove-${video.id}'),
      onDelete: _isMobile ? null : () => unawaited(_deleteVideo(video)),
      deleteButtonKey: Key('$prefix-grid-delete-${video.id}'),
      expandToParent: true,
      selectionMode: selectionMode,
      isSelected: isSelected(video.id),
    );
  }

  void _openMemberActions(BuildContext context, VideoItemListItemDto video) {
    final otherCollections = video.collections
        .where((ref) => ref.id != widget.collectionId)
        .toList(growable: false);
    showVideoActions(
      context,
      video: video,
      onPlay: () => unawaited(_playSingle(video)),
      onThumbnails: () => _openThumbnails(video.id),
      onRemoveFromCollection: () => unawaited(_removeVideo(video.id)),
      onDelete: () => unawaited(_deleteVideo(video)),
      collections: otherCollections,
      onCollectionTap: (ref) => _isMobile
          ? MobileRoutes.videoCollectionDetail(
              collectionId: ref.id,
            ).push(context)
          : DesktopRoutes.videoCollectionDetail(
              collectionId: ref.id,
            ).push(context),
      variant: _modalVariant,
    );
  }

  void _openThumbnails(int videoId) {
    if (_isMobile) {
      MobileRoutes.videoThumbnail(videoId: videoId).push<void>(context);
    } else {
      DesktopRoutes.videoThumbnail(videoId: videoId).push(context);
    }
  }

  Future<void> _playSingle(VideoItemListItemDto video) async {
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
    if (_isMobile) {
      await MobileRoutes.videoPlayer(videoId: video.id).push<void>(context);
      return;
    }
    DesktopRoutes.videoPlayer(videoId: video.id).push(context);
  }

  Future<void> _removeVideo(int videoId) async {
    final error = await ref.read(_providerRef.notifier).removeVideo(videoId);
    if (!mounted) {
      return;
    }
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
      message: l10n.videoDeleteConfirmMessage(label),
      danger: true,
      confirmLabel: l10n.commonDelete,
      confirmKey: Key('${widget.keyPrefix}-delete-confirm-button'),
      dialogKey: _isMobile ? Key('${widget.keyPrefix}-delete-drawer') : null,
      onConfirm: () => notifier.deleteVideo(video.id),
      failureFallback: l10n.videoDeleteFailed,
    );
    if (!mounted || !confirmed) {
      return;
    }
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
    if (!mounted || target == null) {
      return;
    }
    try {
      await ref
          .read(videoCollectionsApiProvider)
          .addVideoToCollection(collectionId: target.id, videoItemId: videoId);
      if (!mounted) {
        return;
      }
      _mutationBroadcaster.reportCollectionMembershipChanged(
        videoId: videoId,
        collectionId: target.id,
      );
      showToast(
        l10n.videoAddedToCollection(target.name),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.videoAddToCollectionFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _playFrom(int index) async {
    final state = ref.read(_providerRef).value;
    if (state == null) {
      return;
    }
    final sort = state.sort.apiValue;
    ref
        .read(collectionPlaybackHandoffProvider)
        .offerVideoItems(
          collectionId: widget.collectionId,
          sort: sort,
          items: state.items,
        );
    if (_isMobile) {
      MobileRoutes.videoCollectionPlay(
        collectionId: widget.collectionId,
        startIndex: index,
        sort: sort,
      ).push(context);
      return;
    }
    DesktopRoutes.videoCollectionPlay(
      collectionId: widget.collectionId,
      startIndex: index,
      sort: sort,
    ).push(context);
  }

  List<int> _selectedIds(VideoCollectionDetailState state) => state.items
      .where((it) => isSelected(it.video.id))
      .map((it) => it.video.id)
      .toList(growable: false);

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
    if (mounted && submitted) {
      exitSelection();
    }
  }

  Future<void> _batchAddToOtherCollection(
    VideoCollectionDetailState state,
  ) async {
    final ids = _selectedIds(state);
    if (ids.isEmpty) {
      return;
    }
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) {
      return;
    }
    await _submitBatch(
      operation: BatchOperationType.videoCollectionAdd,
      targetCollectionId: target.id,
      ids: ids,
    );
  }

  Future<void> _confirmAndSubmitBatch(
    VideoCollectionDetailState state, {
    required String opKey,
    required String title,
    required String Function(int count) messageBuilder,
    required String mobileConfirmLabel,
    required BatchOperationType operation,
    int? targetCollectionId,
  }) async {
    final ids = _selectedIds(state);
    if (ids.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: title,
      message: messageBuilder(ids.length),
      danger: true,
      confirmLabel: _isMobile ? mobileConfirmLabel : l10n.videoConfirm,
      confirmKey: Key(
        _isMobile
            ? '${widget.keyPrefix}-batch-$opKey-confirm-button'
            : '${widget.keyPrefix}-batch-confirm-button',
      ),
      dialogKey: _isMobile
          ? Key('${widget.keyPrefix}-batch-$opKey-drawer')
          : null,
      failureFallback: l10n.videoDeleteFailed,
    );
    if (!mounted || !confirmed) {
      return;
    }
    await _submitBatch(
      operation: operation,
      targetCollectionId: targetCollectionId,
      ids: ids,
    );
  }

  Future<void> _batchRemove(VideoCollectionDetailState state) {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      state,
      opKey: 'remove',
      title: l10n.videoRemoveFromCollectionTitle,
      messageBuilder: l10n.videoBatchRemoveConfirmMessage,
      mobileConfirmLabel: l10n.videoRemove,
      operation: BatchOperationType.videoCollectionRemove,
      targetCollectionId: widget.collectionId,
    );
  }

  Future<void> _batchDelete(VideoCollectionDetailState state) {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      state,
      opKey: 'delete',
      title: l10n.videoDeleteTitle,
      messageBuilder: l10n.videoBatchDeleteConfirmMessage,
      mobileConfirmLabel: l10n.commonDelete,
      operation: BatchOperationType.videoDelete,
    );
  }
}

class _MobileCollectionHero extends StatelessWidget {
  const _MobileCollectionHero({required this.state, required this.onPlayAll});

  final VideoCollectionDetailState state;
  final VoidCallback? onPlayAll;

  @override
  Widget build(BuildContext context) {
    final collection = state.collection;
    final description = collection.description.trim();
    final coverUrl = collection.coverImage?.origin.trim();
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final overlay = context.appColors.mediaOverlayStrong;

    return ClipRRect(
      key: const Key('mobile-video-collection-hero'),
      borderRadius: context.appRadius.lgBorder,
      child: AspectRatio(
        aspectRatio: kVideoFallbackCoverAspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: context.appColors.surfaceMuted),
            if (coverUrl != null && coverUrl.isNotEmpty)
              MaskedImage(url: coverUrl, fit: BoxFit.cover)
            else
              Center(
                child: Icon(
                  Icons.video_collection_outlined,
                  size: context.appComponentTokens.iconSizeXl,
                  color: context.appTextPalette.muted,
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    overlay.withValues(alpha: 0.08),
                    overlay.withValues(alpha: 0.18),
                    overlay.withValues(alpha: 0.9),
                  ],
                  stops: const <double>[0, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: spacing.lg,
              right: spacing.md,
              bottom: spacing.md,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          collection.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.display.copyWith(
                            color: context.appTextPalette.onMedia,
                            height: 1.08,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          SizedBox(height: spacing.xs),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.appText.caption.copyWith(
                              color: context.appTextPalette.onMedia.withValues(
                                alpha: 0.78,
                              ),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: spacing.md),
                  AppGlassIconButton(
                    key: const Key('mobile-video-collection-hero-play-button'),
                    tooltip: l10n.videoPlayAll,
                    icon: Icons.play_arrow_rounded,
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    size: 48,
                    iconSize: 26,
                    prominent: true,
                    onPressed: onPlayAll,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
