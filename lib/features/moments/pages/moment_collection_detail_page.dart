import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/providers/moment_collection_detail_provider.dart';
import 'package:sakuramedia/features/moments/providers/moment_collections_overview_provider.dart';
import 'package:sakuramedia/features/moments/widgets/add_moments_to_collection_dialog.dart';
import 'package:sakuramedia/features/moments/widgets/moment_collection_dialogs.dart';
import 'package:sakuramedia/features/moments/widgets/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/widgets/moment_preview_flow.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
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
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum _MomentDetailMobileAction {
  preview,
  play,
  openMovie,
  addToCollection,
  select,
  remove,
  delete,
}

const List<BatchOperationType> _detailBatchOperations = <BatchOperationType>[
  BatchOperationType.momentCollectionAdd,
  BatchOperationType.momentCollectionRemove,
  BatchOperationType.mediaPointDelete,
];

class MomentCollectionDetailContent extends ConsumerStatefulWidget {
  const MomentCollectionDetailContent({
    super.key,
    required this.collectionId,
    required this.isMobile,
  });

  final int collectionId;
  final bool isMobile;

  @override
  ConsumerState<MomentCollectionDetailContent> createState() =>
      _MomentCollectionDetailContentState();
}

class _MomentCollectionDetailContentState
    extends ConsumerState<MomentCollectionDetailContent>
    with MultiSelectStateMixin<MomentCollectionDetailContent, int> {
  bool get _isMobile => widget.isMobile;

  String get _fallbackPath => _isMobile
      ? '$mobileMomentCollectionsPath/${widget.collectionId}'
      : '$desktopMomentCollectionsPath/${widget.collectionId}';

  @override
  List<int> get selectionOrderedIds =>
      ref.read(_providerRef).value?.points.map((p) => p.pointId).toList() ??
      const <int>[];

  AsyncNotifierProvider<MomentCollectionDetail, MomentCollectionDetailState>
  get _providerRef => momentCollectionDetailProvider(widget.collectionId);

  MomentCollectionMutationEvents get _mutationBroadcaster =>
      ref.read(momentCollectionMutationEventsProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_providerRef);
    final state = async.value;
    if (_isMobile) {
      syncMobileSubpageTitle(context, state?.collection.name);
    }

    final Widget content;
    if (async.hasError && state == null) {
      final l10n = AppLocalizations.of(context);
      content = AppErrorState(
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.momentErrorCollectionDetailLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => ref.read(_providerRef.notifier).refresh(),
      );
    } else {
      final isLoading = state == null;
      final displayState = state ?? momentCollectionDetailPlaceholder();
      final description = displayState.collection.description.trim();
      final submitting = selectionMode
          ? watchBatchOperationSubmitting(ref, _detailBatchOperations)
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
            Expanded(child: _buildPoints(context, displayState)),
            if (_isMobile && selectionMode)
              CollectionBatchBottomBar(
                enabled: selectedCount > 0 && !submitting,
                addToCollectionLabel: AppLocalizations.of(
                  context,
                ).momentAddToCollection,
                onAddToCollection: _batchAddToOtherCollection,
                removeLabel: AppLocalizations.of(context).momentRemoveAction,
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
    MomentCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    return Row(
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
            tooltip: l10n.momentCollectionEditTitle,
            onPressed: _editCollection,
            icon: Icon(
              Icons.edit_outlined,
              size: context.appComponentTokens.iconSizeSm,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildListHeader(
    BuildContext context,
    MomentCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!_isMobile) {
      return AppGlassListHeader(
        leading: Text(
          l10n.momentCollectionAllMomentsTitle,
          style: context.appText.title,
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              icon: Icons.bookmark_add_outlined,
              label: l10n.momentAddMomentsAction,
              onTap: _addMoments,
            ),
            if (state.points.isNotEmpty)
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
        title: l10n.momentCollectionAllMomentsTitle,
        countLabel: l10n.momentCountLabel(state.points.length),
      ),
      actions: <Widget>[
        AppGlassIconButton(
          tooltip: l10n.momentAddAction,
          icon: Icons.bookmark_add_outlined,
          onPressed: _addMoments,
        ),
        AppGlassIconButton(
          tooltip: l10n.momentCollectionEditTitle,
          onPressed: _editCollection,
          icon: Icons.edit_outlined,
        ),
        if (state.points.isNotEmpty)
          AppGlassIconButton(
            tooltip: l10n.momentSelectAction,
            icon: Icons.check_circle_outline,
            onPressed: enterSelection,
          ),
      ],
    );
  }

  Widget _buildSelectionHeader(
    BuildContext context,
    MomentCollectionDetailState state, {
    required bool submitting,
  }) {
    final pointIds = state.points.map((point) => point.pointId);
    final canSubmit = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return CollectionSelectionHeader(
      mobile: _isMobile,
      selectionLabel: l10n.momentSelectedCount(selectedCount),
      toggleAllLabel: isAllSelected(pointIds)
          ? l10n.momentDeselectAll
          : l10n.momentSelectAll,
      onToggleAll: () => toggleSelectAll(pointIds),
      onExitSelection: exitSelection,
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                label: l10n.momentAddToCollection,
                icon: Icons.playlist_add_rounded,
                isLoading: submitting,
                onTap: canSubmit ? _batchAddToOtherCollection : null,
              ),
              AppGlassSelectionAction(
                label: l10n.momentCollectionRemoveAction,
                icon: Icons.playlist_remove_rounded,
                isLoading: submitting,
                onTap: canSubmit ? _batchRemove : null,
              ),
              AppGlassSelectionAction(
                label: l10n.momentDeleteTitle,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                isLoading: submitting,
                onTap: canSubmit ? _batchDelete : null,
              ),
            ],
    );
  }

  Widget _buildPoints(BuildContext context, MomentCollectionDetailState state) {
    final points = state.points;
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    if (_isMobile) {
      return AppAdaptiveRefreshScrollView(
        onRefresh: ref.read(_providerRef.notifier).refresh,
        slivers: <Widget>[
          if (points.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState.section(
                message: l10n.momentCollectionEmptyDetailMobile,
              ),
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
                    itemCount: points.length,
                    itemBuilder: (context, index) =>
                        _buildGridCard(context, points[index]),
                  ),
                );
              },
            ),
        ],
      );
    }
    if (points.isEmpty) {
      return AppEmptyState.section(
        message: l10n.momentCollectionEmptyDetailDesktop,
      );
    }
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
          itemCount: points.length,
          itemBuilder: (context, index) =>
              _buildGridCard(context, points[index]),
        );
      },
    );
  }

  Widget _buildGridCard(BuildContext context, MomentCollectionPointDto point) {
    final item = point.toMomentListItem();
    final l10n = AppLocalizations.of(context);
    return CollectionMemberCard(
      key: ValueKey<int>(point.pointId),
      coverUrl: item.image?.origin,
      title: item.localizedDisplayLabel(l10n),
      subtitle: item.localizedHoverMeta(l10n),
      onTap: selectionAwareTap(point.pointId, () => _preview(item)),
      selectionMode: selectionMode,
      onLongPress: _isMobile && !selectionMode
          ? () => _openMobilePointActions(point, item)
          : null,
      isSelected: isSelected(point.pointId),
      actions: _isMobile
          ? const []
          : [
              if (item.mediaId > 0)
                CollectionMemberAction(
                  icon: Icons.play_arrow_rounded,
                  tooltip: l10n.widgetCollectionMemberPlay,
                  menuLabel: l10n.widgetCollectionMemberPlay,
                  primary: true,
                  onTap: () => playMomentItem(
                    context: context,
                    item: item,
                    fallbackPath: _fallbackPath,
                  ),
                ),
              if (item.hasSourceMovie)
                CollectionMemberAction(
                  icon: Icons.movie_outlined,
                  tooltip: l10n.momentSourceMovie,
                  menuLabel: l10n.momentSourceMovie,
                  onTap: () => openMomentSourceMovie(
                    context: context,
                    item: item,
                    fallbackPath: _fallbackPath,
                  ),
                ),
              CollectionMemberAction(
                icon: Icons.playlist_add_rounded,
                tooltip: l10n.widgetCollectionMemberAddToCollection,
                menuLabel: l10n.widgetCollectionMemberAddToCollection,
                onTap: () => addMomentItemToCollection(context, item: item),
              ),
              CollectionMemberAction(
                icon: Icons.playlist_remove_rounded,
                tooltip: l10n.widgetCollectionMemberRemoveFromCollection,
                menuLabel: l10n.widgetCollectionMemberRemoveFromCollection,
                showMenuDividerBefore: true,
                onTap: () => _removePoint(point),
              ),
              CollectionMemberAction(
                icon: Icons.delete_outline_rounded,
                tooltip: l10n.momentDeleteTitle,
                menuLabel: l10n.momentDeleteTitle,
                destructive: true,
                onTap: () => _deletePoint(point),
              ),
            ],
    );
  }

  Future<void> _openMobilePointActions(
    MomentCollectionPointDto point,
    MomentListItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MomentDetailMobileAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      title: item.localizedDisplayLabel(l10n),
      items: <AppMenuItem<_MomentDetailMobileAction>>[
        AppMenuItem(
          value: _MomentDetailMobileAction.preview,
          label: l10n.momentPreviewAction,
          icon: Icons.visibility_outlined,
        ),
        if (item.mediaId > 0)
          AppMenuItem(
            value: _MomentDetailMobileAction.play,
            label: l10n.widgetMomentActionPlay,
            icon: Icons.play_arrow_rounded,
          ),
        if (item.hasSourceMovie)
          AppMenuItem(
            value: _MomentDetailMobileAction.openMovie,
            label: l10n.momentSourceMovie,
            icon: Icons.movie_outlined,
          ),
        AppMenuItem(
          value: _MomentDetailMobileAction.addToCollection,
          label: l10n.widgetCollectionMemberAddToCollection,
          icon: Icons.playlist_add_rounded,
        ),
        AppMenuItem(
          value: _MomentDetailMobileAction.select,
          label: l10n.baseSelect,
          icon: Icons.check_circle_outline,
        ),
        AppMenuItem(
          value: _MomentDetailMobileAction.remove,
          label: l10n.widgetCollectionMemberRemoveFromCollection,
          icon: Icons.playlist_remove_rounded,
          showDividerBefore: true,
        ),
        AppMenuItem(
          value: _MomentDetailMobileAction.delete,
          label: l10n.momentDeleteTitle,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _MomentDetailMobileAction.preview:
        await _preview(item);
      case _MomentDetailMobileAction.play:
        playMomentItem(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _MomentDetailMobileAction.openMovie:
        openMomentSourceMovie(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _MomentDetailMobileAction.addToCollection:
        await addMomentItemToCollection(context, item: item);
      case _MomentDetailMobileAction.select:
        enterSelection();
        handleSelectTap(point.pointId);
      case _MomentDetailMobileAction.remove:
        await _removePoint(point);
      case _MomentDetailMobileAction.delete:
        await _deletePoint(point);
      case null:
        break;
    }
  }

  Future<void> _preview(MomentListItem item) {
    return showMomentPreviewFlow(
      context: context,
      item: item,
      fallbackPath: _fallbackPath,
      onPointRemoved: () {
        ref.read(_providerRef.notifier).refresh();
        _mutationBroadcaster.reportChanged(widget.collectionId);
      },
    );
  }

  Future<void> _removePoint(MomentCollectionPointDto point) {
    final l10n = AppLocalizations.of(context);
    return runCollectionMutationWithToast(
      context: context,
      action: () => ref.read(_providerRef.notifier).removePoint(point.pointId),
      successMessage: l10n.momentCollectionRemovedToast,
      errorFallback: l10n.momentErrorRemoveFromCollectionFailed,
      onSuccess: () => _mutationBroadcaster.reportChanged(widget.collectionId),
    );
  }

  Future<void> _deletePoint(MomentCollectionPointDto point) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.momentDeleteTitle,
      message: l10n.momentDeleteConfirmMessage(
        point.toMomentListItem().localizedDisplayLabel(l10n),
      ),
      mobileConfirmLabel: l10n.commonDelete,
      onConfirm: () =>
          ref.read(_providerRef.notifier).deletePoint(point.pointId),
    );
    if (!mounted || !confirmed) return;
    _mutationBroadcaster.reportChanged(widget.collectionId);
    showToast(l10n.momentDeletedToast, tone: AppToastTone.success);
  }

  Future<void> _editCollection() async {
    final collection = ref.read(_providerRef).value?.collection;
    if (collection == null) return;
    final l10n = AppLocalizations.of(context);
    final updated = await showMomentCollectionEditor(
      context,
      collection: collection,
    );
    if (!mounted || updated == null) return;
    ref.read(_providerRef.notifier).replaceCollection(updated);
    _mutationBroadcaster.reportChanged(widget.collectionId);
    showToast(l10n.commonSaved, tone: AppToastTone.success);
  }

  Future<void> _addMoments() async {
    final currentPoints =
        ref.read(_providerRef).value?.points ??
        const <MomentCollectionPointDto>[];
    await showAddMomentsToCollectionDialog(
      context,
      collectionId: widget.collectionId,
      memberPointIds: currentPoints.map((point) => point.pointId).toSet(),
    );
    if (!mounted) return;
    await ref.read(_providerRef.notifier).refresh();
    if (!mounted) return;
    _mutationBroadcaster.reportChanged(widget.collectionId);
  }

  List<int> _selectedPointIds() =>
      selectionOrderedIds.where(isSelected).toList();

  Future<void> _batchAddToOtherCollection() async {
    final ids = _selectedPointIds();
    if (ids.isEmpty) return;
    final target = await showPickMomentCollectionDialog(
      context,
      excludedCollectionId: widget.collectionId,
    );
    if (!mounted || target == null) return;
    await submitCollectionBatch(
      context: context,
      ref: ref,
      operation: BatchOperationType.momentCollectionAdd,
      ids: ids,
      targetCollectionId: target.id,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchRemove() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedPointIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.momentCollectionRemoveAction,
      message: l10n.momentCollectionBatchRemoveMessage(ids.length),
      confirmLabel: l10n.momentRemoveAction,
      failureFallback: l10n.momentErrorDeleteFailed,
      operation: BatchOperationType.momentCollectionRemove,
      targetCollectionId: widget.collectionId,
      onSubmitted: exitSelection,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedPointIds();
    return confirmAndSubmitCollectionBatch(
      context: context,
      ref: ref,
      ids: ids,
      title: l10n.momentDeleteTitle,
      message: l10n.momentBatchDeleteConfirmMessage(ids.length),
      confirmLabel: l10n.commonDelete,
      failureFallback: l10n.momentErrorDeleteFailed,
      operation: BatchOperationType.mediaPointDelete,
      onSubmitted: exitSelection,
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String mobileConfirmLabel,
    Future<void> Function()? onConfirm,
  }) {
    final l10n = AppLocalizations.of(context);
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      danger: true,
      confirmLabel: _isMobile ? mobileConfirmLabel : l10n.momentConfirm,
      onConfirm: onConfirm,
      failureFallback: l10n.momentErrorDeleteFailed,
    );
  }
}
