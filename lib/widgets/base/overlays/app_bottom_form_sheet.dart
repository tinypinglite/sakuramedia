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
/// [AppModalDismissScope] 锁定弹层关闭，避免误关。
class AppBottomFormSheet extends StatefulWidget {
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
  State<AppBottomFormSheet> createState() => _AppBottomFormSheetState();
}

class _AppBottomFormSheetState extends State<AppBottomFormSheet> {
  late AppModalDismissController _dismissController;
  bool _ownsDismissController = false;
  bool _lockSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    _bindDismissController();
  }

  @override
  void didUpdateWidget(covariant AppBottomFormSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.dismissController, widget.dismissController)) {
      _releaseDismissController();
      _bindDismissController();
    } else if (oldWidget.isSubmitting != widget.isSubmitting) {
      _scheduleDismissLockSync();
    }
  }

  @override
  void dispose() {
    _releaseDismissController();
    super.dispose();
  }

  void _bindDismissController() {
    _ownsDismissController = widget.dismissController == null;
    _dismissController =
        widget.dismissController ?? AppModalDismissController();
    if (_dismissController.locked != widget.isSubmitting) {
      _scheduleDismissLockSync();
    }
  }

  void _scheduleDismissLockSync() {
    if (_lockSyncScheduled) {
      return;
    }
    _lockSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lockSyncScheduled = false;
      if (!mounted || _dismissController.isDisposed) {
        return;
      }
      _dismissController.setLocked(widget.isSubmitting);
    });
  }

  void _releaseDismissController() {
    final controller = _dismissController;
    if (_ownsDismissController) {
      controller.dispose();
      return;
    }
    if (!controller.isDisposed && controller.locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!controller.isDisposed) {
          controller.setLocked(false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final spacing = context.appSpacing;
    final actionRow = AppModalActionRow(
      submitLabel: widget.submitLabel ?? l10n.commonSave,
      submitKey: widget.submitKey,
      isSubmitting: widget.isSubmitting,
      submitDisabled: widget.isSubmitting || widget.submitDisabled,
      extraAction: widget.extraAction,
      showCancel: false,
      equalWidth: !widget._desktopDialog,
      onSubmit: widget.onSubmit,
    );

    return AppModalDismissScope(
      controller: _dismissController,
      child: Form(
        key: widget.formKey,
        child: widget._desktopDialog
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, style: context.appText.title),
                  SizedBox(height: spacing.xl),
                  Flexible(child: SingleChildScrollView(child: widget.body)),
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
                            Text(widget.title, style: context.appText.subtitle),
                            if (widget.subtitle != null) ...[
                              SizedBox(height: spacing.xs),
                              Text(
                                widget.subtitle!,
                                style: context.appText.caption,
                              ),
                            ],
                            SizedBox(height: spacing.lg),
                            widget.body,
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
