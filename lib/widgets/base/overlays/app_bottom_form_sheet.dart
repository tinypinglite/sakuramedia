import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

/// 装进底部抽屉或桌面弹窗的表单外壳。
///
/// 默认构造承担抽屉/自适应表单的共用骨架：可滚动的标题/副标题/[body] 与
/// 常驻通栏提交按钮；[AppBottomFormSheet.desktop] 用于桌面表单弹窗（固定标题、
/// 可滚动 [body]、右对齐提交按钮与可选 [extraAction]）。提交期间通过
/// [AppModalDismissLock] 锁定弹层关闭，避免误关。
class AppBottomFormSheet extends StatelessWidget {
  const AppBottomFormSheet({
    super.key,
    required this.formKey,
    required this.title,
    this.subtitle,
    required this.body,
    required this.submitKey,
    required this.isSubmitting,
    required this.onSubmit,
    this.submitLabel,
    this.submitDisabled = false,
    this.dismissController,
  }) : _desktopDialog = false,
       extraAction = null;

  const AppBottomFormSheet.desktop({
    super.key,
    required this.formKey,
    required this.title,
    required this.body,
    required this.onSubmit,
    this.submitKey,
    this.isSubmitting = false,
    this.submitDisabled = false,
    this.submitLabel,
    this.extraAction,
    this.dismissController,
  }) : _desktopDialog = true,
       subtitle = null;

  final GlobalKey<FormState> formKey;
  final String title;
  final String? subtitle;
  final Widget body;
  final Key? submitKey;
  final String? submitLabel;

  /// 驱动提交按钮的 spinner，并在提交期间锁定弹层，避免误关。
  final bool isSubmitting;

  /// 独立门控：即使 `!isSubmitting` 也可让提交禁用（如配置测试进行中）。
  final bool submitDisabled;

  final VoidCallback? onSubmit;

  /// 桌面弹窗中追加在 Save 后的操作，例如下载器配置测试。
  final Widget? extraAction;

  /// 与承载弹层共享的 dismiss controller；传入后提交状态会同步锁定弹层。
  final AppModalDismissController? dismissController;

  final bool _desktopDialog;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final spacing = context.appSpacing;
    final actionRow = AppModalActionRow(
      submitLabel: submitLabel ?? l10n.commonSave,
      submitKey: submitKey,
      isSubmitting: isSubmitting,
      submitDisabled: isSubmitting || submitDisabled,
      extraAction: extraAction,
      showCancel: false,
      equalWidth: !_desktopDialog,
      onSubmit: onSubmit,
    );

    return AppModalDismissLock(
      controller: dismissController,
      locked: isSubmitting,
      child: Form(
        key: formKey,
        child: _desktopDialog
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.appText.title),
                  SizedBox(height: spacing.xl),
                  Flexible(child: SingleChildScrollView(child: body)),
                  SizedBox(height: spacing.xl),
                  actionRow,
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    fit: FlexFit.loose,
                    child: AppBottomDrawerScrollRegion(
                      enabled:
                          AppAdaptiveModalShellScope.maybeOf(
                            context,
                          )?.isDrawer !=
                          false,
                      builder: (context, controller) => SingleChildScrollView(
                        controller: controller,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(title, style: context.appText.subtitle),
                            if (subtitle != null) ...[
                              SizedBox(height: spacing.xs),
                              Text(subtitle!, style: context.appText.caption),
                            ],
                            SizedBox(height: spacing.lg),
                            body,
                            SizedBox(height: spacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: spacing.md),
                    child: actionRow,
                  ),
                ],
              ),
      ),
    );
  }
}
