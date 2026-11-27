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
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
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
  );
}

/// 构建「下载任务」页头部（筛选/操作/多选态）。
Widget buildDownloadTaskHeader({
  required BuildContext context,
  required WidgetRef ref,
  required VoidCallback onManualAdd,
  required SelectionController<int> selection,
}) {
  final state = ref.watch(downloadTaskCenterProvider).value;
  final filterUpdate =
      state?.paged.filterUpdate ?? const FilterUpdateState.idle();
  final hasItems = state?.paged.items.isNotEmpty ?? false;
  final filter = state?.filter ?? DownloadTaskFilterState.initial;
  final clientOptions = state?.clientOptions ?? const <DownloadClientOption>[];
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
          state: filterUpdate,
          hasPreviousItems: hasItems,
          onRetry: notifier.retryFilter,
        ),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  final l10n = AppLocalizations.of(context);
  final summary = downloadTaskFilterSummary(filter, clientOptions, l10n);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!isMobile)
        AppGlassListHeader(
          leading: AppGlassFilterPopover(
            panelKey: const Key('download-filter-panel'),
            scrollable: true,
            isDefault: filter.isDefault,
            onReset: () =>
                notifier.applyFilter(DownloadTaskFilterState.initial),
            resetKey: const Key('download-filter-reset'),
            triggerKey: const Key('download-filter-button'),
            label: summary,
            tooltip: l10n.downloadFilterTitle,
            panelBuilder: (context) => DownloadTaskFilterSections(
              filter: filter,
              clientOptions: clientOptions,
              onChanged: notifier.applyFilter,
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
                enabled: hasItems,
                onTap: hasItems ? selection.enterSelection : () {},
              ),
            ],
          ),
          filterUpdate: filterUpdate,
          hasPreviousFilterItems: hasItems,
          onRetryFilter: notifier.retryFilter,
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
              onPressed: hasItems ? selection.enterSelection : null,
            ),
            AppGlassFilterIconButton(
              key: const Key('mobile-download-filter-button'),
              summary: summary,
              isActive: !filter.isDefault,
              onPressed: () => showDownloadTaskFilterDrawer(
                context,
                current: filter,
                clientOptions: clientOptions,
                onChanged: notifier.applyFilter,
              ),
            ),
          ],
          filterUpdate: filterUpdate,
          hasPreviousFilterItems: hasItems,
          onRetryFilter: notifier.retryFilter,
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
    final items =
        ref.watch(downloadTaskCenterProvider).value?.paged.items ??
        const <DownloadTaskRowState>[];
    final loadedIds = [for (final row in items) row.task.id];
    final selectionCount = selection.selectedCount;
    final selectAllLabel = selection.isAllSelected(loadedIds)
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
              ? () => _deleteSelectedTasks(context, ref, selection)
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
              ? () => _deleteSelectedTasks(context, ref, selection)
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
    ids: [for (final task in tasks) task.id],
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
        downloadTaskCenterProvider.select(
          (asyncState) => pagedLoadMoreFooterSnapshot(asyncState.value?.paged),
        ),
      ),
      onLoadMore: (ref) =>
          ref.read(downloadTaskCenterProvider.notifier).loadMore(),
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
    final asyncState = ref.watch(downloadTaskCenterProvider);
    final state = asyncState.value;

    if (asyncState.isLoading && state == null) {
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

    if (asyncState.hasError && state == null) {
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: AppErrorState(
          title: l10n.baseActionFailed,
          message: apiErrorMessage(
            asyncState.error!,
            fallback: l10n.errorDownloadTaskLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(downloadTaskCenterProvider),
          variant: AppStatePanelVariant.section,
        ),
      );
    }

    final items = state?.paged.items ?? const <DownloadTaskRowState>[];
    if (items.isEmpty) {
      if (state?.paged.filterUpdate.hasFailed ?? false) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final filter = state?.filter ?? DownloadTaskFilterState.initial;
      final l10n = AppLocalizations.of(context);
      final hasFilter =
          filter.stateFilter != DownloadTaskStateFilter.all ||
          filter.normalizedSearch.isNotEmpty ||
          filter.clientId != null;
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: hasFilter ? l10n.downloadEmptyFiltered : l10n.downloadEmpty,
          icon: hasFilter ? Icons.search_off_rounded : Icons.download_outlined,
          onRetry: hasFilter
              ? () => ref
                    .read(downloadTaskCenterProvider.notifier)
                    .applyFilter(
                      const DownloadTaskFilterState(
                        stateFilter: DownloadTaskStateFilter.all,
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

    return _buildTaskSliverList(
      context,
      items,
      clientNames: state?.clientNames,
      pendingTaskIds: state?.pendingActionTaskIds,
    );
  }

  SliverList _buildTaskSliverList(
    BuildContext context,
    List<DownloadTaskRowState> rows, {
    Map<int, String>? clientNames,
    Set<int>? pendingTaskIds,
  }) {
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final row = rows[index];
        final isLast = index == rows.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : context.appSpacing.md),
          child: RepaintBoundary(
            child: DownloadTaskCard(
              row: row,
              selection: selection,
              clientName: clientNames?[row.task.clientId],
              isPending: pendingTaskIds?.contains(row.task.id) ?? false,
            ),
          ),
        );
      }, childCount: rows.length),
    );
  }
}
