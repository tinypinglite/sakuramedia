import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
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
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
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

enum _MediaActionKind { delete, transfer, retryThumbnails }

typedef _RowBusyState = ({int mediaId, _MediaActionKind kind});

/// 「媒体管理」列表 tab 主体：筛选头 + 媒体卡片列表 + 单项/批量操作（桌面 / 移动共用）。
class MediaListSection extends ConsumerStatefulWidget {
  const MediaListSection({
    super.key,
    required this.scrollController,
    this.mobile = false,
    this.onRefresh,
    this.onOpenMovieDetail,
  });

  final ScrollController scrollController;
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
  _MediaActionKind? _batchBusy;

  bool get _isBatchBusy => _batchBusy != null;

  @override
  void initState() {
    super.initState();
    _selection = SelectionController<int>(
      orderedIds: () => [
        for (final item
            in ref.read(mediaBrowseProvider).value?.paged.items ??
                const <MediaListItemDto>[])
          item.id,
      ],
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
    if (_batchBusy == _MediaActionKind.delete) return;
    final l10n = AppLocalizations.of(context);
    final selectedIds = _selection.selectedIds.toList();
    if (selectedIds.isEmpty) return;

    final loadedItems =
        ref.read(mediaBrowseProvider).value?.paged.items ??
        const <MediaListItemDto>[];
    final selectedSet = selectedIds.toSet();
    final selectedItems = loadedItems
        .where((item) => selectedSet.contains(item.id))
        .toList();
    final hasExternalScan = selectedItems.any((item) => item.isExternalScan);
    final hasManaged = selectedItems.any((item) => !item.isExternalScan);
    final batchDeleteMessage = hasExternalScan
        ? (hasManaged
              ? l10n.mediaListBatchDeleteMixedMessage(selectedIds.length)
              : l10n.mediaListBatchDeleteExternalScanMessage(
                  selectedIds.length,
                ))
        : l10n.mediaListBatchDeleteMessage(selectedIds.length);

    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListBatchDeleteTitle,
      message: batchDeleteMessage,
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _batchBusy = _MediaActionKind.delete);
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaDelete,
      ids: selectedIds,
    );
    if (!mounted) return;
    setState(() => _batchBusy = null);
    if (submitted) _selection.exitSelection();
  }

  Future<void> _openSingleDeleteDialog(MediaListItemDto item) async {
    if (_rowBusy.value != null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListDeleteTitle,
      message: item.isExternalScan
          ? l10n.mediaListDeleteExternalScanMessage(item.fileName)
          : l10n.mediaListDeleteMessage(item.fileName),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    _rowBusy.value = (mediaId: item.id, kind: _MediaActionKind.delete);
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
    final selectedIds = _selection.selectedIds.toList();
    if (selectedIds.isEmpty) return;
    if (selectedIds.length > maxBatchItems) {
      final l10n = AppLocalizations.of(context);
      showToast(
        l10n.sharedBatchTooManyItems(
          l10n.mediaListActionTransfer,
          maxBatchItems,
          selectedIds.length,
        ),
        tone: AppToastTone.warning,
      );
      return;
    }
    await _submitTransfer(mediaIds: selectedIds, clearSelectionOnSuccess: true);
  }

  /// 单条与批量共用的迁移：取候选 → 选目标库 → 提交任务。
  Future<void> _submitTransfer({
    required List<int> mediaIds,
    bool clearSelectionOnSuccess = false,
    bool markRowLoading = false,
  }) async {
    if (_batchBusy == _MediaActionKind.transfer || mediaIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _batchBusy = _MediaActionKind.transfer);
    if (markRowLoading) {
      _rowBusy.value = (
        mediaId: mediaIds.first,
        kind: _MediaActionKind.transfer,
      );
    }
    try {
      final mediaApi = ref.read(mediaApiProvider);
      final candidates = await mediaApi.getMediaTransferCandidates(
        mediaIds: mediaIds,
      );
      if (!mounted) return;
      setState(() => _batchBusy = null);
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
      setState(() => _batchBusy = _MediaActionKind.transfer);
      if (markRowLoading) {
        _rowBusy.value = (
          mediaId: mediaIds.first,
          kind: _MediaActionKind.transfer,
        );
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
        if (_batchBusy == _MediaActionKind.transfer) {
          setState(() => _batchBusy = null);
        }
        if (markRowLoading) _rowBusy.value = null;
      }
    }
  }

  Future<void> _openBatchThumbnailResetDialog() async {
    if (_batchBusy == _MediaActionKind.retryThumbnails ||
        _selection.selectedIds.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final selectedIds = _selection.selectedIds.toList();
    final filter =
        ref.read(mediaBrowseProvider).value?.filter ??
        MediaBrowseFilterState.initial;
    final force =
        filter.thumbnailGenerationState ==
        MediaBrowseThumbnailGenerationFilter.succeeded;
    if (selectedIds.length > maxBatchItems) {
      showToast(
        l10n.sharedBatchTooManyItems(
          force
              ? l10n.mediaListActionRegenerateThumbnails
              : l10n.mediaListActionRetryThumbnails,
          maxBatchItems,
          selectedIds.length,
        ),
        tone: AppToastTone.warning,
      );
      return;
    }

    final confirmed = await showAppConfirmDialog(
      context,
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
    if (_batchBusy == _MediaActionKind.retryThumbnails) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _batchBusy = _MediaActionKind.retryThumbnails);
    if (markRowLoading) {
      _rowBusy.value = (
        mediaId: mediaIds.first,
        kind: _MediaActionKind.retryThumbnails,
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
        if (_batchBusy == _MediaActionKind.retryThumbnails) {
          setState(() => _batchBusy = null);
        }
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
      showTransfer:
          !item.isExternalScan && item.kind != MediaListItemKind.unmatched,
      isExternalScan: item.isExternalScan,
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

  Widget _buildRow(
    BuildContext context,
    MediaListItemDto item,
    Map<int, MediaLibraryDto> librariesById,
  ) {
    final l10n = AppLocalizations.of(context);
    final mobile = widget.mobile;
    final isRegenerate =
        item.thumbnailGenerationState ==
        MediaThumbnailGenerationState.succeeded;
    final isRetryable =
        !_selection.active &&
        (item.thumbnailGenerationState ==
                MediaThumbnailGenerationState.terminal ||
            isRegenerate);

    return ValueListenableBuilder<_RowBusyState?>(
      valueListenable: _rowBusy,
      builder: (context, activeBusy, _) {
        final busy = _isBatchBusy || activeBusy != null;
        final isSelf = activeBusy?.mediaId == item.id;
        return MediaListItemCard(
          item: item,
          library: item.libraryId == null
              ? null
              : librariesById[item.libraryId],
          mobile: mobile,
          selected: _selection.isSelected(item.id),
          selectionMode: _selection.active,
          onTap: _selection.tapHandler(
            item.id,
            () => openMediaRowActions(
              context,
              ref,
              item,
              mobile: mobile,
              onOpenMovieDetail: widget.onOpenMovieDetail,
            ),
          ),
          onLongPress: mobile && !_selection.active
              ? _selection.longPressHandler(item.id)
              : null,
          showUpdatedAt: !mobile,
          actions: MediaListItemActions(
            onDelete: _selection.active
                ? null
                : () => _openSingleDeleteDialog(item),
            isDeleting: isSelf && activeBusy?.kind == _MediaActionKind.delete,
            canDelete: !busy,
            onTransfer:
                _selection.active ||
                    item.isExternalScan ||
                    item.kind == MediaListItemKind.unmatched
                ? null
                : () => _submitTransfer(
                    mediaIds: [item.id],
                    markRowLoading: true,
                  ),
            isTransferring:
                isSelf && activeBusy?.kind == _MediaActionKind.transfer,
            canTransfer:
                !busy &&
                !item.isExternalScan &&
                item.kind != MediaListItemKind.unmatched,
            onRetryThumbnails: isRetryable
                ? () => _handleItemThumbnailAction(item)
                : null,
            isRetryingThumbnails:
                isSelf && activeBusy?.kind == _MediaActionKind.retryThumbnails,
            canRetryThumbnails: isRetryable && !busy,
            retryThumbnailsLabel: isRegenerate
                ? l10n.mediaListActionRegenerateThumbnails
                : l10n.mediaListActionRetryThumbnails,
            onEditTags: _selection.active || busy || !item.isJav
                ? null
                : () => _editMediaTags(item),
            onOpenActions: mobile && !_selection.active
                ? () => _openMobileRowActions(item)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildBodySliver() {
    return Consumer(
      builder: (context, ref, _) {
        final l10n = AppLocalizations.of(context);
        final asyncPaged = ref.watch(
          mediaBrowseProvider.select(
            (asyncState) => asyncState.whenData(
              (state) => withoutLoadMoreStatus(state.paged),
            ),
          ),
        );
        final librariesById = ref.watch(
          mediaLibrariesProvider.select(
            (asyncState) =>
                asyncState.value?.librariesById ??
                const <int, MediaLibraryDto>{},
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
                    _buildRow(context, placeholders[index], librariesById),
                  ],
                ],
              ),
            );
          },
          onReload: () => ref.read(mediaBrowseProvider.notifier).reload(),
          onLoadMore: () => ref.read(mediaBrowseProvider.notifier).loadMore(),
          itemBuilder: (context, item, _) =>
              _buildRow(context, item, librariesById),
          showLoadMoreFooter: false,
        );
      },
    );
  }

  Widget _buildMobileSelectionBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final disabled = _isBatchBusy || _selection.selectedCount == 0;
    return AppSelectionBottomBar(
      actions: [
        AppButton(
          label: l10n.mediaListActionTransfer,
          size: AppButtonSize.small,
          icon: const Icon(Icons.drive_file_move_outline),
          isLoading: _batchBusy == _MediaActionKind.transfer,
          onPressed: disabled ? null : _openBatchTransferDialog,
        ),
        AppButton(
          label: l10n.commonDelete,
          size: AppButtonSize.small,
          variant: AppButtonVariant.danger,
          icon: const Icon(Icons.delete_outline_rounded),
          isLoading: _batchBusy == _MediaActionKind.delete,
          onPressed: disabled ? null : _openBatchDeleteDialog,
        ),
        if (resetLabel != null)
          AppButton(
            label: resetLabel,
            size: AppButtonSize.small,
            // 「重新生成」比「重试」长，去掉图标保证 4 字完整显示。
            icon: resetMode == MediaBrowseThumbnailGenerationFilter.terminal
                ? const Icon(Icons.refresh_rounded)
                : null,
            isLoading: _batchBusy == _MediaActionKind.retryThumbnails,
            onPressed: disabled ? null : _openBatchThumbnailResetDialog,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = widget.mobile;

    ref.listen(mediaBrowseProvider.select((value) => value.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        _selection.exitSelection();
        if (widget.scrollController.hasClients) {
          widget.scrollController.animateTo(
            0,
            duration: context.appMotion.fast,
            curve: context.appMotion.standard,
          );
        }
      }
    });

    final scrollView = CustomScrollView(
      controller: widget.scrollController,
      slivers: [
        _buildBodySliver(),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            mediaBrowseProvider.select(
              (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
            ),
          ),
          onLoadMore: (ref) =>
              ref.read(mediaBrowseProvider.notifier).loadMore(),
        ),
        ...bottomSafeAreaSliver(context),
      ],
    );

    final paged = ref.watch(
      mediaBrowseProvider.select((asyncState) => asyncState.value?.paged),
    );
    final resultView = AppFixedHeaderLayout(
      header: MediaBrowseHeader(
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
        _buildMobileSelectionBar(context),
      ],
    );
  }
}
