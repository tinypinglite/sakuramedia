import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collections_overview_provider.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/providers/clips_overview_provider.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/features/clips/widgets/clip_placeholders.dart';
import 'package:sakuramedia/features/clips/widgets/rename_clip_dialog.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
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
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

class ClipsOverviewContent extends ConsumerStatefulWidget {
  const ClipsOverviewContent({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<ClipsOverviewContent> createState() =>
      _ClipsOverviewContentState();
}

class _ClipsOverviewContentState extends ConsumerState<ClipsOverviewContent>
    with MultiSelectStateMixin<ClipsOverviewContent, int> {
  static const List<BatchOperationType> _batchTypes = <BatchOperationType>[
    BatchOperationType.clipCollectionAdd,
    BatchOperationType.clipDelete,
  ];

  final _scrollController = ScrollController();
  final _listHeaderKey = GlobalKey();

  bool get _mobile => widget.mobile;
  AppAdaptiveModalVariant get _modalVariant =>
      _mobile ? AppAdaptiveModalVariant.drawer : AppAdaptiveModalVariant.dialog;

  @override
  List<int> get selectionOrderedIds =>
      ref
          .read(clipsOverviewProvider)
          .value
          ?.paged
          .items
          .map((clip) => clip.clipId)
          .toList() ??
      const <int>[];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 删除切片同步精准移除网格项；筛选合集归属时成员变更刷新列表，并刷新合集概览。
  void _onMutation(ClipMutationChange change) {
    if (change.kind == ClipMutationKind.deleted && change.clipId != null) {
      ref.read(clipsOverviewProvider.notifier).removeClip(change.clipId!);
    } else if (change.kind == ClipMutationKind.collectionMembershipChanged &&
        ref
                .read(clipsOverviewProvider)
                .value
                ?.filter
                .collectionMembership
                .isFiltered ==
            true) {
      ref.read(clipsOverviewProvider.notifier).refresh();
    }
    ref.read(clipCollectionsOverviewProvider.notifier).refresh();
  }

  Future<void> _refresh() => Future.wait<void>([
    ref.read(clipsOverviewProvider.notifier).refresh(),
    ref.read(clipCollectionsOverviewProvider.notifier).refresh(),
  ]);

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<ClipMutationChange>>(clipMutationEventsProvider, (
      _,
      next,
    ) {
      if (next.value case final change?) _onMutation(change);
    });
    ref.listen(clipsOverviewProvider.select((async) => async.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        exitSelection();
      }
    });

    final clipsView = ref.watch(
      clipsOverviewProvider.select(
        (async) => pagedViewSnapshot(async, (state) => state.paged),
      ),
    );
    final collectionsAsync = ref.watch(clipCollectionsOverviewProvider);
    final submitting = selectionMode
        ? watchBatchOperationSubmitting(ref, _batchTypes)
        : false;

    if (!_mobile && clipsView.initialError != null) {
      final l10n = AppLocalizations.of(context);
      return AppPageRefreshScope(
        onRefresh: _refresh,
        child: AppErrorState(
          title: l10n.errorClipLoadFailed,
          message: apiErrorMessage(
            clipsView.initialError!,
            fallback: l10n.errorClipLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.read(clipsOverviewProvider.notifier).refresh(),
        ),
      );
    }

    final autoLoadEnabled =
        !_mobile || ref.watch(mobileOverviewTabIndexProvider) == 3;
    final body = _buildFilterableBody(
      context: context,
      clipsView: clipsView,
      collectionsAsync: collectionsAsync,
      autoLoadEnabled: autoLoadEnabled,
      submitting: submitting,
    );

    if (_mobile) {
      return Column(
        children: [
          Expanded(child: body),
          if (selectionMode)
            CollectionBatchBottomBar(
              enabled: selectedCount > 0 && !submitting,
              submitting: submitting,
              addToCollectionLabel: AppLocalizations.of(
                context,
              ).clipAddToCollection,
              onAddToCollection: _batchAddToCollection,
              deleteLabel: AppLocalizations.of(context).commonDelete,
              onDelete: _batchDelete,
            ),
        ],
      );
    }
    return AppPageRefreshScope(onRefresh: _refresh, child: body);
  }

  Widget _buildFilterableBody({
    required BuildContext context,
    required PagedViewSnapshot<MediaClipDto> clipsView,
    required AsyncValue<List<ClipCollectionDto>> collectionsAsync,
    required bool autoLoadEnabled,
    required bool submitting,
  }) {
    final slivers = <Widget>[
      AppPinnedSliverSection(
        headerKey: _listHeaderKey,
        before: <Widget>[
          SliverToBoxAdapter(
            child: _buildCollectionsSection(context, collectionsAsync),
          ),
        ],
        header: selectionMode
            ? _buildSelectionHeader(
                context,
                clipsView.items,
                submitting: submitting,
              )
            : _buildClipsHeader(context, clipsView.items),
        headerBottomSpacing: _mobile
            ? context.appSpacing.md
            : context.appSpacing.lg,
        after: <Widget>[
          _buildClipsSliver(context, clipsView),
          PagedLoadMoreFooterSliver(
            hiddenSpacing: PagedFooterSpacing.lg,
            watchFooter: (ref) => ref.watch(
              clipsOverviewProvider.select(
                (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
              ),
            ),
            onLoadMore: (ref) =>
                ref.read(clipsOverviewProvider.notifier).loadMore(),
          ),
        ],
      ),
    ];

    return AppFilterResultLoadingOverlay(
      surfaceColor: _mobile ? context.appColors.surfaceCard : null,
      protectedHeaderKey: _listHeaderKey,
      scrollController: _scrollController,
      isLoading: clipsView.filterUpdate.isLoading,
      hasPreviousItems: clipsView.items.isNotEmpty,
      child: AppPagedLoadMoreScope(
        enabled: autoLoadEnabled,
        canLoadMore: () =>
            ref.read(clipsOverviewProvider).value?.paged.canAutoLoadMore ??
            false,
        onLoadMore: () => ref.read(clipsOverviewProvider.notifier).loadMore(),
        child: _mobile
            ? AppAdaptiveRefreshScrollView(
                controller: _scrollController,
                onRefresh: _refresh,
                slivers: slivers,
              )
            : CustomScrollView(controller: _scrollController, slivers: slivers),
      ),
    );
  }

  Widget _buildCollectionsSection(
    BuildContext context,
    AsyncValue<List<ClipCollectionDto>> collectionsAsync,
  ) {
    final l10n = AppLocalizations.of(context);
    final hasCollections = collectionsAsync.value?.isNotEmpty == true;
    return CollectionOverviewRail<ClipCollectionDto>(
      mobile: _mobile,
      title: l10n.clipCollectionsTitle,
      collections: collectionsAsync,
      placeholders: clipCollectionPlaceholders(count: 4),
      errorFallback: l10n.clipCollectionsLoadFailedFallback,
      emptyMessage: l10n.clipCollectionsEmptyHint,
      onRetry: ref.read(clipCollectionsOverviewProvider.notifier).refresh,
      headerActions: <Widget>[
        AppTextButton(
          label: l10n.clipCollectionCreate,
          size: AppTextButtonSize.small,
          onPressed: _createCollection,
        ),
        if (hasCollections) ...[
          SizedBox(width: context.appSpacing.xs),
          AppTextButton(
            label: l10n.clipCollectionViewAll,
            size: AppTextButtonSize.small,
            onPressed: _viewAllCollections,
          ),
        ],
      ],
      cardBuilder: (context, collection) => CollectionCard(
        title: collection.name,
        count: collection.clipCount,
        countIcon: Icons.video_library_rounded,
        coverUrl: collection.coverImage?.origin,
        placeholderIcon: Icons.video_library_outlined,
        onTap: () => context.push(
          AppPaths.clipCollectionDetail(collection.id, mobile: _mobile),
        ),
      ),
    );
  }

  Widget _buildClipsHeader(BuildContext context, List<MediaClipDto> clips) {
    final l10n = AppLocalizations.of(context);
    final hasClips = clips.isNotEmpty;
    final headerView = ref.watch(
      clipsOverviewProvider.select(
        (asyncState) => (
          filter: asyncState.value?.filter ?? initialClipsFilter,
          total: asyncState.value?.paged.total ?? 0,
          filterUpdate:
              asyncState.value?.paged.filterUpdate ??
              const FilterUpdateState.idle(),
        ),
      ),
    );
    final filter = headerView.filter;
    final currentSort = filter.sort;
    final sortLabel = currentSort == ClipsOverview.defaultSort
        ? l10n.clipSortLatest
        : l10n.clipSortEarliest;
    final retryFilter = ref.read(clipsOverviewProvider.notifier).retryFilter;

    if (_mobile) {
      return AppMobileListHeader(
        leading: AppMobileHeaderText(
          title: l10n.clipCollectionAllClipsTitle,
          countLabel: l10n.clipListTotalCount(headerView.total),
        ),
        actions: <Widget>[
          AppGlassFilterIconButton(
            summary: filter.collectionMembership.label(l10n),
            isActive: filter.collectionMembership.isFiltered,
            onPressed: () => _showMobileClipFilterDrawer(
              context,
              current: filter,
              onChanged: _applyFilter,
            ),
          ),
          AppGlassIconButton(
            tooltip: sortLabel,
            icon: Icons.swap_vert_rounded,
            onPressed: () => _applyFilter((
              sort: currentSort == ClipsOverview.defaultSort
                  ? 'created_at:asc'
                  : ClipsOverview.defaultSort,
              collectionMembership: filter.collectionMembership,
            )),
          ),
          if (hasClips)
            AppGlassIconButton(
              tooltip: l10n.clipEnterSelection,
              icon: Icons.check_circle_outline,
              onPressed: enterSelection,
            ),
        ],
        filterUpdate: headerView.filterUpdate,
        hasPreviousFilterItems: hasClips,
        onRetryFilter: retryFilter,
      );
    }

    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.appSpacing.sm,
        children: [
          AppGlassSegmentedStrip<CollectionMembershipFilter>(
            items: <AppSegmentedItem<CollectionMembershipFilter>>[
              for (final membership in CollectionMembershipFilter.values)
                AppSegmentedItem(
                  value: membership,
                  label: membership.label(l10n),
                ),
            ],
            selected: filter.collectionMembership,
            onChanged: (next) =>
                _applyFilter((sort: filter.sort, collectionMembership: next)),
          ),
          if (filter.collectionMembership.isFiltered)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: () => _applyFilter((
                sort: filter.sort,
                collectionMembership: CollectionMembershipFilter.all,
              )),
            ),
        ],
      ),
      trailingMeta: AppGlassHeaderMetaText(
        label: l10n.clipListTotalCount(headerView.total),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          AppGlassPopover(
            width: AppGlassPopover.compactWidth,
            triggerBuilder: (context, toggle) => AppGlassHeaderButton(
              icon: Icons.swap_vert_rounded,
              label: sortLabel,
              trailingIcon: Icons.expand_more_rounded,
              tooltip: l10n.baseSortTooltip,
              onTap: toggle,
            ),
            contentBuilder: (context, close) => AppFilterChoiceSection<String>(
              title: l10n.baseSortTitle,
              items: <AppSegmentedItem<String>>[
                AppSegmentedItem(
                  value: ClipsOverview.defaultSort,
                  label: l10n.clipSortLatest,
                ),
                AppSegmentedItem(
                  value: 'created_at:asc',
                  label: l10n.clipSortEarliest,
                ),
              ],
              selected: currentSort,
              onChanged: (nextSort) {
                _applyFilter((
                  sort: nextSort,
                  collectionMembership: filter.collectionMembership,
                ));
                close();
              },
            ),
          ),
          if (hasClips)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: enterSelection,
            ),
        ],
      ),
      filterUpdate: headerView.filterUpdate,
      hasPreviousFilterItems: hasClips,
      onRetryFilter: retryFilter,
    );
  }

  void _applyFilter(ClipsFilter next) {
    final current =
        ref.read(clipsOverviewProvider).value?.filter ?? initialClipsFilter;
    if (next == current) return;
    if (_scrollController.hasClients) {
      AppPinnedListHeader.scrollToStart(_listHeaderKey, _scrollController);
    }
    ref.read(clipsOverviewProvider.notifier).applyFilter(next);
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    List<MediaClipDto> clips, {
    required bool submitting,
  }) {
    final l10n = AppLocalizations.of(context);
    final clipIds = clips.map((clip) => clip.clipId);
    final enabled = selectedCount > 0 && !submitting;
    return CollectionSelectionHeader(
      mobile: _mobile,
      selectionLabel: l10n.clipSelectionCount(selectedCount),
      toggleAllLabel: isAllSelected(clipIds)
          ? l10n.clipDeselectAll
          : l10n.clipSelectAll,
      onToggleAll: () => toggleSelectAll(clipIds),
      onExitSelection: exitSelection,
      actions: _mobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                label: l10n.clipAddToCollection,
                icon: Icons.playlist_add_rounded,
                isLoading: submitting,
                onTap: enabled ? _batchAddToCollection : null,
              ),
              AppGlassSelectionAction(
                label: l10n.commonDelete,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                isLoading: submitting,
                onTap: enabled ? _batchDelete : null,
              ),
            ],
    );
  }

  Widget _buildClipsSliver(
    BuildContext context,
    PagedViewSnapshot<MediaClipDto> view,
  ) {
    final l10n = AppLocalizations.of(context);
    final isFiltered = ref.watch(
      clipsOverviewProvider.select(
        (s) => s.value?.filter.collectionMembership.isFiltered ?? false,
      ),
    );
    final clips = view.items;
    final isLoading = view.isInitialLoading;
    if (!isLoading && clips.isEmpty) {
      if (view.filterUpdate.hasFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      if (view.initialError case final error?) {
        return SliverToBoxAdapter(
          child: AppErrorState(
            title: l10n.errorClipLoadFailed,
            message: apiErrorMessage(
              error,
              fallback: l10n.errorClipLoadFailed,
              l10n: l10n,
            ),
            variant: AppStatePanelVariant.section,
            onRetry: () => ref.read(clipsOverviewProvider.notifier).refresh(),
          ),
        );
      }
      if (isFiltered) {
        return SliverToBoxAdapter(
          child: AppEmptyState(message: l10n.clipEmptyFiltered),
        );
      }
      return SliverToBoxAdapter(
        child: FeatureEmptyGuide(
          icon: Icons.content_cut_rounded,
          title: l10n.clipEmpty,
          description: l10n.clipEmptyGuideDescription,
          highlights: <String>[
            l10n.clipEmptyGuideStep1,
            l10n.clipEmptyGuideStep2,
            l10n.clipEmptyGuideStep3,
          ],
          actions: <Widget>[
            AppButton(
              label: l10n.featureGuideGoMoviesAction,
              variant: AppButtonVariant.primary,
              onPressed: () =>
                  context.go(_mobile ? mobileMoviesPath : desktopMoviesPath),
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

    final display = isLoading
        ? clipPlaceholders(count: _mobile ? 6 : 8)
        : clips;
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: AppAdaptiveCardSliver<MediaClipDto>(
        items: display,
        childAspectRatio: 16 / 9,
        itemBuilder: (context, clip, _) => ClipGridCard(
          key: ValueKey<int>(clip.clipId),
          clip: clip,
          onTap: selectionAwareTap(clip.clipId, () => _openClipActions(clip)),
          onPlay: _mobile ? null : () => _playClip(clip),
          onRename: _mobile ? null : () => _renameClip(clip),
          onDelete: _mobile ? null : () => _deleteClip(clip),
          onAddToCollection: _mobile ? null : () => _addToCollection(clip),
          onOpenMovie: _mobile ? null : _openMovieCallback(clip),
          selectionMode: selectionMode,
          isSelected: isSelected(clip.clipId),
          onSelectedChanged: selectionChangedHandler(clip.clipId),
          onLongPress: _mobile && !selectionMode
              ? selectionLongPressHandler(clip.clipId)
              : null,
        ),
      ),
    );
  }

  VoidCallback? _openMovieCallback(MediaClipDto clip) {
    final movieNumber = clip.movieNumber;
    if (movieNumber == null || movieNumber.isEmpty) return null;
    return () => context.push(
      AppPaths.movieDetail(movieNumber, mobile: _mobile),
      extra: _mobile ? null : desktopClipsPath,
    );
  }

  void _openClipActions(MediaClipDto clip) {
    showClipActions(
      context,
      clip: clip,
      onPlay: () => _playClip(clip),
      onAddToCollection: () => _addToCollection(clip),
      onRename: () => _renameClip(clip),
      onDelete: () => _deleteClip(clip),
      onOpenMovie: _openMovieCallback(clip),
      variant: _modalVariant,
    );
  }

  void _playClip(MediaClipDto clip) {
    launchClipPlayback(context, streamUrl: clip.streamUrl, title: clip.title);
  }

  Future<void> _renameClip(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final newTitle = await showRenameClipDialog(
      context,
      initialTitle: clip.title,
      presentation: _modalVariant,
    );
    if (!mounted || newTitle == null) return;
    try {
      final updated = await ref
          .read(clipsApiProvider)
          .updateClipTitle(clipId: clip.clipId, title: newTitle);
      ref.read(clipsOverviewProvider.notifier).replaceClip(updated);
      if (mounted) showToast(l10n.clipRenamed, tone: AppToastTone.success);
    } catch (error) {
      showToast(
        apiErrorMessage(error, fallback: l10n.clipRenameFailed, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _deleteClip(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final trimmedTitle = clip.title.trim();
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.clipDeleteTitle,
      message: trimmedTitle.isEmpty
          ? l10n.clipDeleteUnnamedMessage
          : l10n.clipDeleteMessage(trimmedTitle),
      danger: true,
      confirmLabel: l10n.commonDelete,
      dialogKey: _mobile ? const Key('mobile-clip-delete-drawer') : null,
      onConfirm: () =>
          ref.read(clipsApiProvider).deleteClip(clipId: clip.clipId),
      failureFallback: l10n.clipDeleteFailed,
    );
    if (!mounted || !confirmed) return;
    ref.read(clipMutationEventsProvider.notifier).reportDeleted(clip.clipId);
    showToast(l10n.clipDeleted, tone: AppToastTone.success);
  }

  Future<void> _addToCollection(MediaClipDto clip) async {
    await showAddToClipCollectionDialog(
      context,
      clipId: clip.clipId,
      presentation: _modalVariant,
    );
    if (!mounted) return;
    ref
        .read(clipMutationEventsProvider.notifier)
        .reportCollectionMembershipChanged(clipId: clip.clipId);
  }

  Future<void> _createCollection() async {
    final created = await showClipCollectionEditor(
      context,
      presentation: _mobile
          ? CollectionEditorPresentation.drawer
          : CollectionEditorPresentation.dialog,
    );
    if (!mounted || created == null) return;
    ref
        .read(clipCollectionsOverviewProvider.notifier)
        .insertCollection(created);
    showToast(
      AppLocalizations.of(context).clipCollectionCreated,
      tone: AppToastTone.success,
    );
  }

  Future<void> _viewAllCollections() async {
    if (_mobile) {
      context.push(AppPaths.clipCollections(mobile: true));
      return;
    }
    await context.push<void>(AppPaths.clipCollections());
    if (mounted) {
      await ref.read(clipCollectionsOverviewProvider.notifier).refresh();
    }
  }

  List<int> _selectedClipIds() =>
      selectionOrderedIds.where(isSelected).toList();

  Future<void> _batchAddToCollection() async {
    final ids = _selectedClipIds();
    if (ids.isEmpty) return;
    final target = await showPickClipCollectionDialog(
      context,
      presentation: _modalVariant,
    );
    if (!mounted || target == null) return;
    await submitCollectionBatch(
      context: context,
      ref: ref,
      operation: BatchOperationType.clipCollectionAdd,
      targetCollectionId: target.id,
      ids: ids,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedClipIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.clipDeleteTitle,
      message: l10n.clipBatchDeleteMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      failureFallback: l10n.clipDeleteFailed,
      operation: BatchOperationType.clipDelete,
      onSubmitted: exitSelection,
    );
  }
}

/// 弹出移动端切片筛选底部抽屉，支持按合集归属筛选与重置。
Future<void> _showMobileClipFilterDrawer(
  BuildContext context, {
  required ClipsFilter current,
  required ValueChanged<ClipsFilter> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    maxHeightFactor: 0.55,
    builder: (sheetContext) => AppMobileFilterDrawer<ClipsFilter>(
      current: current,
      initial: (
        sort: current.sort,
        collectionMembership: CollectionMembershipFilter.all,
      ),
      isDefault: (value) => !value.collectionMembership.isFiltered,
      onChanged: onChanged,
      contentBuilder: (context, local, onApply) {
        final l10n = AppLocalizations.of(context);
        return AppFilterOptionSection<CollectionMembershipFilter>(
          title: l10n.collectionFilterSectionTitle,
          options: CollectionMembershipFilter.values,
          selectedValue: local.collectionMembership,
          labelBuilder: (value) => value.label(l10n),
          onSelected: (next) =>
              onApply((sort: local.sort, collectionMembership: next)),
        );
      },
    ),
  );
}
