import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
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

/// 移动端配置页底部主操作条（全宽主按钮 + 可选顶部分割线）。
class MobileConfigBottomAction extends StatelessWidget {
  const MobileConfigBottomAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.padding,
    this.showTopBorder = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry? padding;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final button = SizedBox(
      width: double.infinity,
      child: AppButton(
        label: label,
        variant: AppButtonVariant.primary,
        icon: const Icon(Icons.add_rounded),
        onPressed: onPressed,
      ),
    );
    final resolvedPadding = padding ?? EdgeInsets.all(context.appSpacing.md);
    if (!showTopBorder) {
      return Padding(padding: resolvedPadding, child: button);
    }
    return Container(
      padding: resolvedPadding,
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: button,
    );
  }
}

/// 移动端配置页列表加载骨架：用真实卡片加占位 DTO 灰化渲染。
class MobileConfigSkeletonList<T> extends StatelessWidget {
  const MobileConfigSkeletonList({
    super.key,
    required this.items,
    required this.itemBuilder,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing.sm;
    return AppSkeletonizer(
      enabled: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) SizedBox(height: spacing),
            itemBuilder(context, items[index]),
          ],
        ],
      ),
    );
  }
}

/// 移动端配置页的空态卡壳：外框内套 [AppEmptyState]。
class MobileConfigEmptyCard extends StatelessWidget {
  const MobileConfigEmptyCard({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppContentCard(
      padding: EdgeInsets.symmetric(
        horizontal: context.appSpacing.md,
        vertical: context.appSpacing.xl,
      ),
      child: AppEmptyState(message: message),
    );
  }
}

/// 配置页移动端的统一列表体：loading / error / empty / 卡片列表。
class MobileConfigListBody<T> extends StatelessWidget {
  const MobileConfigListBody({
    super.key,
    required this.loading,
    required this.error,
    required this.items,
    required this.loadingBuilder,
    required this.errorTitle,
    required this.errorMessage,
    required this.emptyMessage,
    required this.onRetry,
    required this.cardBuilder,
  });

  final bool loading;
  final Object? error;
  final List<T> items;
  final WidgetBuilder loadingBuilder;
  final String errorTitle;
  final String errorMessage;
  final String emptyMessage;
  final Future<void> Function() onRetry;
  final Widget Function(BuildContext context, T item) cardBuilder;

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingBuilder(context);
    if (error != null) {
      return AppMobileSectionError(
        title: errorTitle,
        message: errorMessage,
        onRetry: onRetry,
      );
    }
    if (items.isEmpty) {
      return MobileConfigEmptyCard(message: emptyMessage);
    }
    final spacing = context.appSpacing.sm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) SizedBox(height: spacing),
          cardBuilder(context, items[index]),
        ],
      ],
    );
  }
}

/// 移动端配置流程/引导卡：标题 + 描述 + 可选 tip + 可选状态 badge + 底部按钮。
class MobileConfigOnboardingCard extends StatelessWidget {
  const MobileConfigOnboardingCard({
    super.key,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onActionTap,
    this.tip,
    this.badgeLabel,
    this.badgeTone,
  });

  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onActionTap;
  final String? tip;
  final String? badgeLabel;
  final AppBadgeTone? badgeTone;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppContentCard(
      title: title,
      headerTrailing: badgeLabel == null
          ? null
          : AppBadge(
              label: badgeLabel!,
              tone: badgeTone ?? AppBadgeTone.warning,
              size: AppBadgeSize.compact,
            ),
      headerBottomSpacing: tip != null ? spacing.sm : spacing.xs,
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(description, style: context.appText.caption),
          if (tip != null) ...[
            SizedBox(height: spacing.sm),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(spacing.sm),
              decoration: BoxDecoration(
                color: context.appColors.surfaceMuted,
                borderRadius: context.appRadius.mdBorder,
              ),
              child: Text(tip!, style: context.appText.captionMuted),
            ),
          ],
          SizedBox(height: spacing.md),
          AppButton(
            label: actionLabel,
            size: AppButtonSize.xSmall,
            onPressed: onActionTap,
          ),
        ],
      ),
    );
  }
}

/// 移动端配置卡片统一图标底框。
class MobileConfigIconBox extends StatelessWidget {
  const MobileConfigIconBox({super.key, required this.icon, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final size = context.appComponentTokens.iconSizeXl + context.appSpacing.md;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Icon(
        icon,
        size: context.appComponentTokens.iconSizeMd,
        color: color,
      ),
    );
  }
}

/// 移动端配置页共用的实体列表卡片外壳。
class MobileEntityListCard extends StatelessWidget {
  const MobileEntityListCard({
    super.key,
    required this.leading,
    required this.title,
    this.titleTrailing,
    required this.body,
    required this.onTap,
    this.trailingAction,
  });

  final Widget leading;
  final Widget title;
  final Widget? titleTrailing;
  final List<Widget> body;
  final VoidCallback? onTap;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tapArea = Material(
      color: Colors.transparent,
      child: AppInteractiveSurface(
        enabled: onTap != null,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: title),
                        if (titleTrailing != null) ...[
                          SizedBox(width: spacing.sm),
                          titleTrailing!,
                        ],
                      ],
                    ),
                    ...body,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AppContentCard(
      title: null,
      padding: EdgeInsets.zero,
      child: trailingAction == null
          ? tapArea
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tapArea),
                Padding(
                  padding: EdgeInsets.only(top: spacing.sm, right: spacing.sm),
                  child: trailingAction,
                ),
              ],
            ),
    );
  }
}

/// 设置项编辑弹窗/底部表单的统一自适应容器。
Future<T?> showSettingsEditorModal<T>(
  BuildContext context, {
  required bool mobile,
  required double mobileHeightFactor,
  required Widget Function(AppModalDismissController dismissController) builder,
}) {
  final dismissController = AppModalDismissController();
  return showAppAdaptiveModal<T>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopInsetPadding: EdgeInsets.all(
      context.appLayoutTokens.dialogInsetPadding,
    ),
    mobileHeightFactor: mobileHeightFactor,
    dismissController: dismissController,
    builder: (_) => builder(dismissController),
  );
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
