import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

/// 配置域标准删除流程：danger 确认 → 调 [onDelete] → 成功 toast + 返回 true。
///
/// 封装 `showAppConfirmDialog(danger: true, onConfirm: ..., failureFallback: ...)`
/// + 成功 toast 三步曲。onConfirm 失败(抛异常)时对话框内部自动展示错误 toast、
/// 保持对话框不 pop，返回 false。
///
/// 调用方拿到 `true` 后再做「本地 setState / 后台对账 / 重新加载」这类
/// 无法封装的副作用。
Future<bool> showAppConfigDeleteConfirm({
  required BuildContext context,
  required String title,
  required String message,
  required Future<void> Function() onDelete,
  required String successToast,
  required String failureFallback,
  String? confirmLabel,
  Key? dialogKey,
}) async {
  final confirmed = await showAppConfirmDialog(
    context,
    title: title,
    message: message,
    danger: true,
    confirmLabel: confirmLabel ?? AppLocalizations.of(context).commonDelete,
    dialogKey: dialogKey,
    failureFallback: failureFallback,
    onConfirm: onDelete,
  );
  if (confirmed && context.mounted) {
    showToast(successToast, tone: AppToastTone.success);
  }
  return confirmed;
}

/// 移动端配置页统一可下拉刷新滚动壳。
class MobileConfigRefreshBody extends StatelessWidget {
  const MobileConfigRefreshBody({
    super.key,
    required this.onRefresh,
    required this.child,
    this.padding,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppAdaptiveRefreshScrollView(
      onRefresh: onRefresh,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding:
              padding ?? EdgeInsets.only(top: spacing.md, bottom: spacing.lg),
          sliver: SliverToBoxAdapter(child: child),
        ),
      ],
    );
  }
}

/// 设置项编辑弹窗/底部表单的统一自适应容器。
Future<T?> showSettingsEditorModal<T>(
  BuildContext context, {
  required bool mobile,
  required double mobileHeightFactor,
  required Widget Function(AppModalDismissController dismissController) builder,
  Key? dialogKey,
  Key? drawerKey,
  double? desktopWidth,
}) async {
  final dismissController = AppModalDismissController();
  try {
    return await showAppAdaptiveModal<T>(
      context: context,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      dialogKey: dialogKey,
      drawerKey: drawerKey,
      desktopWidth: desktopWidth ?? context.appLayoutTokens.dialogWidthMd,
      desktopInsetPadding: EdgeInsets.all(
        context.appLayoutTokens.dialogInsetPadding,
      ),
      mobileHeightFactor: mobileHeightFactor,
      dismissController: dismissController,
      builder: (_) => builder(dismissController),
    );
  } finally {
    dismissController.dispose();
  }
}

/// 设置项编辑器的桌面/移动双端表单外框。
class SettingsEditorFormSheet extends StatelessWidget {
  const SettingsEditorFormSheet({
    super.key,
    required this.mobile,
    required this.formKey,
    required this.title,
    required this.body,
    required this.onSubmit,
    this.subtitle,
    this.isSubmitting = false,
    this.submitDisabled = false,
    this.dismissController,
    this.desktopExtraAction,
  });

  final bool mobile;
  final GlobalKey<FormState> formKey;
  final String title;
  final String? subtitle;
  final Widget body;
  final VoidCallback? onSubmit;
  final bool isSubmitting;
  final bool submitDisabled;
  final AppModalDismissController? dismissController;
  final Widget? desktopExtraAction;

  @override
  Widget build(BuildContext context) {
    if (mobile) {
      return AppBottomFormSheet(
        formKey: formKey,
        title: title,
        subtitle: subtitle,
        isSubmitting: isSubmitting,
        submitDisabled: submitDisabled,
        dismissController: dismissController,
        onSubmit: onSubmit,
        body: body,
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: formKey,
      title: title,
      body: body,
      isSubmitting: isSubmitting,
      submitDisabled: submitDisabled,
      dismissController: dismissController,
      onSubmit: onSubmit,
      extraAction: desktopExtraAction,
    );
  }
}

/// 设置页连通性/配置测试结果横幅：成功绿底、失败红底 + 结论标题 + 可选补充行。
class SettingsTestResultBanner extends StatelessWidget {
  const SettingsTestResultBanner({
    super.key,
    required this.ok,
    required this.headline,
    this.padding,
    this.details = const <Widget>[],
  });

  final bool ok;
  final String headline;
  final EdgeInsetsGeometry? padding;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final tone = ok ? AppTextTone.success : AppTextTone.error;
    final textColor = context.appTextPalette.colorFor(tone);
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: ok ? colors.successSurface : colors.errorSurface,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            style: context.appText.captionMid.copyWith(color: textColor),
          ),
          for (final detail in details) ...[
            SizedBox(height: spacing.xs),
            detail,
          ],
        ],
      ),
    );
  }
}
