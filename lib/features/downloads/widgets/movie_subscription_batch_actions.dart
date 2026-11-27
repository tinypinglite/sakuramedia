import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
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
        exitKey: const Key('movie-subscriptions-selection-exit'),
        onExitSelection: busy ? null : selection.exitSelection,
        selectAllKey: const Key('movie-subscriptions-select-all-button'),
        selectAllTooltip: selectAllLabel,
        onToggleAll: onToggleAll,
      );
    }

    return AppGlassSelectionHeader(
      key: const Key('movie-subscriptions-selection-header'),
      selectionLabel: l10n.subscriptionSelectionCount(selectionCount),
      countKey: const Key('movie-subscriptions-selection-count'),
      selectAllLabel: selectAllLabel,
      selectAllKey: const Key('movie-subscriptions-select-all-button'),
      onToggleAll: onToggleAll,
      exitKey: const Key('movie-subscriptions-selection-exit'),
      onExitSelection: busy ? null : selection.exitSelection,
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          key: const Key('movie-subscriptions-batch-retrigger-imports-button'),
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
          key: const Key('movie-subscriptions-batch-delete-downloads-button'),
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
          key: const Key('movie-subscriptions-batch-unsubscribe-button'),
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
    required this.state,
    required this.selection,
    required this.runningLocalBatch,
    required this.onLocalBatchChanged,
  });

  final MovieSubscriptionManagerState? state;
  final SelectionController<String> selection;
  final SubscriptionLocalBatchOp? runningLocalBatch;
  final ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentState = state;
    if (currentState == null) return const SizedBox.shrink();
    final enabled =
        !currentState.isBatchRunning &&
        runningLocalBatch == null &&
        selection.selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    return AppSelectionBottomBar(
      actions: <Widget>[
        AppButton(
          key: const Key('movie-subscriptions-batch-retrigger-imports-button'),
          label: l10n.subscriptionActionRetriggerImport,
          isLoading:
              runningLocalBatch == SubscriptionLocalBatchOp.retriggerImports,
          onPressed: enabled
              ? () => _retriggerSelectedImports(
                  context,
                  ref,
                  currentState,
                  selection,
                  onLocalBatchChanged,
                )
              : null,
        ),
        AppButton(
          key: const Key('movie-subscriptions-batch-delete-downloads-button'),
          label: l10n.subscriptionBatchDeleteTasksLabel,
          variant: AppButtonVariant.danger,
          isLoading:
              runningLocalBatch == SubscriptionLocalBatchOp.deleteDownloads,
          onPressed: enabled
              ? () => _deleteSelectedDownloads(
                  context,
                  ref,
                  selection,
                  onLocalBatchChanged,
                )
              : null,
        ),
        AppButton(
          key: const Key('movie-subscriptions-batch-unsubscribe-button'),
          label: l10n.subscriptionActionUnsubscribe,
          variant: AppButtonVariant.danger,
          isLoading: currentState.isBatchActionRunning(
            MovieSubscriptionBatchAction.unsubscribe,
          ),
          onPressed: enabled
              ? () => _confirmBatchUnsubscribe(
                  context,
                  ref,
                  currentState,
                  selection,
                )
              : null,
        ),
      ],
    );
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
