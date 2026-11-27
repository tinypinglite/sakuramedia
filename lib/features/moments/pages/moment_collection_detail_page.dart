import 'dart:async';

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
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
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
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_selection_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

const List<BatchOperationType> _detailBatchOperations = <BatchOperationType>[
  BatchOperationType.momentCollectionAdd,
  BatchOperationType.momentCollectionRemove,
  BatchOperationType.mediaPointDelete,
];

/// 时刻合集详情共享实现：桌面 / 移动双端壳差异收在 [isMobile] 参数里。
///
/// 桌面玻璃控制条 + 内联批量操作；移动端合集名上报返回栏、长按进多选、批量动作走
/// 贴底条；双端网格，成员点击统一弹时刻预览层。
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
      ref
          .read(_providerRef)
          .value
          ?.points
          .map((point) => point.pointId)
          .toList(growable: false) ??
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
      _reportTitleToShell(state?.collection);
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
              _buildBatchBar(context, displayState, submitting: submitting),
          ],
        ),
      );
    }

    if (_isMobile) {
      return content;
    }
    return AppPageRefreshScope(
      onRefresh: ref.read(_providerRef.notifier).refresh,
      child: content,
    );
  }

  /// 把合集名报给外层返回栏。数据是异步来的，所以用 post-frame 回调写。
  void _reportTitleToShell(MomentCollectionDto? collection) {
    final name = collection?.name.trim() ?? '';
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

  /// 标题块（仅桌面）：合集名 + 「编辑合集」。
  Widget _buildTitleBlock(
    BuildContext context,
    MomentCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            state.collection.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.title,
          ),
        ),
        // 多选态隐藏「编辑合集」，避免和批量操作混在一起误触。
        if (!selectionMode) ...[
          SizedBox(width: context.appSpacing.xs),
          AppIconButton(
            key: Key('$_keyPrefix-rename-button'),
            tooltip: l10n.momentCollectionEditTitle,
            onPressed: () => _editCollection(context),
            icon: Icon(
              Icons.edit_outlined,
              size: context.appComponentTokens.iconSizeSm,
            ),
          ),
        ],
      ],
    );
  }

  /// 成员列表顶栏：桌面玻璃分组，移动端紧凑图标行。
  /// 时刻合集是手动顺序，不接筛选入口。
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
              onTap: () => _addMoments(context),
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
          onPressed: () => _addMoments(context),
        ),
        AppGlassIconButton(
          key: Key('$_keyPrefix-rename-button'),
          tooltip: l10n.momentCollectionEditTitle,
          onPressed: () => _editCollection(context),
          icon: Icons.edit_outlined,
        ),
      ],
    );
  }

  /// 多选态顶栏：桌面原地改写整条顶栏（批量动作内联），移动端只留退出/计数/全选。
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
      keyPrefix: _keyPrefix,
      selectedCount: selectedCount,
      allSelected: isAllSelected(pointIds),
      selectionLabel: l10n.momentSelectedCount(selectedCount),
      selectAllLabel: l10n.momentSelectAll,
      deselectAllLabel: l10n.momentDeselectAll,
      onToggleAll: () => toggleSelectAll(pointIds),
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.momentCollectionRemoveAction,
          icon: Icons.playlist_remove_rounded,
          onTap: canSubmit ? () => _batchRemove(state) : null,
        ),
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.momentDeleteTitle,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          onTap: canSubmit ? () => _batchDelete(state) : null,
        ),
      ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(
    BuildContext context,
    MomentCollectionDetailState state, {
    required bool submitting,
  }) {
    final canSubmit = selectedCount > 0 && !submitting;
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      key: Key('$_keyPrefix-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('$_keyPrefix-batch-add-collection-button'),
          label: l10n.momentAddToCollection,
          variant: AppButtonVariant.secondary,
          onPressed: canSubmit ? () => _batchAddToOtherCollection(state) : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.momentRemoveAction,
          variant: AppButtonVariant.secondary,
          onPressed: canSubmit ? () => _batchRemove(state) : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          onPressed: canSubmit ? () => _batchDelete(state) : null,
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
          // 底部 = 区块留白 + 底部安全区：外壳不吞安全区，多选态底部操作条之上
          // 也要留出 home indicator 的高度。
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
          itemBuilder: (context, index) {
            final point = points[index];
            return _buildGridCard(context, point);
          },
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
      coverAspectRatio: 16 / 9,
      title: item.localizedDisplayLabel(l10n),
      subtitle: item.localizedHoverMeta(l10n),
      onPlay: item.mediaId > 0 && !_isMobile
          ? () => unawaited(
              playMomentItem(
                context: context,
                item: item,
                fallbackPath: _fallbackPath,
              ),
            )
          : null,
      playButtonKey: _isMobile
          ? null
          : Key('$_keyPrefix-grid-play-${point.pointId}'),
      onTap: selectionAwareTap(point.pointId, () => _preview(context, item)),
      menuKey: Key('$_keyPrefix-grid-menu-${point.pointId}'),
      onOpenSource: !_isMobile && item.hasSourceMovie
          ? () => openMomentSourceMovie(
              context: context,
              item: item,
              fallbackPath: _fallbackPath,
            )
          : null,
      openSourceLabel: l10n.momentSourceMovie,
      openSourceButtonKey: Key('$_keyPrefix-grid-movie-${point.pointId}'),
      onRemove: _isMobile ? null : () => _removePoint(point),
      removeButtonKey: Key('$_keyPrefix-grid-remove-${point.pointId}'),
      onDelete: _isMobile ? null : () => _deletePoint(point),
      deleteButtonKey: Key('$_keyPrefix-grid-delete-${point.pointId}'),
      deleteLabel: l10n.momentDeleteTitle,
      selectionMode: selectionMode,
      onLongPress: _isMobile && !selectionMode
          ? selectionLongPressHandler(point.pointId)
          : null,
      isSelected: isSelected(point.pointId),
    );
  }

  Future<void> _preview(BuildContext context, MomentListItem item) {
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
      if (!mounted) {
        return;
      }
      _mutationBroadcaster.reportChanged(widget.collectionId);
      showToast(l10n.momentCollectionRemovedToast, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) {
        return;
      }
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

  /// 彻底删除时刻标记本体（由后端从所有合集级联移除，不可恢复）。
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
    if (!mounted || !confirmed) {
      return;
    }
    _mutationBroadcaster.reportChanged(widget.collectionId);
    showToast(l10n.momentDeletedToast, tone: AppToastTone.success);
  }

  Future<void> _editCollection(BuildContext context) async {
    final collection = ref.read(_providerRef).value?.collection;
    if (collection == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final updated = await showMomentCollectionEditor(
      context,
      collection: collection,
    );
    if (!mounted || updated == null) {
      return;
    }
    ref.read(_providerRef.notifier).replaceCollection(updated);
    _mutationBroadcaster.reportChanged(widget.collectionId);
    showToast(l10n.commonSaved, tone: AppToastTone.success);
  }

  Future<void> _addMoments(BuildContext context) async {
    final currentPoints =
        ref.read(_providerRef).value?.points ??
        const <MomentCollectionPointDto>[];
    await showAddMomentsToCollectionDialog(
      context,
      collectionId: widget.collectionId,
      memberPointIds: currentPoints.map((point) => point.pointId).toSet(),
    );
    if (!mounted) {
      return;
    }
    await ref.read(_providerRef.notifier).refresh();
    if (!mounted) {
      return;
    }
    _mutationBroadcaster.reportChanged(widget.collectionId);
  }

  List<int> _selectedPointIds(MomentCollectionDetailState state) => state.points
      .where((point) => isSelected(point.pointId))
      .map((point) => point.pointId)
      .toList(growable: false);

  /// 「加入其它合集」批量动作仅移动端提供。
  Future<void> _batchAddToOtherCollection(
    MomentCollectionDetailState state,
  ) async {
    final ids = _selectedPointIds(state);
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

  Future<void> _batchRemove(MomentCollectionDetailState state) async {
    final ids = _selectedPointIds(state);
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.momentCollectionRemoveAction,
      message: l10n.momentCollectionBatchRemoveMessage(ids.length),
      mobileConfirmLabel: l10n.momentRemoveAction,
      keySlug: 'batch-remove',
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: BatchOperationType.momentCollectionRemove,
      ids: ids,
      targetCollectionId: widget.collectionId,
    );
  }

  Future<void> _batchDelete(MomentCollectionDetailState state) async {
    final ids = _selectedPointIds(state);
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.momentDeleteTitle,
      message: l10n.momentBatchDeleteConfirmMessage(ids.length),
      mobileConfirmLabel: l10n.commonDelete,
      keySlug: 'batch-delete',
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: BatchOperationType.mediaPointDelete,
      ids: ids,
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
