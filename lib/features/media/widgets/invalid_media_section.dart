import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/invalid_media_provider.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_list_item_card.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/media/widgets/media_row_action_flow.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/load_all_pages_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/multi_select_state_mixin.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

/// 「失效媒体」列表：普通态点击打开媒体操作弹层，支持单项与批量删除。
class InvalidMediaSection extends ConsumerStatefulWidget {
  const InvalidMediaSection({
    super.key,
    required this.scrollController,
    required this.onRefresh,
    this.refreshError,
    this.onOpenMovieDetail,
    this.mobile = false,
  });

  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final String? refreshError;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;
  final bool mobile;

  @override
  ConsumerState<InvalidMediaSection> createState() =>
      _InvalidMediaSectionState();
}

class _InvalidMediaSectionState extends ConsumerState<InvalidMediaSection>
    with MultiSelectStateMixin<InvalidMediaSection, int> {
  @override
  List<int> get selectionOrderedIds => [
    for (final item
        in ref.read(invalidMediaProvider).value?.paged.items ??
            const <InvalidMediaDto>[])
      item.id,
  ];

  Future<void> _batchDelete(List<int> mediaIds) async {
    if (mediaIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: const Key('invalid-media-batch-delete-dialog'),
      title: l10n.mediaListInvalidBatchDeleteTitle,
      message: l10n.mediaListInvalidBatchDeleteMessage(mediaIds.length),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaDelete,
      ids: mediaIds,
    );
    if (!mounted) return;
    if (submitted) exitSelection();
  }

  Future<void> _deleteItem(InvalidMediaDto item) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListInvalidDeleteTitle,
      message: l10n.mediaListInvalidDeleteMessage(item.displayTitle(l10n)),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: const Key('invalid-media-delete-confirm-dialog'),
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(invalidMediaProvider.notifier)
          .deleteInvalidMedia(mediaId: item.id);
      if (mounted) {
        showToast(l10n.mediaListInvalidDeleted, tone: AppToastTone.success);
      }
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListInvalidDeleteFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    }
  }

  Future<void> _openLoadAll() {
    final l10n = AppLocalizations.of(context);
    final paged = ref.read(invalidMediaProvider).value?.paged;
    return showLoadAllPagesDialog(
      context,
      title: l10n.mediaListInvalidLoadAllTitle,
      initialLoadedCount: paged?.items.length ?? 0,
      initialTotal: paged?.total ?? 0,
      run: ({required onProgress, required isCancelled}) => ref
          .read(invalidMediaProvider.notifier)
          .loadAllPages(onProgress: onProgress, isCancelled: isCancelled),
    );
  }

  Widget _buildHeader() {
    return Consumer(
      builder: (context, ref, _) {
        final l10n = AppLocalizations.of(context);
        final state = ref.watch(
          invalidMediaProvider.select((asyncState) {
            final paged = asyncState.value?.paged;
            return (
              ids: [
                for (final item in paged?.items ?? const <InvalidMediaDto>[])
                  item.id,
              ],
              total: paged?.total ?? 0,
              hasMore: paged?.hasMore ?? false,
              isFilterIdle: paged?.filterUpdate.isIdle ?? true,
              isInitialLoading: asyncState.isLoading && !asyncState.hasValue,
            );
          }),
        );
        final loadedIds = state.ids;
        final allSelected = isCappedAllSelected(selectionController, loadedIds);
        final selectAllLabel = allSelected
            ? l10n.sharedClearSelectAll
            : l10n.sharedSelectAllWithCount(
                math.min(loadedIds.length, maxBatchItems),
              );
        final onToggleAll = loadedIds.isEmpty
            ? null
            : () => toggleCappedSelectAll(
                context,
                selectionController,
                loadedIds,
              );
        final canLoadAll =
            state.hasMore && state.isFilterIdle && !state.isInitialLoading;

        if (selectionMode) {
          final submitting = watchBatchOperationSubmitting(ref, const [
            BatchOperationType.mediaDelete,
          ]);
          if (widget.mobile) {
            return AppMobileSelectionHeader(
              key: const Key('invalid-media-selection-header'),
              selectionLabel: l10n.mediaListSelectedItems(selectedCount),
              onExitSelection: submitting ? null : exitSelection,
              selectAllTooltip: selectAllLabel,
              onToggleAll: submitting ? null : onToggleAll,
              extraActions: <Widget>[
                if (canLoadAll)
                  AppGlassIconButton(
                    tooltip: l10n.sharedLoadAllWithProgress(
                      loadedIds.length,
                      state.total,
                    ),
                    icon: Icons.keyboard_double_arrow_down_rounded,
                    onPressed: submitting ? null : _openLoadAll,
                  ),
              ],
            );
          }
          return AppGlassSelectionHeader(
            selectionLabel: l10n.mediaListSelectedRecords(selectedCount),
            selectAllLabel: selectAllLabel,
            onToggleAll: submitting ? null : onToggleAll,
            onExitSelection: submitting ? null : exitSelection,
            leadingActions: <AppGlassSelectionAction>[
              if (canLoadAll)
                AppGlassSelectionAction(
                  label: l10n.sharedLoadAllWithProgress(
                    loadedIds.length,
                    state.total,
                  ),
                  tooltip: l10n.sharedLoadAllTooltip,
                  icon: Icons.keyboard_double_arrow_down_rounded,
                  onTap: submitting ? null : _openLoadAll,
                ),
            ],
            actions: <AppGlassSelectionAction>[
              AppGlassSelectionAction(
                label: l10n.mediaListBatchDelete(selectedCount),
                icon: Icons.delete_outline_rounded,
                foregroundColor: context.appTextPalette.error,
                onTap: selectedCount == 0 || submitting
                    ? null
                    : () => _batchDelete(selectedIds.toList()),
              ),
            ],
          );
        }

        final canEnterSelection =
            loadedIds.isNotEmpty && !state.isInitialLoading;
        final refreshLabel = state.isInitialLoading
            ? l10n.mediaListRefreshing
            : l10n.commonRefresh;
        final header = widget.mobile
            ? AppMobileListHeader(
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AppGlassIconButton(
                      key: const Key('invalid-media-enter-selection-button'),
                      tooltip: l10n.mediaListEnterSelection,
                      icon: Icons.check_circle_outline,
                      onPressed: canEnterSelection ? enterSelection : null,
                    ),
                    SizedBox(width: context.appSpacing.xs),
                    AppGlassIconButton(
                      key: const Key('invalid-media-refresh-button'),
                      tooltip: refreshLabel,
                      icon: Icons.refresh_rounded,
                      onPressed: state.isInitialLoading
                          ? null
                          : widget.onRefresh,
                    ),
                  ],
                ),
              )
            : AppGlassListHeader(
                trailingMeta: !state.isInitialLoading && state.total > 0
                    ? AppGlassHeaderMetaText(
                        label: l10n.mediaListTotalItems(state.total),
                      )
                    : null,
                trailing: AppGlassHeaderGroup(
                  children: <Widget>[
                    if (canLoadAll)
                      AppGlassHeaderButton(
                        icon: Icons.keyboard_double_arrow_down_rounded,
                        label: l10n.sharedLoadAllWithProgress(
                          loadedIds.length,
                          state.total,
                        ),
                        tooltip: l10n.sharedLoadAllTooltip,
                        onTap: _openLoadAll,
                      ),
                    AppGlassHeaderButton(
                      key: const Key('invalid-media-enter-selection-button'),
                      icon: Icons.check_circle_outline,
                      label: l10n.mediaListEnterSelection,
                      enabled: canEnterSelection,
                      onTap: canEnterSelection ? enterSelection : () {},
                    ),
                    AppGlassHeaderButton(
                      key: const Key('invalid-media-refresh-button'),
                      icon: Icons.refresh_rounded,
                      label: refreshLabel,
                      enabled: !state.isInitialLoading,
                      onTap: state.isInitialLoading ? () {} : widget.onRefresh,
                    ),
                  ],
                ),
              );
        if (widget.refreshError == null) return header;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Padding(
              padding: EdgeInsets.only(top: context.appSpacing.sm),
              child: AppInlineErrorBanner(
                message: widget.refreshError!,
                onRetry: widget.onRefresh,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRow(
    BuildContext context,
    InvalidMediaDto item, {
    required Map<int, MediaLibraryDto> librariesById,
    required int? deletingId,
    required bool interactive,
  }) {
    final mediaItem = _toMediaListItem(item);
    return MediaListItemCard(
      item: mediaItem,
      library: item.libraryId == null ? null : librariesById[item.libraryId],
      mobile: widget.mobile,
      selected: interactive && selectedIds.contains(item.id),
      selectionMode: interactive && selectionMode,
      onTap: interactive
          ? SelectionInteraction.tap(
              active: selectionMode,
              onGesture: (gesture) =>
                  handleSelectTap(item.id, gesture: gesture),
              onNormalTap: () => openMediaRowActions(
                context,
                ref,
                mediaItem,
                mobile: widget.mobile,
                onOpenMovieDetail: widget.onOpenMovieDetail,
                previewWhenNoActions: true,
              ),
            )
          : () {},
      onLongPress: interactive && widget.mobile && !selectionMode
          ? () => enterSelection(initial: item.id)
          : null,
      showUpdatedAt: !widget.mobile,
      statusMessage: item.displayInvalidReason(AppLocalizations.of(context)),
      actions: MediaListItemActions(
        onDelete: !interactive || selectionMode
            ? null
            : () => _deleteItem(item),
        isDeleting: interactive && deletingId == item.id,
        canDelete: deletingId == null,
      ),
    );
  }

  Widget _buildBodySliver() {
    return Consumer(
      builder: (context, ref, _) {
        final l10n = AppLocalizations.of(context);
        final asyncPaged = ref.watch(
          invalidMediaProvider.select(
            (asyncState) => asyncState.whenData(
              (state) => withoutLoadMoreStatus(state.paged),
            ),
          ),
        );
        final deletingId = ref.watch(
          invalidMediaProvider.select(
            (asyncState) => asyncState.value?.deletingMediaId,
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
          PagedListState<InvalidMediaDto>,
          InvalidMediaDto
        >(
          asyncState: asyncPaged,
          pagedOf: (state) => state,
          itemSpacing: context.appSpacing.md,
          initialErrorMessage: l10n.errorInvalidMediaLoadFailed,
          emptyMessage: l10n.mediaListInvalidEmpty,
          skeletonBuilder: (context) {
            final placeholders = invalidMediaPlaceholders();
            return AppSkeletonizer(
              enabled: true,
              child: Column(
                children: [
                  for (var index = 0; index < placeholders.length; index++) ...[
                    if (index > 0) SizedBox(height: context.appSpacing.md),
                    _buildRow(
                      context,
                      placeholders[index],
                      librariesById: librariesById,
                      deletingId: null,
                      interactive: false,
                    ),
                  ],
                ],
              ),
            );
          },
          onReload: () => ref.read(invalidMediaProvider.notifier).reload(),
          onLoadMore: () => ref.read(invalidMediaProvider.notifier).loadMore(),
          itemBuilder: (context, item, _) => _buildRow(
            context,
            item,
            librariesById: librariesById,
            deletingId: deletingId,
            interactive: true,
          ),
          showLoadMoreFooter: false,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final content = AppFixedHeaderLayout(
      header: _buildHeader(),
      headerBottomSpacing: context.appSpacing.lg,
      child: CustomScrollView(
        key: const Key('invalid-media-scroll-view'),
        controller: widget.scrollController,
        slivers: [
          _buildBodySliver(),
          PagedLoadMoreFooterSliver(
            watchFooter: (ref) => ref.watch(
              invalidMediaProvider.select(
                (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
              ),
            ),
            onLoadMore: (ref) =>
                ref.read(invalidMediaProvider.notifier).loadMore(),
          ),
          SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.xxl)),
          ...bottomSafeAreaSliver(context),
        ],
      ),
    );

    if (!widget.mobile || !selectionMode) return content;
    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.mediaDelete,
    ]);
    return Column(
      children: [
        Expanded(child: content),
        AppSelectionBottomBar(
          leading: Text(
            l10n.mediaListSelectedItems(selectedCount),
            key: const Key('invalid-media-bottom-selection-count'),
            style: context.appText.bodyBold,
          ),
          actions: [
            AppButton(
              key: const Key('invalid-media-batch-delete-button'),
              label: l10n.commonDelete,
              variant: AppButtonVariant.danger,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: selectedCount == 0 || submitting
                  ? null
                  : () => _batchDelete(selectedIds.toList()),
            ),
          ],
        ),
      ],
    );
  }
}

MediaListItemDto _toMediaListItem(InvalidMediaDto item) {
  final kind = item.videoItemId != null
      ? MediaListItemKind.video
      : item.movieNumber != null
      ? MediaListItemKind.jav
      : MediaListItemKind.unknown;
  return MediaListItemDto(
    id: item.id,
    kind: kind,
    movieNumber: item.movieNumber,
    videoItemId: item.videoItemId,
    title: item.movieTitle,
    coverImage: item.coverImage,
    thinCoverImage: item.thinCoverImage,
    libraryId: item.libraryId,
    libraryName: item.libraryName,
    fileName: item.fileName,
    fileSizeBytes: item.fileSizeBytes,
    durationSeconds: 0,
    valid: false,
    createdAt: null,
    updatedAt: item.updatedAt,
  );
}
