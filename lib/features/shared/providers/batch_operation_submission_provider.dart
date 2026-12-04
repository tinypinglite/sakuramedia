import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';

/// 在途批量操作的登记表（键 = 操作类型 + 目标合集 + 整批 id）。
///
/// 1. [submitBatchOperation] 用它拦截同一批操作的重复提交；
/// 2. 各页批量按钮 watch 它，在提交期间禁用按钮。
class BatchOperationSubmission extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// 登记一批操作开始提交；同一批已在提交中时返回 false。
  bool begin(String key) {
    if (state.contains(key)) {
      return false;
    }
    state = {...state, key};
    return true;
  }

  void end(String key) {
    if (!state.contains(key)) {
      return;
    }
    state = {...state}..remove(key);
  }
}

final batchOperationSubmissionProvider =
    NotifierProvider<BatchOperationSubmission, Set<String>>(
      BatchOperationSubmission.new,
    );

/// 提交去重键：操作类型 + 目标合集 + 整批 id 完全一致才算同一批。
String batchOperationSubmissionKey({
  required BatchOperationType operation,
  required List<int> ids,
  int? targetCollectionId,
}) {
  return '${operation.wireValue}|${targetCollectionId ?? ''}|${ids.join(',')}';
}

/// [keys] 中是否有任一给定操作类型的在途提交（纯函数，供 select 用）。
bool isBatchOperationSubmitting(
  Set<String> keys,
  Iterable<BatchOperationType> operations,
) => operations.any((operation) {
  final prefix = '${operation.wireValue}|';
  return keys.any((key) => key.startsWith(prefix));
});

/// 页面侧便捷入口：watch 给定操作类型是否有在途提交，用于禁用批量按钮。
bool watchBatchOperationSubmitting(
  WidgetRef ref,
  Iterable<BatchOperationType> operations,
) {
  return ref.watch(
    batchOperationSubmissionProvider.select(
      (keys) => isBatchOperationSubmitting(keys, operations),
    ),
  );
}

String _batchOperationLabel(
  BatchOperationType operation,
  AppLocalizations l10n,
) => switch (operation) {
  BatchOperationType.mediaDelete => l10n.sharedBatchDeleteMedia,
  BatchOperationType.clipDelete => l10n.sharedBatchDeleteClip,
  BatchOperationType.mediaPointDelete => l10n.sharedBatchDeleteMoment,
  BatchOperationType.videoDelete => l10n.sharedBatchDeleteVideo,
  BatchOperationType.clipCollectionAdd => l10n.sharedBatchAddClipsToCollection,
  BatchOperationType.clipCollectionRemove =>
    l10n.sharedBatchRemoveClipsFromCollection,
  BatchOperationType.momentCollectionAdd =>
    l10n.sharedBatchAddMomentsToCollection,
  BatchOperationType.momentCollectionRemove =>
    l10n.sharedBatchRemoveMomentsFromCollection,
  BatchOperationType.videoCollectionAdd =>
    l10n.sharedBatchAddVideosToCollection,
  BatchOperationType.videoCollectionRemove =>
    l10n.sharedBatchRemoveVideosFromCollection,
  BatchOperationType.downloadTaskDelete => l10n.sharedBatchDeleteDownloadTask,
};

/// 把整批操作提交给后端任务队列；成功与失败都只发一条 toast。
///
/// 返回是否提交成功，调用方据此决定是否退出多选态。
/// 同一批操作（类型 + 目标合集 + id 列表一致）在途期间重复调用会被拒绝。
Future<bool> submitBatchOperation(
  BuildContext context,
  WidgetRef ref, {
  required BatchOperationType operation,
  required List<int> ids,
  int? targetCollectionId,
  bool deleteFiles = false,
}) async {
  final l10n = ref.read(appLocalizationsProvider);
  final label = _batchOperationLabel(operation, l10n);
  if (ids.length > maxBatchItems) {
    if (context.mounted) {
      showToast(
        l10n.sharedBatchTooManyItems(label, maxBatchItems, ids.length),
        tone: AppToastTone.warning,
      );
    }
    return false;
  }
  final submissionKey = batchOperationSubmissionKey(
    operation: operation,
    ids: ids,
    targetCollectionId: targetCollectionId,
  );
  final submissions = ref.read(batchOperationSubmissionProvider.notifier);
  if (!submissions.begin(submissionKey)) {
    if (context.mounted) {
      showToast(l10n.sharedBatchSubmitting(label), tone: AppToastTone.info);
    }
    return false;
  }
  try {
    await ref
        .read(batchOperationsApiProvider)
        .submit(
          operation: operation,
          ids: ids,
          targetCollectionId: targetCollectionId,
          deleteFiles: deleteFiles,
        );
  } catch (error) {
    if (context.mounted) {
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.sharedBatchSubmitFailed(label),
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
    return false;
  } finally {
    submissions.end(submissionKey);
  }
  if (context.mounted) {
    showToast(
      l10n.sharedBatchSubmitted(label, ids.length),
      tone: AppToastTone.success,
    );
  }
  return true;
}

/// 已加载条目是否已全选（超过 [limit] 时仅看前 [limit] 条是否全部在选中集合内）。
bool isCappedAllSelected<ID>(
  SelectionController<ID> selection,
  List<ID> loadedIds, {
  int limit = maxBatchItems,
}) {
  if (loadedIds.isEmpty) {
    return false;
  }
  final targetCount = loadedIds.length > limit ? limit : loadedIds.length;
  return loadedIds.take(targetCount).every(selection.isSelected);
}

/// 切换「全选」：未超 [limit] 时常规全选/清空；超过 [limit] 时仅选前 [limit] 条并提示上限。
void toggleCappedSelectAll<ID>(
  BuildContext context,
  SelectionController<ID> selection,
  List<ID> loadedIds, {
  int limit = maxBatchItems,
}) {
  if (loadedIds.isEmpty) {
    return;
  }
  if (loadedIds.length <= limit) {
    selection.toggleSelectAll(loadedIds);
    return;
  }
  final capped = loadedIds.sublist(0, limit);
  if (selection.isAllSelected(capped)) {
    selection.clearSelection();
    return;
  }
  selection.replaceSelected(capped);
  showToast(
    AppLocalizations.of(
      context,
    ).sharedBatchSelectAllCapped(limit, loadedIds.length),
    tone: AppToastTone.info,
  );
}
