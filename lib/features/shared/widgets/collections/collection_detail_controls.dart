import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

/// 将合集名称同步到移动端二级页壳标题；首次拿到非空名称或改名后触发。
void syncMobileSubpageTitle(BuildContext context, String? rawName) {
  final name = rawName?.trim() ?? '';
  if (name.isEmpty) return;
  final notifier = AppMobileSubpageTitle.read(context);
  if (notifier == null || notifier.value == name) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) notifier.value = name;
  });
}

/// 移动端合集/总览页多选底部批量栏：支持「加入合集 / 移出（可选） / 删除」。
class CollectionBatchBottomBar extends StatelessWidget {
  const CollectionBatchBottomBar({
    super.key,
    required this.enabled,
    this.submitting = false,
    required this.addToCollectionLabel,
    required this.onAddToCollection,
    this.removeLabel,
    this.onRemove,
    required this.deleteLabel,
    required this.onDelete,
  });

  final bool enabled;
  final bool submitting;
  final String addToCollectionLabel;
  final VoidCallback onAddToCollection;
  final String? removeLabel;
  final VoidCallback? onRemove;
  final String deleteLabel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppSelectionBottomBar(
      actions: [
        AppButton(
          label: addToCollectionLabel,
          variant: AppButtonVariant.secondary,
          isLoading: submitting,
          onPressed: enabled ? onAddToCollection : null,
        ),
        if (removeLabel != null && onRemove != null)
          AppButton(
            label: removeLabel!,
            variant: AppButtonVariant.secondary,
            isLoading: submitting,
            onPressed: enabled ? onRemove : null,
          ),
        AppButton(
          label: deleteLabel,
          variant: AppButtonVariant.danger,
          isLoading: submitting,
          onPressed: enabled ? onDelete : null,
        ),
      ],
    );
  }
}

/// 提交合集或总览页批量任务；成功提交后执行 [onSubmitted]（通常为退出多选）。
Future<void> submitCollectionBatch({
  required BuildContext context,
  required WidgetRef ref,
  required BatchOperationType operation,
  required List<int> ids,
  int? targetCollectionId,
  VoidCallback? onSubmitted,
}) async {
  final submitted = await submitBatchOperation(
    context,
    ref,
    operation: operation,
    targetCollectionId: targetCollectionId,
    ids: ids,
  );
  if (context.mounted && submitted) onSubmitted?.call();
}

/// 危险批量动作（移出合集 / 批量删除）统一二次确认后再提交。
Future<void> confirmAndSubmitCollectionBatch({
  required BuildContext context,
  required WidgetRef ref,
  required List<int> ids,
  required String title,
  required String message,
  required String confirmLabel,
  required String failureFallback,
  required BatchOperationType operation,
  int? targetCollectionId,
  VoidCallback? onSubmitted,
}) async {
  if (ids.isEmpty) return;
  final confirmed = await showAppConfirmDialog(
    context,
    title: title,
    message: message,
    danger: true,
    confirmLabel: confirmLabel,
    failureFallback: failureFallback,
  );
  if (!context.mounted || !confirmed) return;
  await submitCollectionBatch(
    context: context,
    ref: ref,
    operation: operation,
    targetCollectionId: targetCollectionId,
    ids: ids,
    onSubmitted: onSubmitted,
  );
}

/// 执行单条合集变更请求，并在挂载状态下统一提示成功或接口错误 Toast。
Future<void> runCollectionMutationWithToast({
  required BuildContext context,
  required Future<void> Function() action,
  required String successMessage,
  required String errorFallback,
  VoidCallback? onSuccess,
}) async {
  try {
    await action();
    if (!context.mounted) return;
    onSuccess?.call();
    showToast(successMessage, tone: AppToastTone.success);
  } catch (error) {
    if (!context.mounted) return;
    showToast(
      apiErrorMessage(
        error,
        fallback: errorFallback,
        l10n: AppLocalizations.of(context),
      ),
      tone: AppToastTone.error,
    );
  }
}
