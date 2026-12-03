import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

/// 触发后台任务并按成功 / 409 `task_conflict` / 其余异常弹出统一 Toast 反馈。
///
/// 返回是否触发成功，便于调用方在成功时刷新本地状态。
Future<bool> triggerActivityJobWithToast(
  BuildContext context, {
  required Future<void> Function() trigger,
  required String successMessage,
  required String conflictMessage,
  required String failureFallback,
}) async {
  try {
    await trigger();
    if (!context.mounted) return false;
    showToast(successMessage, tone: AppToastTone.success);
    return true;
  } catch (error) {
    if (!context.mounted) return false;
    if (error is ApiException &&
        error.statusCode == 409 &&
        error.error?.code == 'task_conflict') {
      showToast(conflictMessage, tone: AppToastTone.info);
    } else {
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(error, fallback: failureFallback, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
    return false;
  }
}
