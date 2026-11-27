import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collection_detail_provider.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/widgets/add_clips_to_collection_dialog.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/features/clips/widgets/clip_placeholders.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/collection_playback_handoff.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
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
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_member_views.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_selection_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 切片合集详情双端共享页：平台差异收敛在单一 [mobile] 参数。
///
/// 桌面端使用标题块 + 内联批量顶栏 + 悬停动作卡；移动端把标题上报至子页壳、
/// 长按进多选、批量动作放贴底操作条（含移动端独有的「加入其它合集」）。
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
      ref
          .read(_providerRef)
          .value
          ?.clips
          .map((clip) => clip.clipId)
          .toList(growable: false) ??
      const <int>[];

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_providerRef);
    final state = async.value;
    if (_isMobile) {
      _reportTitleToShell(state?.collection);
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
      // loading 用占位数据渲染同一份真实布局，由 [AppSkeletonizer] 灰化。
      final isLoading = state == null;
      final displayState = isLoading
          ? clipCollectionDetailPlaceholder()
          : state;
      content = AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          key: Key('$_keyPrefix-detail-page-body'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 移动端标题报到返回栏，页面内不再写第二遍大标题。
            if (!_isMobile) ...[
              _buildTitleBlock(context, displayState),
              SizedBox(height: context.appSpacing.md),
            ],
            if (selectionMode)
              _buildSelectionHeader(context, displayState)
            else
              _buildListHeader(context, displayState),
            SizedBox(height: context.appSpacing.md),
            Expanded(child: _buildClips(context, displayState)),
            if (_isMobile && selectionMode)
              _buildBatchBar(context, displayState),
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

  // --------------------------------------------------------- 标题块

  /// 标题块（仅桌面）：合集名 + 「编辑合集」+ 「播放全部」主行动。
  Widget _buildTitleBlock(
    BuildContext context,
    ClipCollectionDetailState state,
  ) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 标题区整体 Expanded 吃掉剩余空间，主行动才会真的贴右。
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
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
          // 主行动保留品牌底色会显得「加载中也可用」，用 shade 随骨架一起灰化。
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

  /// 把合集名报给外层返回栏。数据是异步来的，所以用 post-frame 回调写。
  void _reportTitleToShell(ClipCollectionDto? collection) {
    final name = collection?.name.trim() ?? '';
    if (name.isEmpty) return;
    final notifier = AppMobileSubpageTitle.read(context);
    if (notifier == null || notifier.value == name) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        notifier.value = name;
      }
    });
  }

  // --------------------------------------------------------- 顶栏

  /// 成员列表顶栏：桌面玻璃分组，移动端紧凑图标行。
  /// **本页没有筛选维度**——切片合集是手动顺序，不接筛选入口。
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

  /// 多选态顶栏：桌面原地改写整条顶栏（批量动作内联），移动端只留退出/计数/全选、
  /// 批量动作走贴底 [_buildBatchBar]。
  Widget _buildSelectionHeader(
    BuildContext context,
    ClipCollectionDetailState state,
  ) {
    final clipIds = state.clips.map((clip) => clip.clipId);
    final hasSelection = selectedCount > 0;
    final submitting = _isMobile
        ? false
        : watchBatchOperationSubmitting(ref, _batchTypes);
    final l10n = AppLocalizations.of(context);
    return CollectionSelectionHeader(
      mobile: _isMobile,
      keyPrefix: _keyPrefix,
      selectedCount: selectedCount,
      allSelected: isAllSelected(clipIds),
      selectionLabel: l10n.clipCollectionSelectedCount(selectedCount),
      selectAllLabel: l10n.clipCollectionSelectAll,
      deselectAllLabel: l10n.clipCollectionDeselectAll,
      onToggleAll: () => toggleSelectAll(clipIds),
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.clipCollectionRemoveFromCollection,
          icon: Icons.playlist_remove_rounded,
          isLoading: submitting,
          onTap: hasSelection && !submitting ? () => _batchRemove(state) : null,
        ),
        AppGlassSelectionAction(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.clipCollectionDeleteClips,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          isLoading: submitting,
          onTap: hasSelection && !submitting ? () => _batchDelete(state) : null,
        ),
      ],
      onExitSelection: exitSelection,
    );
  }

  Widget _buildBatchBar(BuildContext context, ClipCollectionDetailState state) {
    final hasSelection = selectedCount > 0;
    final submitting = watchBatchOperationSubmitting(ref, _batchTypes);
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      key: Key('$_keyPrefix-batch-bottom-bar'),
      actions: [
        AppButton(
          key: Key('$_keyPrefix-batch-add-collection-button'),
          label: l10n.clipCollectionAddToCollection,
          variant: AppButtonVariant.secondary,
          isLoading: submitting,
          onPressed: hasSelection && !submitting
              ? () => _batchAddToOtherCollection(state)
              : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-remove-button'),
          label: l10n.clipCollectionRemove,
          variant: AppButtonVariant.secondary,
          isLoading: submitting,
          onPressed: hasSelection && !submitting
              ? () => _batchRemove(state)
              : null,
        ),
        AppButton(
          key: Key('$_keyPrefix-batch-delete-button'),
          label: l10n.commonDelete,
          variant: AppButtonVariant.danger,
          isLoading: submitting,
          onPressed: hasSelection && !submitting
              ? () => _batchDelete(state)
              : null,
        ),
      ],
    );
  }

  // --------------------------------------------------------- body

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
            return CollectionMemberCard(
              key: ValueKey<int>(clip.clipId),
              coverUrl: clip.coverImage?.origin,
              coverAspectRatio: 16 / 9,
              title: clip.displayNumber(l10n),
              subtitle: formatMediaTimecode(clip.durationSeconds),
              onPlay: () => _playSingle(clip),
              playButtonKey: Key('$_keyPrefix-grid-play-${clip.clipId}'),
              onTap: selectionAwareTap(
                clip.clipId,
                () => _openMemberActions(clip),
              ),
              menuKey: Key('$_keyPrefix-grid-menu-${clip.clipId}'),
              onOpenSource: _openMovieCallback(clip),
              openSourceLabel: l10n.clipCollectionMovieSource,
              openSourceButtonKey: Key('$_keyPrefix-grid-movie-${clip.clipId}'),
              onAddToCollection: () => _addToOtherCollection(clip),
              addToCollectionButtonKey: Key(
                '$_keyPrefix-grid-add-collection-${clip.clipId}',
              ),
              onRemove: () => _removeClip(clip),
              removeButtonKey: Key('$_keyPrefix-grid-remove-${clip.clipId}'),
              onDelete: () => _deleteClip(clip),
              deleteButtonKey: Key('$_keyPrefix-grid-delete-${clip.clipId}'),
              deleteLabel: l10n.clipCollectionDeleteClips,
              selectionMode: selectionMode,
              isSelected: isSelected(clip.clipId),
            );
          },
        );
      },
    );
  }

  // --------------------------------------------------------- 单条动作

  void _playSingle(MediaClipDto clip) {
    unawaited(
      launchClipPlayback(context, streamUrl: clip.streamUrl, title: clip.title),
    );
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
    if (movieNumber == null || movieNumber.isEmpty) {
      return null;
    }
    return () =>
        (_isMobile
                ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                : DesktopRoutes.movieDetail(movieNumber: movieNumber))
            .push(context);
  }

  void _playFrom(int index) {
    final state = ref.read(_providerRef).value;
    if (state == null) return;
    // 切片自带 streamUrl，把当前列表交给连播页直接用，免其二次全量拉取。
    ref
        .read(collectionPlaybackHandoffProvider)
        .offerClips(collectionId: widget.collectionId, clips: state.clips);
    final route = _isMobile
        ? MobileRoutes.clipCollectionPlay(
            collectionId: widget.collectionId,
            startIndex: index,
          )
        : DesktopRoutes.clipCollectionPlay(
            collectionId: widget.collectionId,
            startIndex: index,
          );
    route.push(context);
  }

  Future<void> _removeClip(MediaClipDto clip) async {
    final l10n = AppLocalizations.of(context);
    final error = await ref.read(_providerRef.notifier).removeClip(clip.clipId);
    if (!mounted) return;
    if (error == null) {
      // 合集封面 / 计数可能变化，广播给上层合集列表（首页横滑区、全部合集页）。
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

  /// 彻底删除切片本体（含文件，不可恢复，后端从所有合集级联移除）：先确认，再走
  /// notifier 乐观删除并广播 [ClipMutationEvents.reportDeleted]。与「移出合集」不同。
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

  /// 单卡「加入合集」：把该切片加入其它合集（排除当前合集），成功后广播刷新
  /// 目标合集的封面 / 计数。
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
    // 合集名称变化，广播给上层合集列表刷新卡片标题。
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
    // 选择器内可能增删了成员，回来统一刷新切片列表与计数。
    await ref.read(_providerRef.notifier).refresh();
    if (!mounted) return;
    // 成员 / 封面 / 计数可能变化，广播给上层合集列表。
    _mutationBroadcaster.reportCollectionMembershipChanged(
      collectionId: widget.collectionId,
    );
  }

  // --------------------------------------------------------- 选择 / 批量

  List<int> _selectedClipIds(ClipCollectionDetailState state) => state.clips
      .where((c) => isSelected(c.clipId))
      .map((c) => c.clipId)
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

  /// 「加入其它合集」批量动作仅移动端提供。
  Future<void> _batchAddToOtherCollection(
    ClipCollectionDetailState state,
  ) async {
    final ids = _selectedClipIds(state);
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

  Future<void> _batchRemove(ClipCollectionDetailState state) async {
    final ids = _selectedClipIds(state);
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.clipCollectionRemoveFromCollection,
      message: l10n.clipCollectionBatchRemoveMessage(ids.length),
      confirmLabel: _isMobile
          ? l10n.clipCollectionRemove
          : l10n.clipCollectionConfirm,
      confirmKey: _batchConfirmKey('remove'),
      drawerKey: Key('$_keyPrefix-batch-remove-drawer'),
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(
      operation: BatchOperationType.clipCollectionRemove,
      targetCollectionId: widget.collectionId,
      ids: ids,
    );
  }

  Future<void> _batchDelete(ClipCollectionDetailState state) async {
    final ids = _selectedClipIds(state);
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      title: l10n.clipCollectionDeleteClips,
      message: l10n.clipCollectionBatchDeleteMessage(ids.length),
      confirmLabel: _isMobile ? l10n.commonDelete : l10n.clipCollectionConfirm,
      confirmKey: _batchConfirmKey('delete'),
      drawerKey: Key('$_keyPrefix-batch-delete-drawer'),
    );
    if (!mounted || !confirmed) return;
    await _submitBatch(operation: BatchOperationType.clipDelete, ids: ids);
  }

  /// 批量确认按钮 Key：桌面两端共用 `$keyPrefix-batch-confirm-button`，
  /// 移动端按操作区分（remove / delete）。
  Key _batchConfirmKey(String op) => _isMobile
      ? Key('$_keyPrefix-batch-$op-confirm-button')
      : Key('$_keyPrefix-batch-confirm-button');
}
