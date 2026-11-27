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
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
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
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

const List<BatchOperationType> _detailBatchOperations = <BatchOperationType>[
  BatchOperationType.momentCollectionAdd,
  BatchOperationType.momentCollectionRemove,
  BatchOperationType.mediaPointDelete,
];

/// 时刻合集详情共享实现：桌面 / 移动双端壳差异收在 [isMobile] 参数里。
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

  String get _keyPrefix =>
      _isMobile ? 'mobile-moment-collection' : 'moment-collection';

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
      _reportTitleToShell(state?.collection.name);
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
      final submitting = selectionMode
          ? watchBatchOperationSubmitting(ref, _detailBatchOperations)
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
            Expanded(child: _buildPoints(context, displayState)),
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

  void _reportTitleToShell(String? rawName) {
    final name = rawName?.trim() ?? '';
    if (name.isEmpty) return;
    final notifier = AppMobileSubpageTitle.read(context);
    if (notifier == null || notifier.value == name) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notifier.value = name;
    });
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
            key: Key('$_keyPrefix-rename-button'),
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
              key: Key('$_keyPrefix-add-moments-button'),
              icon: Icons.bookmark_add_outlined,
              label: l10n.momentAddMomentsAction,
              onTap: _addMoments,
            ),
            if (state.points.isNotEmpty)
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
      leading: AppMobileHeaderText(title: l10n.momentCollectionAllMomentsTitle),
      actions: <Widget>[
        AppGlassIconButton(
          key: Key('$_keyPrefix-add-moments-button'),
          tooltip: l10n.momentAddAction,
          icon: Icons.bookmark_add_outlined,
          onPressed: _addMoments,
        ),
        AppGlassIconButton(
          key: Key('$_keyPrefix-rename-button'),
          tooltip: l10n.momentCollectionEditTitle,
          onPressed: _editCollection,
          icon: Icons.edit_outlined,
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
      actions: _isMobile
          ? const <AppGlassSelectionAction>[]
          : <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                key: Key('$_keyPrefix-batch-remove-button'),
                label: l10n.momentCollectionRemoveAction,
                icon: Icons.playlist_remove_rounded,
                onTap: canSubmit ? _batchRemove : null,
              ),
              AppGlassSelectionAction(
                key: Key('$_keyPrefix-batch-delete-button'),
                label: l10n.momentDeleteTitle,
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                onTap: canSubmit ? _batchDelete : null,
              ),
            ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(BuildContext context, {required bool submitting}) {
    final canSubmit = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      key: Key('$_keyPrefix-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('$_keyPrefix-batch-add-collection-button'),
          label: l10n.momentAddToCollection,
          variant: AppButtonVariant.secondary,
          onPressed: canSubmit ? _batchAddToOtherCollection : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.momentRemoveAction,
          variant: AppButtonVariant.secondary,
          onPressed: canSubmit ? _batchRemove : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          onPressed: canSubmit ? _batchDelete : null,
        ),
      ],
    );
  }

  Widget _buildPoints(BuildContext context, MomentCollectionDetailState state) {
    final points = state.points;
    if (points.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return AppEmptyState.section(
        message: _isMobile
            ? l10n.momentCollectionEmptyDetailMobile
            : l10n.momentCollectionEmptyDetailDesktop,
      );
    }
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
          ? selectionLongPressHandler(point.pointId)
          : null,
      isSelected: isSelected(point.pointId),
      actions: _isMobile
          ? const []
          : [
              if (item.mediaId > 0)
                CollectionMemberAction(
                  icon: Icons.play_arrow_rounded,
                  tooltip: l10n.widgetCollectionMemberPlay,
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

  Future<void> _preview(MomentListItem item) {
    return showMomentPreviewFlow(
      context: context,
      item: item,
      fallbackPath: _fallbackPath,
      drawerKey: _isMobile
          ? const Key('mobile-moment-collection-preview-bottom-sheet')
          : null,
      onPointRemoved: () {
        ref.read(_providerRef.notifier).refresh();
        _mutationBroadcaster.reportChanged(widget.collectionId);
      },
    );
  }

  Future<void> _removePoint(MomentCollectionPointDto point) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(_providerRef.notifier).removePoint(point.pointId);
      if (!mounted) return;
      _mutationBroadcaster.reportChanged(widget.collectionId);
      showToast(l10n.momentCollectionRemovedToast, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.momentErrorRemoveFromCollectionFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _deletePoint(MomentCollectionPointDto point) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.momentDeleteTitle,
      message: l10n.momentDeleteConfirmMessage(
        point.toMomentListItem().localizedDisplayLabel(l10n),
      ),
      mobileConfirmLabel: l10n.commonDelete,
      keySlug: 'delete',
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
    await _submitBatch(
      operation: BatchOperationType.momentCollectionAdd,
      ids: ids,
      targetCollectionId: target.id,
    );
  }

  Future<void> _confirmAndSubmitBatch({
    required String title,
    required String Function(int count) messageBuilder,
    required String mobileConfirmLabel,
    required String keySlug,
    required BatchOperationType operation,
    int? targetCollectionId,
  }) async {
    final ids = _selectedPointIds();
    if (ids.isEmpty) return;
    final confirmed = await _confirm(
      title: title,
      message: messageBuilder(ids.length),
      mobileConfirmLabel: mobileConfirmLabel,
      keySlug: keySlug,
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: operation,
      ids: ids,
      targetCollectionId: targetCollectionId,
    );
  }

  Future<void> _batchRemove() {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      title: l10n.momentCollectionRemoveAction,
      messageBuilder: l10n.momentCollectionBatchRemoveMessage,
      mobileConfirmLabel: l10n.momentRemoveAction,
      keySlug: 'batch-remove',
      operation: BatchOperationType.momentCollectionRemove,
      targetCollectionId: widget.collectionId,
    );
  }

  Future<void> _batchDelete() {
    final l10n = AppLocalizations.of(context);
    return _confirmAndSubmitBatch(
      title: l10n.momentDeleteTitle,
      messageBuilder: l10n.momentBatchDeleteConfirmMessage,
      mobileConfirmLabel: l10n.commonDelete,
      keySlug: 'batch-delete',
      operation: BatchOperationType.mediaPointDelete,
    );
  }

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

  Future<bool> _confirm({
    required String title,
    required String message,
    required String mobileConfirmLabel,
    required String keySlug,
    Future<void> Function()? onConfirm,
  }) {
    final l10n = AppLocalizations.of(context);
    return showAppConfirmDialog(
      context,
      title: title,
      message: message,
      danger: true,
      confirmLabel: _isMobile ? mobileConfirmLabel : l10n.momentConfirm,
      dialogKey: _isMobile ? Key('$_keyPrefix-$keySlug-drawer') : null,
      confirmKey: Key('$_keyPrefix-$keySlug-confirm-button'),
      onConfirm: onConfirm,
      failureFallback: l10n.momentErrorDeleteFailed,
    );
  }
}
