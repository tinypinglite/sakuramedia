import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_card.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_dialogs.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_filter_panel.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:skeletonizer/skeletonizer.dart';

List<DownloadTaskRowState> _downloadTaskPlaceholders({
  required int count,
  required AppLocalizations l10n,
}) {
  return List<DownloadTaskRowState>.generate(
    count,
    (index) => DownloadTaskRowState(
      task: DownloadTaskDto(
        id: -1 - index,
        clientId: 1,
        movieNumber: 'ABC-${(index + 1).toString().padLeft(3, '0')}',
        name: BoneMock.words(3),
        remoteId: 'download-placeholder-${index + 1}',
        state: 'downloading',
        progress: 0.4,
        importStatus: 'pending',
        importStatusLabel: l10n.downloadImportStatusPending,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        movieTitle: BoneMock.words(3),
      ),
    ),
    growable: false,
  );
}

/// 构建「下载任务」页头部（筛选/操作/多选态）。
Widget buildDownloadTaskHeader({
  required BuildContext context,
  required WidgetRef ref,
  required VoidCallback onManualAdd,
  required SelectionController<int> selection,
}) {
  final header = ref.watch(
    downloadTaskCenterProvider.select((asyncState) {
      final state = asyncState.value;
      return (
        loadedCount: state?.paged.items.length ?? 0,
        filterUpdate:
            state?.paged.filterUpdate ?? const FilterUpdateState.idle(),
        hasItems: state?.paged.items.isNotEmpty ?? false,
        filter: state?.filter ?? DownloadTaskFilterState.initial,
        clientOptions: state?.clientOptions ?? const <DownloadClientOption>[],
      );
    }),
  );
  final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
  final notifier = ref.read(downloadTaskCenterProvider.notifier);
  final spacing = context.appSpacing;

  if (selection.active) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DownloadSelectionHeader(mobile: isMobile, selection: selection),
        AppFilterUpdateBar(
          key: const Key('download-tasks-reloading-indicator'),
          state: header.filterUpdate,
          hasPreviousItems: header.hasItems,
          onRetry: () => unawaited(notifier.retryFilter()),
        ),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  final l10n = AppLocalizations.of(context);
  final summary = downloadTaskFilterSummary(
    header.filter,
    header.clientOptions,
    l10n,
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!isMobile)
        AppGlassListHeader(
          leading: AppGlassFilterPopover(
            panelKey: const Key('download-filter-panel'),
            scrollable: true,
            isDefault: header.filter.isDefault,
            onReset: () => unawaited(
              notifier.applyFilter(DownloadTaskFilterState.initial),
            ),
            resetKey: const Key('download-filter-reset'),
            triggerKey: const Key('download-filter-button'),
            label: summary,
            tooltip: l10n.downloadFilterTitle,
            panelBuilder: (context) => DownloadTaskFilterSections(
              filter: header.filter,
              clientOptions: header.clientOptions,
              onChanged: (next) => unawaited(notifier.applyFilter(next)),
            ),
          ),
          trailing: AppGlassHeaderGroup(
            children: <Widget>[
              AppGlassHeaderButton(
                key: const Key('download-tasks-manual-add'),
                icon: Icons.add_rounded,
                label: l10n.downloadManualAddAction,
                onTap: onManualAdd,
              ),
              AppGlassHeaderButton(
                key: const Key('download-tasks-selection-entry'),
                icon: Icons.check_circle_outline,
                label: l10n.baseSelect,
                enabled: header.loadedCount > 0,
                onTap: header.loadedCount > 0
                    ? selection.enterSelection
                    : () {},
              ),
            ],
          ),
          filterUpdate: header.filterUpdate,
          hasPreviousFilterItems: header.hasItems,
          onRetryFilter: () => unawaited(notifier.retryFilter()),
        )
      else
        AppMobileListHeader(
          leading: AppMobileHeaderText(countLabel: summary),
          actions: <Widget>[
            AppGlassIconButton(
              key: const Key('download-tasks-manual-add'),
              tooltip: l10n.downloadManualAddTitle,
              icon: Icons.add_rounded,
              onPressed: onManualAdd,
            ),
            AppGlassIconButton(
              key: const Key('download-tasks-selection-entry'),
              tooltip: l10n.baseSelect,
              icon: Icons.check_circle_outline,
              onPressed: header.hasItems ? selection.enterSelection : null,
            ),
            AppGlassFilterIconButton(
              key: const Key('mobile-download-filter-button'),
              summary: summary,
              isActive: !header.filter.isDefault,
              onPressed: () => showDownloadTaskFilterDrawer(
                context,
                current: header.filter,
                clientOptions: header.clientOptions,
                onChanged: (next) => unawaited(notifier.applyFilter(next)),
              ),
            ),
          ],
          filterUpdate: header.filterUpdate,
          hasPreviousFilterItems: header.hasItems,
          onRetryFilter: () => unawaited(notifier.retryFilter()),
        ),
      SizedBox(height: spacing.lg),
    ],
  );
}

/// 移动端多选态包一层贴底批量操作条；桌面或非多选态原样返回。
Widget wrapDownloadTaskSelectionBar({
  required BuildContext context,
  required WidgetRef ref,
  required SelectionController<int> selection,
  required Widget child,
}) {
  if (AppPlatformScope.maybeOf(context) != AppPlatform.mobile ||
      !selection.active) {
    return child;
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: child),
      _MobileSelectionBar(selection: selection),
    ],
  );
}

class _DownloadSelectionHeader extends ConsumerWidget {
  const _DownloadSelectionHeader({
    required this.mobile,
    required this.selection,
  });

  final bool mobile;
  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final loadedIds = ref.watch(
      downloadTaskCenterProvider.select(
        (asyncState) =>
            asyncState.value?.paged.items
                .map((row) => row.task.id)
                .toList(growable: false) ??
            const <int>[],
      ),
    );
    final selectionCount = selection.selectedCount;
    final allSelected = selection.isAllSelected(loadedIds);
    final selectAllLabel = allSelected
        ? l10n.downloadSelectionClearAll
        : l10n.downloadSelectionSelectAll(loadedIds.length);
    final onToggleAll = loadedIds.isEmpty
        ? null
        : () => selection.toggleSelectAll(loadedIds);

    if (mobile) {
      return AppMobileSelectionHeader(
        key: const Key('download-tasks-selection-header'),
        selectionLabel: l10n.downloadSelectionCount(selectionCount),
        exitKey: const Key('download-tasks-selection-exit'),
        onExitSelection: selection.exitSelection,
        selectAllKey: const Key('download-tasks-select-all-button'),
        selectAllTooltip: selectAllLabel,
        onToggleAll: onToggleAll,
      );
    }

    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.downloadTaskDelete,
    ]);
    return AppGlassSelectionHeader(
      key: const Key('download-tasks-selection-header'),
      selectionLabel: l10n.downloadSelectionCount(selectionCount),
      countKey: const Key('download-tasks-selection-count'),
      selectAllLabel: selectAllLabel,
      selectAllKey: const Key('download-tasks-select-all-button'),
      onToggleAll: onToggleAll,
      exitKey: const Key('download-tasks-selection-exit'),
      onExitSelection: selection.exitSelection,
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: const Key('download-tasks-batch-delete-button'),
          label: l10n.downloadSelectionDelete(selectionCount),
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          isLoading: submitting,
          onTap: selectionCount > 0 && !submitting
              ? () => unawaited(_deleteSelectedTasks(context, ref, selection))
              : null,
        ),
      ],
    );
  }
}

class _MobileSelectionBar extends ConsumerWidget {
  const _MobileSelectionBar({required this.selection});

  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selectionCount = selection.selectedCount;
    final submitting = watchBatchOperationSubmitting(ref, const [
      BatchOperationType.downloadTaskDelete,
    ]);
    return AppSelectionBottomBar(
      actions: <Widget>[
        AppButton(
          key: const Key('download-tasks-batch-delete-button'),
          label: l10n.downloadSelectionDelete(selectionCount),
          variant: AppButtonVariant.danger,
          icon: const Icon(Icons.delete_outline_rounded),
          isLoading: submitting,
          onPressed: selectionCount > 0 && !submitting
              ? () => unawaited(_deleteSelectedTasks(context, ref, selection))
              : null,
        ),
      ],
    );
  }
}

Future<void> _deleteSelectedTasks(
  BuildContext context,
  WidgetRef ref,
  SelectionController<int> selection,
) async {
  final tasks = ref
      .read(downloadTaskCenterProvider.notifier)
      .loadedTasksByIds(selection.selectedIds);
  if (tasks.isEmpty) return;
  final deleteFiles = await showDownloadTaskDeleteDialog(context, tasks: tasks);
  if (!context.mounted || deleteFiles == null) return;
  final submitted = await submitBatchOperation(
    context,
    ref,
    operation: BatchOperationType.downloadTaskDelete,
    ids: tasks.map((task) => task.id).toList(growable: false),
    deleteFiles: deleteFiles,
  );
  if (context.mounted && submitted) selection.exitSelection();
}

List<Widget> buildDownloadTaskSlivers({
  required VoidCallback onManualAdd,
  required SelectionController<int> selection,
}) {
  return <Widget>[
    _DownloadTasksBodySliver(onManualAdd: onManualAdd, selection: selection),
    PagedLoadMoreFooterSliver(
      topSpacing: PagedFooterSpacing.lg,
      padWhenIdle: true,
      bottomSpacing: PagedFooterSpacing.xl,
      watchFooter: (ref) => ref.watch(
        downloadTaskCenterProvider.select((asyncState) {
          final paged = asyncState.value?.paged;
          if (paged == null ||
              paged.items.isEmpty ||
              (!paged.hasMore && paged.loadMoreErrorMessage == null)) {
            return null;
          }
          return (
            isLoading: paged.isLoadingMore,
            errorMessage: paged.loadMoreErrorMessage,
          );
        }),
      ),
      onLoadMore: (ref) =>
          unawaited(ref.read(downloadTaskCenterProvider.notifier).loadMore()),
    ),
  ];
}

class _DownloadTasksBodySliver extends ConsumerWidget {
  const _DownloadTasksBodySliver({
    required this.onManualAdd,
    required this.selection,
  });

  final VoidCallback onManualAdd;
  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final body = ref.watch(
      downloadTaskCenterProvider.select((asyncState) {
        final state = asyncState.value;
        return (
          isLoading: asyncState.isLoading,
          hasValue: asyncState.hasValue,
          hasError: asyncState.hasError,
          error: asyncState.error,
          ids: state?.paged.items.map((row) => row.task.id).join(','),
          filterUpdate:
              state?.paged.filterUpdate ?? const FilterUpdateState.idle(),
          isEmpty: state?.paged.items.isEmpty ?? true,
          stateFilter:
              state?.filter.stateFilter ?? DownloadTaskStateFilter.downloading,
          hasSearchOrClientFilter:
              (state?.filter.normalizedSearch.isNotEmpty ?? false) ||
              (state?.filter.clientId != null),
        );
      }),
    );

    if (body.isLoading && !body.hasValue) {
      final cardExtent =
          context.appComponentTokens.downloadTaskCardMinHeight +
          context.appSpacing.md;
      final placeholderCount = (MediaQuery.sizeOf(context).height / cardExtent)
          .ceil()
          .clamp(3, 8);
      final placeholders = _downloadTaskPlaceholders(
        count: placeholderCount,
        l10n: AppLocalizations.of(context),
      );
      return AppSkeletonizer.sliver(
        enabled: true,
        child: _buildTaskSliverList(context, placeholders),
      );
    }

    if (body.hasError && !body.hasValue) {
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: AppErrorState(
          title: l10n.baseActionFailed,
          message: apiErrorMessage(
            body.error!,
            fallback: l10n.errorDownloadTaskLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(downloadTaskCenterProvider),
          variant: AppStatePanelVariant.section,
        ),
      );
    }

    final items =
        ref.read(downloadTaskCenterProvider).value?.paged.items ??
        const <DownloadTaskRowState>[];
    if (items.isEmpty) {
      if (body.filterUpdate.hasFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final l10n = AppLocalizations.of(context);
      final hasFilter =
          body.stateFilter != DownloadTaskStateFilter.all ||
          body.hasSearchOrClientFilter;
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: hasFilter ? l10n.downloadEmptyFiltered : l10n.downloadEmpty,
          icon: hasFilter ? Icons.search_off_rounded : Icons.download_outlined,
          onRetry: hasFilter
              ? () => unawaited(
                  ref
                      .read(downloadTaskCenterProvider.notifier)
                      .applyFilter(
                        const DownloadTaskFilterState(
                          stateFilter: DownloadTaskStateFilter.all,
                        ),
                      ),
                )
              : onManualAdd,
          retryLabel: hasFilter
              ? l10n.downloadViewAllTasks
              : l10n.downloadManualAddAction,
          retryKey: hasFilter
              ? const Key('download-empty-view-all')
              : const Key('download-empty-manual-add'),
        ),
      );
    }

    return _buildTaskSliverList(context, items);
  }

  SliverList _buildTaskSliverList(
    BuildContext context,
    List<DownloadTaskRowState> rows,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final isLast = index == rows.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : context.appSpacing.md),
          child: RepaintBoundary(
            child: DownloadTaskCard(row: rows[index], selection: selection),
          ),
        );
      }, childCount: rows.length),
    );
  }
}
