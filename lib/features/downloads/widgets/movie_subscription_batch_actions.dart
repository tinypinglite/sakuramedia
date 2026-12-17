import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_dialogs.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/operations/batch/batch_progress_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum SubscriptionLocalBatchOp { deleteDownloads, retriggerImports }

/// 订阅列表多选态顶栏（桌面含批量动作，移动只留退出与全选）。
class MovieSubscriptionSelectionHeader extends ConsumerWidget {
  const MovieSubscriptionSelectionHeader({
    super.key,
    required this.mobile,
    required this.state,
    required this.selection,
    required this.runningLocalBatch,
    required this.onLocalBatchChanged,
  });

  final bool mobile;
  final MovieSubscriptionManagerState state;
  final SelectionController<String> selection;
  final SubscriptionLocalBatchOp? runningLocalBatch;
  final ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = state.isBatchRunning || runningLocalBatch != null;
    final loadedIds = [for (final item in state.paged.items) item.movieNumber];
    final selectionCount = selection.selectedCount;
    final enabled = !busy && selectionCount > 0;
    final l10n = AppLocalizations.of(context);
    final selectAllLabel = selection.isAllSelected(loadedIds)
        ? l10n.subscriptionSelectionClearAll
        : l10n.subscriptionSelectionSelectAll(loadedIds.length);
    final onToggleAll = busy || loadedIds.isEmpty
        ? null
        : () => selection.toggleSelectAll(loadedIds);

    if (mobile) {
      return AppMobileSelectionHeader(
        key: const Key('movie-subscriptions-selection-header'),
        selectionLabel: l10n.subscriptionSelectionCount(selectionCount),
        onExitSelection: busy ? null : selection.exitSelection,
        selectAllTooltip: selectAllLabel,
        onToggleAll: onToggleAll,
      );
    }

    final status = state.filter.status;
    final selected = selection.selectedIds;
    final selectedResettableCount = state.paged.items
        .where(
          (item) => selected.contains(item.movieNumber) && item.canResetSearch,
        )
        .length;
    final showResetSearch = status == null || status.supportsSearchReset;

    return AppGlassSelectionHeader(
      key: const Key('movie-subscriptions-selection-header'),
      selectionLabel: l10n.subscriptionSelectionCount(selectionCount),
      selectAllLabel: selectAllLabel,
      onToggleAll: onToggleAll,
      onExitSelection: busy ? null : selection.exitSelection,
      actions: <AppGlassSelectionAction>[
        if (showResetSearch)
          AppGlassSelectionAction(
            label: selectedResettableCount > 0
                ? l10n.subscriptionBatchResetSearchWithCount(
                    selectedResettableCount,
                  )
                : l10n.subscriptionActionResetSearch,
            icon: Icons.restart_alt_rounded,
            isLoading: state.isBatchActionRunning(
              MovieSubscriptionBatchAction.resetSearch,
            ),
            onTap: enabled && selectedResettableCount > 0
                ? () => _batchResetSelectedSearches(
                    context,
                    ref,
                    state,
                    selection,
                  )
                : null,
          ),
        AppGlassSelectionAction(
          label: l10n.subscriptionActionRetriggerImport,
          icon: Icons.refresh_rounded,
          onTap: enabled
              ? () => _retriggerSelectedImports(
                  context,
                  ref,
                  state,
                  selection,
                  onLocalBatchChanged,
                )
              : null,
        ),
        AppGlassSelectionAction(
          label: l10n.subscriptionActionDeleteDownloads,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          onTap: enabled
              ? () => _deleteSelectedDownloads(
                  context,
                  ref,
                  selection,
                  onLocalBatchChanged,
                )
              : null,
        ),
        AppGlassSelectionAction(
          label: l10n.subscriptionBatchUnsubscribeWithCount(selectionCount),
          icon: Icons.bookmark_remove_outlined,
          foregroundColor: context.appTextPalette.error,
          onTap: enabled
              ? () => _confirmBatchUnsubscribe(context, ref, state, selection)
              : null,
        ),
      ],
    );
  }
}

/// 移动端贴底批量操作条。
class MovieSubscriptionMobileSelectionBar extends ConsumerWidget {
  const MovieSubscriptionMobileSelectionBar({
    super.key,
    required this.status,
    required this.selection,
    required this.runningLocalBatch,
    required this.onLocalBatchChanged,
  });

  final MovieSubscriptionStatus? status;
  final SelectionController<String> selection;
  final SubscriptionLocalBatchOp? runningLocalBatch;
  final ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentState = ref
        .watch(movieSubscriptionManagerProvider(status))
        .value;
    if (currentState == null) return const SizedBox.shrink();
    final isLocalBatchRunning = runningLocalBatch != null;
    final enabled =
        !currentState.isBatchRunning &&
        !isLocalBatchRunning &&
        selection.selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    final tabStatus = currentState.filter.status;
    final selected = selection.selectedIds;
    final selectedResettableCount = currentState.paged.items
        .where(
          (item) => selected.contains(item.movieNumber) && item.canResetSearch,
        )
        .length;

    Widget buildResetButton() => AppButton(
      key: const Key('movie-subscriptions-batch-reset-search-button'),
      label: l10n.subscriptionActionResetSearch,
      variant: AppButtonVariant.tonal,
      size: AppButtonSize.small,
      isLoading: currentState.isBatchActionRunning(
        MovieSubscriptionBatchAction.resetSearch,
      ),
      onPressed: enabled && selectedResettableCount > 0
          ? () => _batchResetSelectedSearches(
              context,
              ref,
              currentState,
              selection,
            )
          : null,
    );

    Widget buildRetriggerButton() => AppButton(
      key: const Key('movie-subscriptions-batch-retrigger-imports-button'),
      label: l10n.subscriptionActionRetriggerImport,
      variant: AppButtonVariant.tonal,
      size: AppButtonSize.small,
      isLoading: runningLocalBatch == SubscriptionLocalBatchOp.retriggerImports,
      onPressed: enabled
          ? () => _retriggerSelectedImports(
              context,
              ref,
              currentState,
              selection,
              onLocalBatchChanged,
            )
          : null,
    );

    Widget buildDeleteTasksButton() => AppButton(
      key: const Key('movie-subscriptions-batch-delete-downloads-button'),
      label: l10n.subscriptionBatchDeleteTasksLabel,
      variant: AppButtonVariant.danger,
      size: AppButtonSize.small,
      isLoading: runningLocalBatch == SubscriptionLocalBatchOp.deleteDownloads,
      onPressed: enabled
          ? () => _deleteSelectedDownloads(
              context,
              ref,
              selection,
              onLocalBatchChanged,
            )
          : null,
    );

    Widget buildUnsubscribeButton() => AppButton(
      key: const Key('movie-subscriptions-batch-unsubscribe-button'),
      label: l10n.subscriptionActionUnsubscribe,
      variant: AppButtonVariant.danger,
      size: AppButtonSize.small,
      isLoading: currentState.isBatchActionRunning(
        MovieSubscriptionBatchAction.unsubscribe,
      ),
      onPressed: enabled
          ? () =>
                _confirmBatchUnsubscribe(context, ref, currentState, selection)
          : null,
    );

    final actions = switch (tabStatus) {
      null => <Widget>[
        buildResetButton(),
        AppButton(
          key: const Key('movie-subscriptions-batch-more-button'),
          label: l10n.sharedMore,
          variant: AppButtonVariant.tonal,
          size: AppButtonSize.small,
          isLoading: isLocalBatchRunning,
          onPressed: enabled
              ? () => _openMobileMoreBatchActions(
                  context,
                  ref,
                  currentState,
                  selection,
                  onLocalBatchChanged,
                )
              : null,
        ),
        buildUnsubscribeButton(),
      ],
      MovieSubscriptionStatus.exhausted ||
      MovieSubscriptionStatus.failed ||
      MovieSubscriptionStatus.missing => <Widget>[
        buildResetButton(),
        buildDeleteTasksButton(),
        buildUnsubscribeButton(),
      ],
      MovieSubscriptionStatus.importFailed => <Widget>[
        buildRetriggerButton(),
        buildDeleteTasksButton(),
        buildUnsubscribeButton(),
      ],
      MovieSubscriptionStatus.downloading || MovieSubscriptionStatus.imported =>
        <Widget>[buildDeleteTasksButton(), buildUnsubscribeButton()],
      MovieSubscriptionStatus.pending ||
      MovieSubscriptionStatus.unknown => <Widget>[buildUnsubscribeButton()],
    };

    return AppSelectionBottomBar(actions: actions);
  }
}

Future<void> _openMobileMoreBatchActions(
  BuildContext context,
  WidgetRef ref,
  MovieSubscriptionManagerState state,
  SelectionController<String> selection,
  ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged,
) async {
  final l10n = AppLocalizations.of(context);
  final selected = await showAppActionMenu<Future<void> Function()>(
    context: context,
    presentation: AppMenuPresentation.bottomDrawer,
    drawerKey: const Key('movie-subscriptions-batch-more-actions'),
    title: l10n.subscriptionSelectionCount(selection.selectedCount),
    items: <AppMenuItem<Future<void> Function()>>[
      AppMenuItem<Future<void> Function()>(
        key: const Key('movie-subscriptions-batch-retrigger-imports-button'),
        value: () => _retriggerSelectedImports(
          context,
          ref,
          state,
          selection,
          onLocalBatchChanged,
        ),
        icon: Icons.refresh_rounded,
        label: l10n.subscriptionActionRetriggerImport,
        subtitle: l10n.subscriptionActionRetriggerImportSubtitle,
      ),
      AppMenuItem<Future<void> Function()>(
        key: const Key('movie-subscriptions-batch-delete-downloads-button'),
        value: () => _deleteSelectedDownloads(
          context,
          ref,
          selection,
          onLocalBatchChanged,
        ),
        icon: Icons.delete_outline_rounded,
        label: l10n.subscriptionActionDeleteDownloads,
        subtitle: l10n.subscriptionActionDeleteDownloadsSubtitle,
        tone: AppTextTone.error,
      ),
    ],
  );
  if (context.mounted && selected != null) {
    await selected();
  }
}

Future<void> _runWithSelectedTasks(
  BuildContext context,
  WidgetRef ref, {
  required SubscriptionLocalBatchOp op,
  required SelectionController<String> selection,
  required ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged,
  required String Function(AppLocalizations l10n) errorFallback,
  required Future<void> Function(List<List<DownloadTaskDto>> groups) onLoaded,
}) async {
  onLocalBatchChanged(op);
  try {
    final groups = <List<DownloadTaskDto>>[];
    final result = await runLocalBatchOperation<String>(
      context,
      title: AppLocalizations.of(
        context,
      ).subscriptionBatchQueryingDownloadTasks,
      items: selection.selectedIds.toList(),
      action: (number) async {
        groups.add(
          await ref.refresh(movieDownloadTasksProvider(number).future),
        );
      },
    );
    if (!context.mounted) return;
    onLocalBatchChanged(null);
    if (result.failed.isNotEmpty) return;
    await onLoaded(groups);
  } catch (error) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(error, fallback: errorFallback(l10n), l10n: l10n),
        tone: AppToastTone.error,
      );
    }
  } finally {
    if (context.mounted) onLocalBatchChanged(null);
  }
}

Future<void> _deleteSelectedDownloads(
  BuildContext context,
  WidgetRef ref,
  SelectionController<String> selection,
  ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged,
) => _runWithSelectedTasks(
  context,
  ref,
  op: SubscriptionLocalBatchOp.deleteDownloads,
  selection: selection,
  onLocalBatchChanged: onLocalBatchChanged,
  errorFallback: (l10n) => l10n.subscriptionDownloadTasksLoadFailed,
  onLoaded: (groups) async {
    final tasks = [for (final group in groups) ...group];
    if (tasks.isEmpty) {
      showToast(
        AppLocalizations.of(context).subscriptionBatchNoDownloadTasks,
        tone: AppToastTone.warning,
      );
      return;
    }
    final deleteFiles = await showDownloadTaskDeleteDialog(
      context,
      tasks: tasks,
    );
    if (!context.mounted || deleteFiles == null) return;
    await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.downloadTaskDelete,
      ids: [for (final task in tasks) task.id],
      deleteFiles: deleteFiles,
    );
  },
);

Future<void> _retriggerSelectedImports(
  BuildContext context,
  WidgetRef ref,
  MovieSubscriptionManagerState state,
  SelectionController<String> selection,
  ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged,
) => _runWithSelectedTasks(
  context,
  ref,
  op: SubscriptionLocalBatchOp.retriggerImports,
  selection: selection,
  onLocalBatchChanged: onLocalBatchChanged,
  errorFallback: (l10n) => l10n.subscriptionBatchRetriggerSubmitFailed,
  onLoaded: (groups) async {
    final taskIds = <int>[
      for (final tasks in groups)
        if (tasks.where((task) => task.canRetriggerImport).firstOrNull
            case final task?)
          task.id,
    ];
    if (taskIds.isEmpty) {
      showToast(
        AppLocalizations.of(context).subscriptionBatchNoRetriggerTasks,
        tone: AppToastTone.warning,
      );
      return;
    }
    final accepted = await ref
        .read(downloadsApiProvider)
        .triggerDownloadTaskBatchImport(taskIds);
    if (!context.mounted) return;
    ref.invalidate(downloadTaskCenterProvider);
    await ref
        .read(movieSubscriptionManagerProvider(state.filter.status).notifier)
        .refresh();
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      final skipped = accepted.skippedTaskIds.length;
      showToast(
        skipped > 0
            ? l10n.subscriptionBatchRetriggerSubmittedSkipped(
                accepted.acceptedCount,
                skipped,
              )
            : l10n.subscriptionBatchRetriggerSubmitted(accepted.acceptedCount),
        tone: AppToastTone.warning,
      );
    }
  },
);

Future<void> _confirmBatchUnsubscribe(
  BuildContext context,
  WidgetRef ref,
  MovieSubscriptionManagerState state,
  SelectionController<String> selection,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showAppConfirmDialog(
    context,
    dialogKey: const Key('movie-subscriptions-batch-unsubscribe-dialog'),
    title: l10n.subscriptionBatchUnsubscribeConfirmTitle(
      selection.selectedCount,
    ),
    message: l10n.subscriptionBatchUnsubscribeConfirmMessage,
    confirmLabel: l10n.subscriptionActionUnsubscribe,
    danger: true,
  );
  if (!confirmed) return;

  final result = await ref
      .read(movieSubscriptionManagerProvider(state.filter.status).notifier)
      .batchUnsubscribe(movieNumbers: selection.selectedIds);
  if (!context.mounted) return;
  selection.replaceSelected(result.allSkippedNumbers);
  await showMovieSubscriptionBatchFeedback(context, result, subscribe: false);
}

Future<void> _batchResetSelectedSearches(
  BuildContext context,
  WidgetRef ref,
  MovieSubscriptionManagerState state,
  SelectionController<String> selection,
) async {
  final selected = selection.selectedIds;
  final resettableNumbers = [
    for (final item in state.paged.items)
      if (selected.contains(item.movieNumber) && item.canResetSearch)
        item.movieNumber,
  ];
  if (resettableNumbers.isEmpty) {
    showToast(
      AppLocalizations.of(context).subscriptionBatchNoResettableItems,
      tone: AppToastTone.warning,
    );
    return;
  }

  final result = await ref
      .read(movieSubscriptionManagerProvider(state.filter.status).notifier)
      .batchResetSearch(movieNumbers: resettableNumbers);
  if (!context.mounted) return;
  if (result.hasError) {
    showToast(result.errorMessage!, tone: AppToastTone.error);
    return;
  }
  if (result.affectedCount == 0) {
    showToast(
      AppLocalizations.of(context).subscriptionBatchNoResettableItems,
      tone: AppToastTone.warning,
    );
    return;
  }
  selection.exitSelection();
  showToast(
    AppLocalizations.of(
      context,
    ).subscriptionResetSearchBatchSuccess(result.affectedCount),
    tone: AppToastTone.success,
  );
}

/// 「已放弃 / 查询出错」标签页的一键全量重置确认弹窗与执行。
Future<void> confirmResetAllSubscriptionsByStatus(
  BuildContext context,
  WidgetRef ref, {
  required MovieSubscriptionStatus status,
  required int count,
}) async {
  final l10n = AppLocalizations.of(context);
  final (title, message) = switch (status) {
    MovieSubscriptionStatus.failed => (
      l10n.subscriptionResetAllFailedConfirmTitle,
      l10n.subscriptionResetAllFailedConfirmMessage(count),
    ),
    _ => (
      l10n.subscriptionResetAllExhaustedConfirmTitle,
      l10n.subscriptionResetAllExhaustedConfirmMessage(count),
    ),
  };
  final confirmed = await showAppConfirmDialog(
    context,
    dialogKey: const Key('movie-subscriptions-reset-all-dialog'),
    title: title,
    message: message,
    confirmLabel: l10n.subscriptionResetAllConfirmLabel,
  );
  if (!confirmed || !context.mounted) return;

  final result = await ref
      .read(movieSubscriptionManagerProvider(status).notifier)
      .resetAllByStatus(status);
  if (!context.mounted) return;
  if (result.hasError) {
    showToast(result.errorMessage!, tone: AppToastTone.error);
    return;
  }
  showToast(
    l10n.subscriptionResetSearchBatchSuccess(result.affectedCount),
    tone: AppToastTone.success,
  );
}
