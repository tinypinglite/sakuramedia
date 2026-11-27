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
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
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
      _reportTitle(state?.collection.name);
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
        : _buildListHeader(context, state);
    final bodySlivers = _buildBodySlivers(context, state);
    final description = state.collection.description.trim();

    final List<Widget> slivers;
    if (_isMobile) {
      final heroSlivers = <Widget>[
        SliverToBoxAdapter(child: _buildMobileHero(context, state)),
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
      key: Key('${widget.keyPrefix}-detail-page'),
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
            surfaceColor:
                widget.surfaceColor ??
                (_isMobile
                    ? context.appColors.surfaceCard
                    : context.appColors.surfaceElevated),
            isLoading: state.filterUpdate.isLoading,
            hasPreviousItems: state.items.isNotEmpty,
            child: CustomScrollView(
              key: _isMobile ? Key('${widget.keyPrefix}-detail-scroll') : null,
              controller: _itemsScrollController,
              slivers: slivers,
            ),
          ),
        ),
        if (_isMobile && selectionMode)
          _buildBatchBar(context, submitting: submitting),
      ],
    );
  }

  void _reportTitle(String? rawName) {
    final name = rawName?.trim() ?? '';
    if (name.isEmpty) return;
    final notifier = AppMobileSubpageTitle.read(context);
    if (notifier == null || notifier.value == name) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notifier.value = name;
    });
  }

  Widget _buildListHeader(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final itemCount = state.collection.itemCount == 0
        ? state.items.length
        : state.collection.itemCount;
    final countLabel = l10n.videoCollectionVideoCount(itemCount);
    final retrySort = ref.read(_providerRef.notifier).retrySort;

    if (_isMobile) {
      return AppMobileListHeader(
        leading: AppMobileHeaderText(
          key: Key('${widget.keyPrefix}-total'),
          countLabel: countLabel,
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
        onRetryFilter: retrySort,
      );
    }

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
                label: countLabel,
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
      onRetryFilter: retrySort,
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
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                key: Key('${widget.keyPrefix}-batch-add-collection-button'),
                label: l10n.videoAddToCollection,
                icon: Icons.playlist_add_rounded,
                isLoading: submitting && hasSelection,
                onTap: enabled ? _batchAddToOtherCollection : null,
              ),
              AppGlassSelectionAction(
                key: Key('${widget.keyPrefix}-batch-remove-button'),
                label: l10n.videoRemoveFromCollectionTitle,
                icon: Icons.playlist_remove_rounded,
                isLoading: submitting && hasSelection,
                onTap: enabled ? _batchRemove : null,
              ),
              AppGlassSelectionAction(
                key: Key('${widget.keyPrefix}-batch-delete-button'),
                label: l10n.videoDeleteTitle,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                isLoading: submitting && hasSelection,
                onTap: enabled ? _batchDelete : null,
              ),
            ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(BuildContext context, {required bool submitting}) {
    final l10n = AppLocalizations.of(context);
    final enabled = selectedCount > 0 && !submitting;
    return AppSelectionBottomBar(
      key: Key('${widget.keyPrefix}-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('${widget.keyPrefix}-batch-add-collection-button'),
          label: l10n.videoAddToCollection,
          variant: AppButtonVariant.secondary,
          onPressed: enabled ? _batchAddToOtherCollection : null,
        ),
        AppButton(
          key: Key('${widget.keyPrefix}-batch-remove-button'),
          label: l10n.videoRemove,
          variant: AppButtonVariant.secondary,
          onPressed: enabled ? _batchRemove : null,
        ),
        AppButton(
          key: Key('${widget.keyPrefix}-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          onPressed: enabled ? _batchDelete : null,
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
      itemBuilder: (context, item, _) => _buildMemberCard(context, item.video),
    );
    if (!_isMobile) return <Widget>[grid];
    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.only(
          bottom: context.appSpacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        sliver: grid,
      ),
    ];
  }

  Widget _buildMemberCard(BuildContext context, VideoItemListItemDto video) {
    final l10n = AppLocalizations.of(context);
    return CollectionMemberCard(
      key: ValueKey<int>(video.id),
      onLongPress: _isMobile && !selectionMode
          ? selectionLongPressHandler(video.id)
          : null,
      coverUrl: video.coverImage?.origin,
      coverAspectRatio: null,
      title: video.displayTitle(l10n),
      subtitle: video.releaseDate == null
          ? null
          : formatAppDate(video.releaseDate!),
      onTap: selectionAwareTap(
        video.id,
        () => _openMemberActions(context, video),
      ),
      selectionMode: selectionMode,
      isSelected: isSelected(video.id),
      actions: _isMobile
          ? const []
          : [
              CollectionMemberAction(
                icon: Icons.play_arrow_rounded,
                tooltip: l10n.widgetCollectionMemberPlay,
                primary: true,
                onTap: () => _playSingle(video),
              ),
              CollectionMemberAction(
                icon: Icons.photo_library_outlined,
                tooltip: l10n.widgetCollectionMemberThumbnails,
                onTap: () => _openThumbnails(video.id),
              ),
              CollectionMemberAction(
                icon: Icons.playlist_add_rounded,
                tooltip: l10n.widgetCollectionMemberAddToCollection,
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

  Widget _buildMobileHero(
    BuildContext context,
    VideoCollectionDetailState state,
  ) {
    final collection = state.collection;
    final description = collection.description.trim();
    final coverUrl = collection.coverImage?.origin.trim();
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
                    tooltip: AppLocalizations.of(context).videoPlayAll,
                    icon: Icons.play_arrow_rounded,
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    size: 48,
                    iconSize: 26,
                    prominent: true,
                    onPressed: state.items.isEmpty ? null : () => _playFrom(0),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMemberActions(BuildContext context, VideoItemListItemDto video) {
    showVideoActions(
      context,
      video: video,
      onPlay: () => _playSingle(video),
      onThumbnails: () => _openThumbnails(video.id),
      onRemoveFromCollection: () => _removeVideo(video.id),
      onDelete: () => _deleteVideo(video),
      collections: video.collections
          .where((ref) => ref.id != widget.collectionId)
          .toList(),
      onCollectionTap: (ref) => context.push(
        AppPaths.videoCollectionDetail(ref.id, mobile: _isMobile),
      ),
      variant: _modalVariant,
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
      message: l10n.videoDeleteConfirmMessage(label),
      danger: true,
      confirmLabel: l10n.commonDelete,
      confirmKey: Key('${widget.keyPrefix}-delete-confirm-button'),
      dialogKey: _isMobile ? Key('${widget.keyPrefix}-delete-drawer') : null,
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
    try {
      await ref
          .read(videoCollectionsApiProvider)
          .addVideoToCollection(collectionId: target.id, videoItemId: videoId);
      if (!mounted) return;
      _mutationBroadcaster.reportCollectionMembershipChanged(
        videoId: videoId,
        collectionId: target.id,
      );
      showToast(
        l10n.videoAddedToCollection(target.name),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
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

  Future<void> _batchAddToOtherCollection() async {
    final ids = _selectedIds();
    if (ids.isEmpty) return;
    final target = await showPickVideoCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) return;
    await _submitBatch(
      operation: BatchOperationType.videoCollectionAdd,
      targetCollectionId: target.id,
      ids: ids,
    );
  }

  Future<void> _confirmAndSubmitBatch({
    required String opKey,
    required String title,
    required String Function(int count) messageBuilder,
    required String mobileConfirmLabel,
    required BatchOperationType operation,
    int? targetCollectionId,
  }) async {
    final ids = _selectedIds();
    if (ids.isEmpty) return;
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
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: operation,
      targetCollectionId: targetCollectionId,
      ids: ids,
    );
  }

  Future<void> _batchRemove() {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      opKey: 'remove',
      title: l10n.videoRemoveFromCollectionTitle,
      messageBuilder: l10n.videoBatchRemoveConfirmMessage,
      mobileConfirmLabel: l10n.videoRemove,
      operation: BatchOperationType.videoCollectionRemove,
      targetCollectionId: widget.collectionId,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      opKey: 'delete',
      title: l10n.videoDeleteTitle,
      messageBuilder: l10n.videoBatchDeleteConfirmMessage,
      mobileConfirmLabel: l10n.commonDelete,
      operation: BatchOperationType.videoDelete,
    );
  }
}
