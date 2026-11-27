import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/configuration/data/dto/media_library_dto.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_browse_header.dart';
import 'package:sakuramedia/features/media/widgets/media_list_item_card.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/media/widgets/media_row_action_flow.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_assignment_editor.dart';
import 'package:sakuramedia/features/media/widgets/media_transfer_target_dialog.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';

enum _RowBusyKind { delete, transfer, retryThumbnails }

typedef _RowBusyState = ({int mediaId, _RowBusyKind kind});

/// 「媒体管理」列表 tab 主体：筛选头 + 媒体卡片列表 + 单项/批量操作（桌面 / 移动共用）。
class MediaListSection extends ConsumerStatefulWidget {
  const MediaListSection({
    super.key,
    required this.scrollController,
    this.keyPrefix = 'media-management',
    this.mobile = false,
    this.onRefresh,
    this.onOpenMovieDetail,
  });

  final ScrollController scrollController;
  final String keyPrefix;
  final bool mobile;
  final Future<void> Function()? onRefresh;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;

  @override
  ConsumerState<MediaListSection> createState() => _MediaListSectionState();
}

class _MediaListSectionState extends ConsumerState<MediaListSection> {
  late final SelectionController<int> _selection;
  final ValueNotifier<_RowBusyState?> _rowBusy = ValueNotifier<_RowBusyState?>(
    null,
  );
  bool _searchExpanded = false;
  bool _isDeleting = false;
  bool _isTransferring = false;
  bool _isResettingThumbnails = false;

  bool get _isBatchBusy =>
      _isDeleting || _isTransferring || _isResettingThumbnails;

  @override
  void initState() {
    super.initState();
    _selection = SelectionController<int>(
      orderedIds: () =>
          (ref.read(mediaBrowseProvider).value?.paged.items ??
                  const <MediaListItemDto>[])
              .map((item) => item.id)
              .toList(growable: false),
    )..addListener(_onSelectionChanged);
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    _rowBusy.dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  Future<void> _openBatchDeleteDialog() async {
    if (_isDeleting) return;
    final l10n = AppLocalizations.of(context);
    final selectedIds = _selection.selectedIds.toList(growable: false);
    if (selectedIds.isEmpty) return;

    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: const Key('media-management-batch-delete-dialog'),
      confirmKey: const Key('media-management-batch-delete-confirm-button'),
      cancelKey: const Key('media-management-batch-delete-cancel-button'),
      title: l10n.mediaListBatchDeleteTitle,
      message: l10n.mediaListBatchDeleteMessage(selectedIds.length),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaDelete,
      ids: selectedIds,
    );
    if (!mounted) return;
    setState(() => _isDeleting = false);
    if (submitted) _selection.exitSelection();
  }

  Future<void> _openSingleDeleteDialog(MediaListItemDto item) async {
    if (_rowBusy.value != null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: Key('media-management-delete-dialog-${item.id}'),
      confirmKey: Key('media-management-delete-confirm-${item.id}'),
      cancelKey: Key('media-management-delete-cancel-${item.id}'),
      title: l10n.mediaListDeleteTitle,
      message: l10n.mediaListDeleteMessage(item.fileName),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    _rowBusy.value = (mediaId: item.id, kind: _RowBusyKind.delete);
    try {
      await ref.read(mediaBrowseProvider.notifier).deleteMediaFile(item);
      if (item.isVideo && item.videoItemId != null) {
        ref
            .read(videoMutationEventsProvider.notifier)
            .reportDeleted(item.videoItemId!);
      }
      if (mounted) {
        showToast(l10n.mediaListDeleteSuccess, tone: AppToastTone.success);
      }
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListDeleteFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted && _rowBusy.value?.mediaId == item.id) {
        _rowBusy.value = null;
      }
    }
  }

  Future<void> _openBatchTransferDialog() async {
    if (_selection.selectedIds.isEmpty) return;
    await _submitTransfer(
      mediaIds: _selection.selectedIds.toList(growable: false),
      clearSelectionOnSuccess: true,
    );
  }

  /// 单条与批量共用的迁移：取候选 → 选目标库 → 提交任务。
  Future<void> _submitTransfer({
    required List<int> mediaIds,
    bool clearSelectionOnSuccess = false,
    bool markRowLoading = false,
  }) async {
    if (_isTransferring || mediaIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isTransferring = true);
    if (markRowLoading) {
      _rowBusy.value = (mediaId: mediaIds.first, kind: _RowBusyKind.transfer);
    }
    try {
      final mediaApi = ref.read(mediaApiProvider);
      final candidates = await mediaApi.getMediaTransferCandidates(
        mediaIds: mediaIds,
      );
      if (!mounted) return;
      setState(() => _isTransferring = false);
      if (markRowLoading) _rowBusy.value = null;
      if (candidates.targets.isEmpty) {
        showToast(l10n.mediaListTransferNoTarget, tone: AppToastTone.warning);
        return;
      }
      final targetLibraryId = await showMediaTransferTargetDialog(
        context,
        selectedCount: mediaIds.length,
        candidates: candidates,
      );
      if (targetLibraryId == null || !mounted) return;
      setState(() => _isTransferring = true);
      if (markRowLoading) {
        _rowBusy.value = (mediaId: mediaIds.first, kind: _RowBusyKind.transfer);
      }
      final accepted = await mediaApi.createMediaTransfer(
        mediaIds: mediaIds,
        targetLibraryId: targetLibraryId,
      );
      if (!mounted) return;
      if (clearSelectionOnSuccess) _selection.exitSelection();
      showToast(
        l10n.mediaListTransferSubmitted(accepted.taskRunId),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListTransferSubmitFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isTransferring = false);
        if (markRowLoading) _rowBusy.value = null;
      }
    }
  }

  Future<void> _openBatchThumbnailResetDialog() async {
    if (_isResettingThumbnails || _selection.selectedIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final selectedIds = _selection.selectedIds.toList(growable: false);
    final filter =
        ref.read(mediaBrowseProvider).value?.filter ??
        MediaBrowseFilterState.initial;
    final force =
        filter.thumbnailGenerationState ==
        MediaBrowseThumbnailGenerationFilter.succeeded;

    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: const Key('media-management-batch-reset-thumbnails-dialog'),
      confirmKey: const Key(
        'media-management-batch-reset-thumbnails-confirm-button',
      ),
      cancelKey: const Key(
        'media-management-batch-reset-thumbnails-cancel-button',
      ),
      title: force
          ? l10n.mediaListThumbnailRegenerateTitle
          : l10n.mediaListThumbnailRetryTitle,
      message: force
          ? l10n.mediaListThumbnailBatchRegenerateMessage(selectedIds.length)
          : l10n.mediaListThumbnailBatchRetryMessage(selectedIds.length),
      confirmLabel: force
          ? l10n.mediaListThumbnailRegenerateConfirm
          : l10n.commonRetry,
    );
    if (!confirmed || !mounted) return;

    await _resetThumbnails(
      mediaIds: selectedIds,
      clearSelectionOnSuccess: true,
      force: force,
    );
  }

  Future<void> _handleItemThumbnailAction(MediaListItemDto item) async {
    final force =
        item.thumbnailGenerationState ==
        MediaThumbnailGenerationState.succeeded;
    if (force) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        dialogKey: const Key(
          'media-management-single-regenerate-thumbnails-dialog',
        ),
        confirmKey: const Key(
          'media-management-single-regenerate-thumbnails-confirm-button',
        ),
        cancelKey: const Key(
          'media-management-single-regenerate-thumbnails-cancel-button',
        ),
        title: l10n.mediaListThumbnailRegenerateTitle,
        message: l10n.mediaListThumbnailSingleRegenerateMessage,
        confirmLabel: l10n.mediaListThumbnailRegenerateConfirm,
      );
      if (!confirmed || !mounted) return;
    }
    await _resetThumbnails(
      mediaIds: [item.id],
      markRowLoading: true,
      force: force,
    );
  }

  Future<void> _resetThumbnails({
    required List<int> mediaIds,
    bool clearSelectionOnSuccess = false,
    bool markRowLoading = false,
    bool force = false,
  }) async {
    if (_isResettingThumbnails) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isResettingThumbnails = true);
    if (markRowLoading) {
      _rowBusy.value = (
        mediaId: mediaIds.first,
        kind: _RowBusyKind.retryThumbnails,
      );
    }
    try {
      final resetCount = await ref
          .read(mediaApiProvider)
          .resetMediaThumbnails(mediaIds: mediaIds, force: force);
      if (!mounted) return;
      if (clearSelectionOnSuccess) _selection.exitSelection();
      if (resetCount == 0) {
        showToast(
          force
              ? l10n.mediaListThumbnailNothingToRegenerate
              : l10n.mediaListThumbnailNothingToRetry,
          tone: AppToastTone.warning,
        );
      } else {
        showToast(
          force
              ? l10n.mediaListThumbnailRegenerateSubmitted(resetCount)
              : l10n.mediaListThumbnailRetrySubmitted(resetCount),
          tone: AppToastTone.success,
        );
      }
      await ref.read(mediaBrowseProvider.notifier).refresh();
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: force
                ? l10n.mediaListThumbnailRegenerateFailed
                : l10n.mediaListThumbnailRetryFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        if (markRowLoading) _rowBusy.value = null;
        setState(() => _isResettingThumbnails = false);
      }
    }
  }

  Future<void> _openMobileRowActions(MediaListItemDto item) async {
    final l10n = AppLocalizations.of(context);
    final state = item.thumbnailGenerationState;
    final action = await showMediaManagementRowActions(
      context: context,
      title: item.displayHeading(l10n),
      titleSubtitle: item.displaySubtitle,
      retryThumbnailsLabel: switch (state) {
        MediaThumbnailGenerationState.terminal =>
          l10n.mediaListActionRetryThumbnails,
        MediaThumbnailGenerationState.succeeded =>
          l10n.mediaListActionRegenerateThumbnails,
        _ => null,
      },
      retryThumbnailsSubtitle: switch (state) {
        MediaThumbnailGenerationState.terminal =>
          l10n.mediaListRowActionRetrySubtitle,
        MediaThumbnailGenerationState.succeeded =>
          l10n.mediaListRowActionRegenerateSubtitle,
        _ => null,
      },
      showEditTags: item.isJav,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MediaManagementRowAction.editTags:
        await _editMediaTags(item);
      case MediaManagementRowAction.retryThumbnails:
        await _handleItemThumbnailAction(item);
      case MediaManagementRowAction.transfer:
        await _submitTransfer(mediaIds: [item.id], markRowLoading: true);
      case MediaManagementRowAction.delete:
        await _openSingleDeleteDialog(item);
    }
  }

  Future<void> _editMediaTags(MediaListItemDto item) async {
    if (!item.isJav) return;
    final assignment = await showMediaTagAssignmentEditor(
      context,
      mediaId: item.id,
      mobile: widget.mobile,
    );
    if (assignment == null || !mounted) return;
    ref
        .read(mediaBrowseProvider.notifier)
        .applyTagAssignment(
          mediaId: item.id,
          tags: assignment.tags,
          isManuallyManaged: assignment.isManuallyManaged,
        );
    showToast(
      AppLocalizations.of(context).mediaTagsAssignmentSaved,
      tone: AppToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyPrefix = widget.keyPrefix;
    final mobile = widget.mobile;

    ref.listen(mediaBrowseProvider.select((value) => value.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        _selection.exitSelection();
        if (widget.scrollController.hasClients) {
          unawaited(
            widget.scrollController.animateTo(
              0,
              duration: context.appMotion.fast,
              curve: context.appMotion.standard,
            ),
          );
        }
      }
    });

    final scrollView = CustomScrollView(
      key: Key('$keyPrefix-list-scroll-view'),
      controller: widget.scrollController,
      slivers: [
        _MediaListBodySliver(
          keyPrefix: keyPrefix,
          mobile: mobile,
          selection: _selection,
          batchBusy: _isBatchBusy,
          rowBusy: _rowBusy,
          onOpenMovieDetail: widget.onOpenMovieDetail,
          onDeleteItem: _openSingleDeleteDialog,
          onTransferItem: (item) =>
              _submitTransfer(mediaIds: [item.id], markRowLoading: true),
          onRetryThumbnails: _handleItemThumbnailAction,
          onOpenRowActions: _openMobileRowActions,
          onEditTags: _editMediaTags,
        ),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            mediaBrowseProvider.select(
              (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
            ),
          ),
          onLoadMore: (ref) =>
              unawaited(ref.read(mediaBrowseProvider.notifier).loadMore()),
        ),
        ...bottomSafeAreaSliver(context),
      ],
    );

    final paged = ref.watch(
      mediaBrowseProvider.select((asyncState) => asyncState.value?.paged),
    );
    final resultView = AppFixedHeaderLayout(
      header: MediaBrowseHeader(
        keyPrefix: keyPrefix,
        mobile: mobile,
        selection: _selection,
        busy: _isBatchBusy,
        onBatchDelete: _openBatchDeleteDialog,
        onBatchTransfer: _openBatchTransferDialog,
        onBatchResetThumbnails: _openBatchThumbnailResetDialog,
        onRefresh: widget.onRefresh,
        searchExpanded: _searchExpanded,
        onToggleSearchExpanded: () =>
            setState(() => _searchExpanded = !_searchExpanded),
      ),
      headerBottomSpacing: context.appSpacing.lg,
      child: AppFilterResultLoadingOverlay(
        surfaceColor: mobile
            ? context.appColors.surfaceCard
            : context.appColors.surfaceElevated,
        isLoading: paged?.filterUpdate.isLoading ?? false,
        hasPreviousItems: paged?.items.isNotEmpty ?? false,
        child: scrollView,
      ),
    );

    if (!mobile || !_selection.active) return resultView;
    return Column(
      children: [
        Expanded(child: resultView),
        _MediaMobileSelectionBar(
          keyPrefix: keyPrefix,
          selection: _selection,
          isDeleting: _isDeleting,
          isTransferring: _isTransferring,
          isResettingThumbnails: _isResettingThumbnails,
          onBatchDelete: _openBatchDeleteDialog,
          onBatchTransfer: _openBatchTransferDialog,
          onBatchResetThumbnails: _openBatchThumbnailResetDialog,
        ),
      ],
    );
  }
}

class _MediaListBodySliver extends ConsumerWidget {
  const _MediaListBodySliver({
    required this.keyPrefix,
    required this.mobile,
    required this.selection,
    required this.batchBusy,
    required this.rowBusy,
    required this.onOpenMovieDetail,
    required this.onDeleteItem,
    required this.onTransferItem,
    required this.onRetryThumbnails,
    required this.onOpenRowActions,
    required this.onEditTags,
  });

  final String keyPrefix;
  final bool mobile;
  final SelectionController<int> selection;
  final bool batchBusy;
  final ValueListenable<_RowBusyState?> rowBusy;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;
  final Future<void> Function(MediaListItemDto item) onDeleteItem;
  final Future<void> Function(MediaListItemDto item) onTransferItem;
  final Future<void> Function(MediaListItemDto item) onRetryThumbnails;
  final Future<void> Function(MediaListItemDto item) onOpenRowActions;
  final Future<void> Function(MediaListItemDto item) onEditTags;

  Widget _buildRow(MediaListItemDto item) => _MediaRowConsumer(
    keyPrefix: keyPrefix,
    mobile: mobile,
    item: item,
    selection: selection,
    batchBusy: batchBusy,
    rowBusy: rowBusy,
    onOpenMovieDetail: onOpenMovieDetail,
    onDeleteItem: onDeleteItem,
    onTransferItem: onTransferItem,
    onRetryThumbnails: onRetryThumbnails,
    onOpenRowActions: onOpenRowActions,
    onEditTags: onEditTags,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final asyncPaged = ref.watch(
      mediaBrowseProvider.select(
        (asyncState) =>
            asyncState.whenData((state) => withoutLoadMoreStatus(state.paged)),
      ),
    );
    return SliverPagedAsyncSection<
      PagedListState<MediaListItemDto>,
      MediaListItemDto
    >(
      asyncState: asyncPaged,
      pagedOf: (state) => state,
      itemSpacing: context.appSpacing.sm,
      initialErrorMessage: l10n.errorMediaListLoadFailed,
      emptyMessage: l10n.mediaListEmpty,
      skeletonBuilder: (context) {
        final placeholders = mediaListItemPlaceholders();
        return AppSkeletonizer(
          enabled: true,
          child: Column(
            children: [
              for (var index = 0; index < placeholders.length; index++) ...[
                if (index > 0) SizedBox(height: context.appSpacing.sm),
                _buildRow(placeholders[index]),
              ],
            ],
          ),
        );
      },
      initialRetryKey: Key('$keyPrefix-initial-retry-button'),
      onReload: () =>
          unawaited(ref.read(mediaBrowseProvider.notifier).reload()),
      onLoadMore: () =>
          unawaited(ref.read(mediaBrowseProvider.notifier).loadMore()),
      itemBuilder: (context, item, _) => _buildRow(item),
      showLoadMoreFooter: false,
    );
  }
}

class _MediaMobileSelectionBar extends ConsumerWidget {
  const _MediaMobileSelectionBar({
    required this.keyPrefix,
    required this.selection,
    required this.isDeleting,
    required this.isTransferring,
    required this.isResettingThumbnails,
    required this.onBatchDelete,
    required this.onBatchTransfer,
    required this.onBatchResetThumbnails,
  });

  final String keyPrefix;
  final SelectionController<int> selection;
  final bool isDeleting;
  final bool isTransferring;
  final bool isResettingThumbnails;
  final Future<void> Function() onBatchDelete;
  final Future<void> Function() onBatchTransfer;
  final Future<void> Function() onBatchResetThumbnails;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selectionCount = selection.selectedCount;
    final resetMode = ref.watch(
      mediaBrowseProvider.select(
        (asyncState) => asyncState.value?.filter.thumbnailGenerationState,
      ),
    );
    final resetLabel = switch (resetMode) {
      MediaBrowseThumbnailGenerationFilter.terminal =>
        l10n.mediaListBatchRetryThumbnails,
      MediaBrowseThumbnailGenerationFilter.succeeded =>
        l10n.mediaListBatchRegenerateThumbnails,
      _ => null,
    };
    final disabled =
        isDeleting ||
        isTransferring ||
        isResettingThumbnails ||
        selectionCount == 0;
    return AppSelectionBottomBar(
      actions: [
        AppButton(
          key: Key('$keyPrefix-batch-transfer-button'),
          label: l10n.mediaListActionTransfer,
          size: AppButtonSize.small,
          icon: const Icon(Icons.drive_file_move_outline),
          isLoading: isTransferring,
          onPressed: disabled ? null : onBatchTransfer,
        ),
        AppButton(
          key: Key('$keyPrefix-batch-delete-button'),
          label: l10n.commonDelete,
          size: AppButtonSize.small,
          variant: AppButtonVariant.danger,
          icon: const Icon(Icons.delete_outline_rounded),
          isLoading: isDeleting,
          onPressed: disabled ? null : onBatchDelete,
        ),
        if (resetLabel != null)
          AppButton(
            key: Key('$keyPrefix-batch-reset-thumbnails-button'),
            label: resetLabel,
            size: AppButtonSize.small,
            // 「重新生成」比「重试」长，去掉图标保证 4 字完整显示。
            icon: resetMode == MediaBrowseThumbnailGenerationFilter.terminal
                ? const Icon(Icons.refresh_rounded)
                : null,
            isLoading: isResettingThumbnails,
            onPressed: disabled ? null : onBatchResetThumbnails,
          ),
      ],
    );
  }
}

class _MediaRowConsumer extends ConsumerWidget {
  const _MediaRowConsumer({
    required this.keyPrefix,
    required this.mobile,
    required this.item,
    required this.selection,
    required this.batchBusy,
    required this.rowBusy,
    required this.onOpenMovieDetail,
    required this.onDeleteItem,
    required this.onTransferItem,
    required this.onRetryThumbnails,
    required this.onOpenRowActions,
    required this.onEditTags,
  });

  final String keyPrefix;
  final bool mobile;
  final MediaListItemDto item;
  final SelectionController<int> selection;
  final bool batchBusy;
  final ValueListenable<_RowBusyState?> rowBusy;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;
  final Future<void> Function(MediaListItemDto item) onDeleteItem;
  final Future<void> Function(MediaListItemDto item) onTransferItem;
  final Future<void> Function(MediaListItemDto item) onRetryThumbnails;
  final Future<void> Function(MediaListItemDto item) onOpenRowActions;
  final Future<void> Function(MediaListItemDto item) onEditTags;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final librariesById = ref.watch(
      mediaLibrariesProvider.select(
        (asyncState) =>
            asyncState.value?.librariesById ?? const <int, MediaLibraryDto>{},
      ),
    );
    final library = item.libraryId == null
        ? null
        : librariesById[item.libraryId];
    final isRegenerate =
        item.thumbnailGenerationState ==
        MediaThumbnailGenerationState.succeeded;
    final isRetryable =
        !selection.active &&
        (item.thumbnailGenerationState ==
                MediaThumbnailGenerationState.terminal ||
            isRegenerate);

    return ValueListenableBuilder<_RowBusyState?>(
      valueListenable: rowBusy,
      builder: (context, activeBusy, _) {
        final busy = batchBusy || activeBusy != null;
        final isSelf = activeBusy?.mediaId == item.id;
        return MediaListItemCard(
          keyPrefix: keyPrefix,
          item: item,
          library: library,
          mobile: mobile,
          selected: selection.isSelected(item.id),
          onTap: selection.tapHandler(
            item.id,
            () => unawaited(
              openMediaRowActions(
                context,
                ref,
                item,
                mobile: mobile,
                onOpenMovieDetail: onOpenMovieDetail,
              ),
            ),
          ),
          onLongPress: mobile && !selection.active
              ? selection.longPressHandler(item.id)
              : null,
          showUpdatedAt: !mobile,
          actions: MediaListItemActions(
            onDelete: selection.active
                ? null
                : () => unawaited(onDeleteItem(item)),
            isDeleting: isSelf && activeBusy?.kind == _RowBusyKind.delete,
            canDelete: !busy,
            onTransfer: selection.active
                ? null
                : () => unawaited(onTransferItem(item)),
            isTransferring: isSelf && activeBusy?.kind == _RowBusyKind.transfer,
            canTransfer: !busy,
            onRetryThumbnails: isRetryable
                ? () => unawaited(onRetryThumbnails(item))
                : null,
            isRetryingThumbnails:
                isSelf && activeBusy?.kind == _RowBusyKind.retryThumbnails,
            canRetryThumbnails: isRetryable && !busy,
            retryThumbnailsLabel: isRegenerate
                ? l10n.mediaListActionRegenerateThumbnails
                : l10n.mediaListActionRetryThumbnails,
            onEditTags: selection.active || busy || !item.isJav
                ? null
                : () => unawaited(onEditTags(item)),
            onOpenActions: mobile && !selection.active
                ? () => unawaited(onOpenRowActions(item))
                : null,
          ),
        );
      },
    );
  }
}
