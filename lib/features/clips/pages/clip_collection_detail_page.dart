import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collection_detail_provider.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/widgets/add_clips_to_collection_dialog.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/features/clips/widgets/clip_placeholders.dart';
import 'package:sakuramedia/features/player/providers/collection_playback_handoff.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ClipCollectionDetailContent extends ConsumerStatefulWidget {
  const ClipCollectionDetailContent({
    super.key,
    required this.collectionId,
    required this.mobile,
  });

  final int collectionId;
  final bool mobile;

  @override
  ConsumerState<ClipCollectionDetailContent> createState() =>
      _ClipCollectionDetailContentState();
}

class _ClipCollectionDetailContentState
    extends ConsumerState<ClipCollectionDetailContent>
    with MultiSelectStateMixin<ClipCollectionDetailContent, int> {
  static const List<BatchOperationType> _batchTypes = <BatchOperationType>[
    BatchOperationType.clipCollectionAdd,
    BatchOperationType.clipCollectionRemove,
    BatchOperationType.clipDelete,
  ];

  AsyncNotifierProvider<ClipCollectionDetail, ClipCollectionDetailState>
  get _providerRef => clipCollectionDetailProvider(widget.collectionId);

  ClipMutationEvents get _mutationBroadcaster =>
      ref.read(clipMutationEventsProvider.notifier);

  bool get _isMobile => widget.mobile;
  AppAdaptiveModalVariant get _modalVariant => _isMobile
      ? AppAdaptiveModalVariant.drawer
      : AppAdaptiveModalVariant.dialog;

  @override
  List<int> get selectionOrderedIds =>
      ref.read(_providerRef).value?.clips.map((c) => c.clipId).toList() ??
      const <int>[];

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_providerRef);
    final state = async.value;
    if (_isMobile) {
      syncMobileSubpageTitle(context, state?.collection.name);
    }

    final Widget content;
    if (state == null && async.hasError && !async.isLoading) {
      final l10n = AppLocalizations.of(context);
      content = AppErrorState(
        title: l10n.clipCollectionDetailLoadFailed,
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.clipCollectionDetailLoadFailed,
          l10n: l10n,
        ),
        onRetry: ref.read(_providerRef.notifier).refresh,
      );
    } else {
      final isLoading = state == null;
      final displayState = state ?? clipCollectionDetailPlaceholder();
      final description = displayState.collection.description.trim();
      final submitting = selectionMode
          ? watchBatchOperationSubmitting(ref, _batchTypes)
          : false;
      content = AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isMobile) ...[
              _buildTitleBlock(context, displayState),
              if (!selectionMode && description.isNotEmpty) ...[
                SizedBox(height: context.appSpacing.xs),
                Text(description, style: context.appText.bodySoft),
              ],
              SizedBox(height: context.appSpacing.md),
            ] else if (!selectionMode && description.isNotEmpty) ...[
              Text(
                description,
                style: context.appText.bodySoft,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: context.appSpacing.sm),
            ],
            if (selectionMode)
              _buildSelectionHeader(
                context,
                displayState,
                submitting: submitting,
              )
            else
              _buildListHeader(context, displayState),
            SizedBox(height: context.appSpacing.md),
            Expanded(child: _buildClips(context, displayState)),
            if (_isMobile && selectionMode)
              CollectionBatchBottomBar(
                enabled: selectedCount > 0 && !submitting,
                submitting: submitting,
                addToCollectionLabel: AppLocalizations.of(
                  context,
                ).clipCollectionAddToCollection,
                onAddToCollection: _batchAddToOtherCollection,
                removeLabel: AppLocalizations.of(context).clipCollectionRemove,
                onRemove: _batchRemove,
                deleteLabel: AppLocalizations.of(context).commonDelete,
                onDelete: _batchDelete,
              ),
          ],
        ),
      );
    }

    if (_isMobile) return content;
    return AppPageRefreshScope(
      onRefresh: ref.read(_providerRef.notifier).refresh,
      child: content,
    );
  }

  Widget _buildTitleBlock(
    BuildContext context,
    ClipCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  state.collection.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.title,
                ),
              ),
              if (!selectionMode) ...[
                SizedBox(width: context.appSpacing.xs),
                AppIconButton(
                  tooltip: l10n.clipCollectionEdit,
                  onPressed: _editCollection,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: context.appComponentTokens.iconSizeSm,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!selectionMode)
          Skeleton.shade(
            child: AppButton(
              label: l10n.clipCollectionPlayAll,
              variant: AppButtonVariant.primary,
              onPressed: state.clips.isNotEmpty ? () => _playFrom(0) : null,
            ),
          ),
      ],
    );
  }

  Widget _buildListHeader(
    BuildContext context,
    ClipCollectionDetailState state,
  ) {
    final hasClips = state.clips.isNotEmpty;
    final l10n = AppLocalizations.of(context);
    if (!_isMobile) {
      return AppGlassListHeader(
        leading: Text(
          l10n.clipCollectionAllClipsTitle,
          style: context.appText.title,
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              icon: Icons.playlist_add_rounded,
              label: l10n.clipCollectionAddClips,
              onTap: _addClips,
            ),
            if (hasClips)
              AppGlassHeaderButton(
                icon: Icons.check_circle_outline,
                label: l10n.baseSelect,
                onTap: enterSelection,
              ),
          ],
        ),
      );
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        title: l10n.clipCollectionAllClipsTitle,
        countLabel: l10n.clipListTotalCount(state.clips.length),
      ),
      actions: <Widget>[
        if (hasClips)
          AppGlassIconButton(
            tooltip: l10n.clipCollectionPlayAll,
            icon: Icons.play_arrow_rounded,
            onPressed: () => _playFrom(0),
          ),
        AppGlassIconButton(
          tooltip: l10n.clipCollectionAdd,
          icon: Icons.playlist_add_rounded,
          onPressed: _addClips,
        ),
        AppGlassIconButton(
          tooltip: l10n.clipCollectionEdit,
          onPressed: _editCollection,
          icon: Icons.edit_outlined,
        ),
        if (hasClips)
          AppGlassIconButton(
            tooltip: l10n.baseSelect,
            icon: Icons.check_circle_outline,
            onPressed: enterSelection,
          ),
      ],
    );
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    ClipCollectionDetailState state, {
    required bool submitting,
  }) {
    final clipIds = state.clips.map((clip) => clip.clipId);
    final enabled = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return CollectionSelectionHeader(
      mobile: _isMobile,
      selectionLabel: l10n.clipCollectionSelectedCount(selectedCount),
      toggleAllLabel: isAllSelected(clipIds)
          ? l10n.clipCollectionDeselectAll
          : l10n.clipCollectionSelectAll,
      onToggleAll: () => toggleSelectAll(clipIds),
      onExitSelection: exitSelection,
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                label: l10n.clipCollectionAddToCollection,
                icon: Icons.playlist_add_rounded,
                isLoading: submitting,
                onTap: enabled ? _batchAddToOtherCollection : null,
              ),
              AppGlassSelectionAction(
                label: l10n.clipCollectionRemoveFromCollection,
                icon: Icons.playlist_remove_rounded,
                isLoading: submitting,
                onTap: enabled ? _batchRemove : null,
              ),
              AppGlassSelectionAction(
                label: l10n.clipCollectionDeleteClips,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                isLoading: submitting,
                onTap: enabled ? _batchDelete : null,
              ),
            ],
    );
  }

  Widget _buildClips(BuildContext context, ClipCollectionDetailState state) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    if (_isMobile) {
      final clips = state.clips;
      return AppAdaptiveRefreshScrollView(
        onRefresh: ref.read(_providerRef.notifier).refresh,
        slivers: <Widget>[
          if (clips.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState(message: l10n.clipCollectionNoClipsMobile),
            )
          else
            SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = resolveAppCardGridColumnCount(
                  context,
                  width: constraints.crossAxisExtent,
                  spacing: spacing.md,
                  orientation: AppCardGridOrientation.landscape,
                );
                return SliverPadding(
                  padding: EdgeInsets.only(bottom: spacing.lg),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: spacing.md,
                      crossAxisSpacing: spacing.md,
                      childAspectRatio: 16 / 9,
                    ),
                    itemCount: clips.length,
                    itemBuilder: (context, index) =>
                        _buildMobileClipCard(clips[index]),
                  ),
                );
              },
            ),
        ],
      );
    }
    if (state.clips.isEmpty) {
      return AppEmptyState(message: l10n.clipCollectionNoClipsDesktop);
    }
    final clips = state.clips;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = resolveAppCardGridColumnCount(
          context,
          width: constraints.maxWidth,
          spacing: spacing.md,
          orientation: AppCardGridOrientation.landscape,
        );
        return GridView.builder(
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing.md,
            crossAxisSpacing: spacing.md,
            childAspectRatio: 16 / 9,
          ),
          itemCount: clips.length,
          itemBuilder: (context, index) {
            final clip = clips[index];
            final openMovie = _openMovieCallback(clip);
            return CollectionMemberCard(
              key: ValueKey<int>(clip.clipId),
              coverUrl: clip.coverImage?.origin,
              title: clip.displayNumber(l10n),
              subtitle: formatMediaTimecode(clip.durationSeconds),
              onTap: selectionAwareTap(clip.clipId, () => _playSingle(clip)),
              selectionMode: selectionMode,
              isSelected: isSelected(clip.clipId),
              actions: [
                CollectionMemberAction(
                  icon: Icons.play_arrow_rounded,
                  tooltip: l10n.widgetCollectionMemberPlay,
                  menuLabel: l10n.widgetCollectionMemberPlay,
                  primary: true,
                  onTap: () => _playSingle(clip),
                ),
                if (openMovie != null)
                  CollectionMemberAction(
                    icon: Icons.movie_outlined,
                    tooltip: l10n.clipCollectionMovieSource,
                    menuLabel: l10n.clipCollectionMovieSource,
                    onTap: openMovie,
                  ),
                CollectionMemberAction(
                  icon: Icons.playlist_add_rounded,
                  tooltip: l10n.widgetCollectionMemberAddToCollection,
                  menuLabel: l10n.widgetCollectionMemberAddToCollection,
                  onTap: () => _addToOtherCollection(clip),
                ),
                CollectionMemberAction(
                  icon: Icons.playlist_remove_rounded,
                  tooltip: l10n.widgetCollectionMemberRemoveFromCollection,
                  menuLabel: l10n.widgetCollectionMemberRemoveFromCollection,
                  showMenuDividerBefore: true,
                  onTap: () => _removeClip(clip),
                ),
                CollectionMemberAction(
                  icon: Icons.delete_outline_rounded,
                  tooltip: l10n.clipCollectionDeleteClips,
                  menuLabel: l10n.clipCollectionDeleteClips,
                  destructive: true,
                  onTap: () => _deleteClip(clip),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildMobileClipCard(MediaClipDto clip) {
    return ClipGridCard(
      key: ValueKey<int>(clip.clipId),
      clip: clip,
      selectionMode: selectionMode,
      isSelected: isSelected(clip.clipId),
      onSelectedChanged: selectionChangedHandler(clip.clipId),
      onTap: selectionAwareTap(clip.clipId, () => _playSingle(clip)),
      onLongPress: selectionMode ? null : () => _openMemberActions(clip),
    );
  }

  void _playSingle(MediaClipDto clip) {
    launchClipPlayback(context, streamUrl: clip.streamUrl, title: clip.title);
  }

  void _openMemberActions(MediaClipDto clip) {
    showClipActions(
      context,
      clip: clip,
      onPlay: () => _playSingle(clip),
      onOpenMovie: _openMovieCallback(clip),
      onAddToCollection: () => _addToOtherCollection(clip),
      onEnterSelection: () {
        enterSelection();
        handleSelectTap(clip.clipId);
      },
      onRemoveFromCollection: () => _removeClip(clip),
      onDelete: () => _deleteClip(clip),
      variant: AppAdaptiveModalVariant.drawer,
    );
  }

  VoidCallback? _openMovieCallback(MediaClipDto clip) {
    final movieNumber = clip.movieNumber;
    if (movieNumber == null || movieNumber.isEmpty) return null;
    return () =>
        context.push(AppPaths.movieDetail(movieNumber, mobile: _isMobile));
  }

  void _playFrom(int index) {
    final state = ref.read(_providerRef).value;
    if (state == null) return;
    ref
        .read(collectionPlaybackHandoffProvider)
        .offerClips(collectionId: widget.collectionId, clips: state.clips);
    context.push(
      AppPaths.clipCollectionPlay(
        collectionId: widget.collectionId,
        startIndex: index,
        mobile: _isMobile,
      ),
    );
  }

  Future<void> _removeClip(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final error = await ref.read(_providerRef.notifier).removeClip(clip.clipId);
    if (!mounted) return;
    if (error == null) {
      _mutationBroadcaster.reportCollectionMembershipChanged(
        clipId: clip.clipId,
        collectionId: widget.collectionId,
      );
    }
    showToast(
      error ?? l10n.clipCollectionRemovedToast,
      tone: error == null ? AppToastTone.success : AppToastTone.error,
    );
  }

  Future<void> _deleteClip(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(_providerRef.notifier);
    final confirmed = await _confirm(
      title: l10n.clipCollectionDeleteClips,
      message: l10n.clipCollectionDeleteClipMessage(
        '“${clip.displayTitle(l10n)}”',
      ),
      confirmLabel: l10n.commonDelete,
      onConfirm: () => notifier.deleteClip(clip.clipId),
    );
    if (!mounted || !confirmed) return;
    _mutationBroadcaster.reportDeleted(clip.clipId);
    showToast(l10n.clipCollectionClipDeletedToast, tone: AppToastTone.success);
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    Future<void> Function()? onConfirm,
  }) {
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      danger: true,
      confirmLabel: confirmLabel,
      onConfirm: onConfirm,
      failureFallback: AppLocalizations.of(context).clipCollectionDeleteFailed,
    );
  }

  Future<void> _addToOtherCollection(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final target = await showPickClipCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) return;
    await runCollectionMutationWithToast(
      context: context,
      action: () => ref
          .read(clipCollectionsApiProvider)
          .addClipToCollection(collectionId: target.id, clipId: clip.clipId),
      successMessage: l10n.clipCollectionAddedToToast(target.name),
      errorFallback: l10n.clipCollectionAddFailedRetry,
      onSuccess: () => _mutationBroadcaster.reportCollectionMembershipChanged(
        clipId: clip.clipId,
        collectionId: target.id,
      ),
    );
  }

  Future<void> _editCollection() async {
    final l10n = AppLocalizations.of(context);
    final collection = ref.read(_providerRef).value?.collection;
    if (collection == null) return;
    final updated = await showClipCollectionEditor(
      context,
      collection: collection,
    );
    if (!mounted || updated == null) return;
    ref.read(_providerRef.notifier).applyCollectionMeta(updated);
    _mutationBroadcaster.reportCollectionMembershipChanged(
      collectionId: widget.collectionId,
    );
    showToast(l10n.commonSaved, tone: AppToastTone.success);
  }

  Future<void> _addClips() async {
    final currentClips =
        ref.read(_providerRef).value?.clips ?? const <MediaClipDto>[];
    await showAddClipsToCollectionDialog(
      context,
      collectionId: widget.collectionId,
      memberClipIds: currentClips.map((clip) => clip.clipId).toSet(),
    );
    if (!mounted) return;
    await ref.read(_providerRef.notifier).refresh();
    if (!mounted) return;
    _mutationBroadcaster.reportCollectionMembershipChanged(
      collectionId: widget.collectionId,
    );
  }

  List<int> _selectedClipIds() =>
      selectionOrderedIds.where(isSelected).toList();

  Future<void> _batchAddToOtherCollection() async {
    final ids = _selectedClipIds();
    if (ids.isEmpty) return;
    final target = await showPickClipCollectionDialog(
      context,
      presentation: _modalVariant,
      excludedCollectionId: widget.collectionId,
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

  Future<void> _batchRemove() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedClipIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.clipCollectionRemoveFromCollection,
      message: l10n.clipCollectionBatchRemoveMessage(ids.length),
      confirmLabel: l10n.clipCollectionRemove,
      failureFallback: l10n.clipCollectionDeleteFailed,
      operation: BatchOperationType.clipCollectionRemove,
      targetCollectionId: widget.collectionId,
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
      title: l10n.clipCollectionDeleteClips,
      message: l10n.clipCollectionBatchDeleteMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      failureFallback: l10n.clipCollectionDeleteFailed,
      operation: BatchOperationType.clipDelete,
      onSubmitted: exitSelection,
    );
  }
}
