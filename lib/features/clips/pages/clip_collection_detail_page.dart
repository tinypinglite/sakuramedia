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
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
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
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 切片合集详情双端共享页：平台差异收敛在单一 [mobile] 参数。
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
  String get _keyPrefix =>
      _isMobile ? 'mobile-clip-collection' : 'clip-collection';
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
      _reportTitleToShell(state?.collection.name);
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
        retryKey: const Key('clip-collection-detail-error-retry'),
        onRetry: ref.read(_providerRef.notifier).refresh,
      );
    } else {
      final isLoading = state == null;
      final displayState = state ?? clipCollectionDetailPlaceholder();
      final submitting = selectionMode
          ? watchBatchOperationSubmitting(ref, _batchTypes)
          : false;
      content = AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          key: Key('$_keyPrefix-detail-page-body'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isMobile) ...[
              _buildTitleBlock(context, displayState),
              SizedBox(height: context.appSpacing.md),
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
              _buildBatchBar(context, submitting: submitting),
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
                  key: Key('$_keyPrefix-rename-button'),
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
              key: const Key('clip-collection-play-all-button'),
              label: l10n.clipCollectionPlayAll,
              variant: AppButtonVariant.primary,
              onPressed: state.clips.isNotEmpty ? () => _playFrom(0) : null,
            ),
          ),
      ],
    );
  }

  void _reportTitleToShell(String? rawName) {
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
              key: Key('$_keyPrefix-add-clips-button'),
              icon: Icons.playlist_add_rounded,
              label: l10n.clipCollectionAddClips,
              onTap: _addClips,
            ),
            if (hasClips)
              AppGlassHeaderButton(
                key: Key('$_keyPrefix-enter-selection-button'),
                icon: Icons.check_circle_outline,
                label: l10n.baseSelect,
                onTap: enterSelection,
              ),
          ],
        ),
      );
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(title: l10n.clipCollectionAllClipsTitle),
      actions: <Widget>[
        if (hasClips)
          AppGlassIconButton(
            key: Key('$_keyPrefix-play-all-button'),
            tooltip: l10n.clipCollectionPlayAll,
            icon: Icons.play_arrow_rounded,
            onPressed: () => _playFrom(0),
          ),
        AppGlassIconButton(
          key: Key('$_keyPrefix-add-clips-button'),
          tooltip: l10n.clipCollectionAdd,
          icon: Icons.playlist_add_rounded,
          onPressed: _addClips,
        ),
        AppGlassIconButton(
          key: Key('$_keyPrefix-rename-button'),
          tooltip: l10n.clipCollectionEdit,
          onPressed: _editCollection,
          icon: Icons.edit_outlined,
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
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                key: Key('$_keyPrefix-batch-remove-button'),
                label: l10n.clipCollectionRemoveFromCollection,
                icon: Icons.playlist_remove_rounded,
                isLoading: submitting,
                onTap: enabled ? _batchRemove : null,
              ),
              AppGlassSelectionAction(
                key: Key('$_keyPrefix-batch-delete-button'),
                label: l10n.clipCollectionDeleteClips,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                isLoading: submitting,
                onTap: enabled ? _batchDelete : null,
              ),
            ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(BuildContext context, {required bool submitting}) {
    final enabled = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      key: Key('$_keyPrefix-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('$_keyPrefix-batch-add-collection-button'),
          label: l10n.clipCollectionAddToCollection,
          variant: AppButtonVariant.secondary,
          isLoading: submitting,
          onPressed: enabled ? _batchAddToOtherCollection : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.clipCollectionRemove,
          variant: AppButtonVariant.secondary,
          isLoading: submitting,
          onPressed: enabled ? _batchRemove : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          isLoading: submitting,
          onPressed: enabled ? _batchDelete : null,
        ),
      ],
    );
  }

  Widget _buildClips(BuildContext context, ClipCollectionDetailState state) {
    final l10n = AppLocalizations.of(context);
    if (state.clips.isEmpty) {
      return AppEmptyState(
        message: _isMobile
            ? l10n.clipCollectionNoClipsMobile
            : l10n.clipCollectionNoClipsDesktop,
      );
    }
    final clips = state.clips;
    final spacing = context.appSpacing;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = resolveAppCardGridColumnCount(
          context,
          width: constraints.maxWidth,
          spacing: spacing.md,
          orientation: AppCardGridOrientation.landscape,
        );
        return GridView.builder(
          key: Key('$_keyPrefix-detail-grid'),
          padding: _isMobile
              ? EdgeInsets.only(
                  bottom: spacing.lg + MediaQuery.paddingOf(context).bottom,
                )
              : EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing.md,
            crossAxisSpacing: spacing.md,
            childAspectRatio: 16 / 9,
          ),
          itemCount: clips.length,
          itemBuilder: (context, index) {
            final clip = clips[index];
            if (_isMobile) {
              return ClipGridCard(
                key: ValueKey<int>(clip.clipId),
                clip: clip,
                tapKey: Key('clip-cover-card-${clip.clipId}'),
                selectionMode: selectionMode,
                isSelected: isSelected(clip.clipId),
                onSelectedChanged: selectionChangedHandler(clip.clipId),
                onTap: selectionAwareTap(
                  clip.clipId,
                  () => _openMemberActions(clip),
                ),
                onLongPress: selectionMode
                    ? null
                    : selectionLongPressHandler(clip.clipId),
              );
            }
            final openMovie = _openMovieCallback(clip);
            return CollectionMemberCard(
              key: ValueKey<int>(clip.clipId),
              coverUrl: clip.coverImage?.origin,
              title: clip.displayNumber(l10n),
              subtitle: formatMediaTimecode(clip.durationSeconds),
              onTap: selectionAwareTap(
                clip.clipId,
                () => _openMemberActions(clip),
              ),
              selectionMode: selectionMode,
              isSelected: isSelected(clip.clipId),
              actions: [
                CollectionMemberAction(
                  icon: Icons.play_arrow_rounded,
                  tooltip: l10n.widgetCollectionMemberPlay,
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

  void _playSingle(MediaClipDto clip) {
    launchClipPlayback(context, streamUrl: clip.streamUrl, title: clip.title);
  }

  void _openMemberActions(MediaClipDto clip) {
    showClipActions(
      context,
      clip: clip,
      onPlay: () => _playSingle(clip),
      onOpenMovie: _openMovieCallback(clip),
      onRemoveFromCollection: () => _removeClip(clip),
      onDelete: () => _deleteClip(clip),
      variant: _modalVariant,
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
      confirmKey: Key('$_keyPrefix-delete-confirm-button'),
      drawerKey: Key('$_keyPrefix-delete-drawer'),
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
    required Key confirmKey,
    Key? drawerKey,
    Future<void> Function()? onConfirm,
  }) {
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      danger: true,
      confirmLabel: confirmLabel,
      dialogKey: _isMobile ? drawerKey : null,
      confirmKey: confirmKey,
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
    try {
      await ref
          .read(clipCollectionsApiProvider)
          .addClipToCollection(collectionId: target.id, clipId: clip.clipId);
      if (!mounted) return;
      _mutationBroadcaster.reportCollectionMembershipChanged(
        clipId: clip.clipId,
        collectionId: target.id,
      );
      showToast(
        l10n.clipCollectionAddedToToast(target.name),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.clipCollectionAddFailedRetry,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _editCollection() async {
    final l10n = AppLocalizations.of(context);
    final collection = ref.read(_providerRef).value?.collection;
    if (collection == null) return;
    final updated = await showEditClipCollectionDialog(
      context,
      collection: collection,
      presentation: _isMobile
          ? CollectionEditorPresentation.drawer
          : CollectionEditorPresentation.dialog,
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
    final ids = _selectedClipIds();
    if (ids.isEmpty) return;
    final target = await showPickClipCollectionDialog(
      context,
      presentation: AppAdaptiveModalVariant.drawer,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) return;
    await _submitBatch(
      operation: BatchOperationType.clipCollectionAdd,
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
    final ids = _selectedClipIds();
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: title,
      message: messageBuilder(ids.length),
      confirmLabel: _isMobile ? mobileConfirmLabel : l10n.clipCollectionConfirm,
      confirmKey: _isMobile
          ? Key('$_keyPrefix-batch-$opKey-confirm-button')
          : Key('$_keyPrefix-batch-confirm-button'),
      drawerKey: Key('$_keyPrefix-batch-$opKey-drawer'),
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
      title: l10n.clipCollectionRemoveFromCollection,
      messageBuilder: l10n.clipCollectionBatchRemoveMessage,
      mobileConfirmLabel: l10n.clipCollectionRemove,
      operation: BatchOperationType.clipCollectionRemove,
      targetCollectionId: widget.collectionId,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      opKey: 'delete',
      title: l10n.clipCollectionDeleteClips,
      messageBuilder: l10n.clipCollectionBatchDeleteMessage,
      mobileConfirmLabel: l10n.commonDelete,
      operation: BatchOperationType.clipDelete,
    );
  }
}
