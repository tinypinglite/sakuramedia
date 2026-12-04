import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/filter_update_state.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 桌面列表的玻璃控制条骨架。
///
/// 左右两组由页面自行组合：左侧通常是筛选入口，右侧通常是计数信息 + 排序/
/// 操作入口。弹层、次级筛选条与更新反馈由本组件统一布局。
class AppGlassListHeader extends StatelessWidget {
  const AppGlassListHeader({
    super.key,
    this.leading,
    this.trailingMeta,
    this.trailing,
    this.secondaryBar,
    this.filterUpdate = const FilterUpdateState.idle(),
    this.hasPreviousFilterItems = true,
    this.onRetryFilter,
  });

  final Widget? leading;

  /// 右侧操作组前的计数/同步状态文本（如 [AppGlassHeaderMetaText]）。
  final Widget? trailingMeta;
  final Widget? trailing;

  /// 按需附加在主控制行下方的次级条（如已生效低频筛选 chips）。
  final Widget? secondaryBar;

  final FilterUpdateState filterUpdate;
  final bool hasPreviousFilterItems;
  final VoidCallback? onRetryFilter;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final leadingWidget = leading;
    final trailingMetaWidget = trailingMeta;
    final trailingWidget = trailing;
    final secondaryWidget = secondaryBar;
    final hasRight = trailingMetaWidget != null || trailingWidget != null;
    final rightSide = hasRight
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ?trailingMetaWidget,
              if (trailingMetaWidget != null && trailingWidget != null)
                SizedBox(width: spacing.sm),
              ?trailingWidget,
            ],
          )
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: leadingWidget == null && rightSide != null
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ?leadingWidget,
                  if (leadingWidget != null && rightSide != null)
                    SizedBox(width: spacing.md),
                  ?rightSide,
                ],
              ),
            ),
          ),
        ),
        if (secondaryWidget != null) ...[
          SizedBox(height: spacing.sm),
          secondaryWidget,
        ],
        AppFilterUpdateBar(
          state: filterUpdate,
          hasPreviousItems: hasPreviousFilterItems,
          onRetry: onRetryFilter,
        ),
      ],
    );
  }
}

/// 玻璃控制条右侧排序/操作组旁的只读计数或状态文本。
class AppGlassHeaderMetaText extends StatelessWidget {
  const AppGlassHeaderMetaText({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.captionMuted.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 玻璃控制条里的一组按钮。
class AppGlassHeaderGroup extends StatelessWidget {
  const AppGlassHeaderGroup({
    super.key,
    required this.children,
    this.role = AppSurfaceRole.control,
  });

  static const double height = 36;
  static const double radius = height / 2;

  final List<Widget> children;
  final AppSurfaceRole role;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    return AppSurfaceButtonGroup(
      borderRadius: radius,
      role: role,
      children: children,
    );
  }
}

/// 玻璃分组里的可点击项：图标 + 文案 + 可选尾部箭头。
class AppGlassHeaderButton extends StatelessWidget {
  const AppGlassHeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailingIcon,
    this.enabled = true,
    this.isLoading = false,
    this.tooltip,
    this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final IconData? trailingIcon;
  final bool enabled;
  final bool isLoading;
  final String? tooltip;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final componentTokens = context.appComponentTokens;
    final bodyStyle = context.appText.captionMid.copyWith(
      color: foregroundColor ?? context.appTextPalette.primary,
    );
    final button = AppSurfaceButton(
      onTap: () {
        if (isLoading) return;
        onTap();
      },
      enabled: enabled && !isLoading,
      height: AppGlassHeaderGroup.height,
      borderRadius: AppGlassHeaderGroup.radius,
      filled: false,
      stretch: 0.15,
      label: label,
      child: AppGlassGroupContent(
        children: [
          if (isLoading)
            AppInlineSpinner(color: foregroundColor)
          else
            Icon(
              icon,
              size: componentTokens.iconSizeXs,
              color: foregroundColor,
            ),
          SizedBox(width: spacing.xs),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: componentTokens.mobileFilterEntryMaxLabelWidth,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: bodyStyle,
            ),
          ),
          if (trailingIcon != null) ...[
            SizedBox(width: spacing.xs),
            Icon(
              trailingIcon,
              size: componentTokens.iconSizeXs,
              color: foregroundColor,
            ),
          ],
        ],
      ),
    );
    final resolvedTooltip = tooltip;
    if (resolvedTooltip == null || resolvedTooltip.isEmpty) {
      return button;
    }
    return Tooltip(message: resolvedTooltip, child: button);
  }
}

/// 玻璃分组里的只读信息，例如总数。
class AppGlassHeaderText extends StatelessWidget {
  const AppGlassHeaderText({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.appSpacing.md),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: context.appComponentTokens.mobileFilterEntryMaxLabelWidth,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: context.appTextPalette.primary,
          ),
        ),
      ),
    );
  }
}

/// 标准筛选入口 + 可选只读信息（总数等）。
class AppGlassFilterGroup extends StatelessWidget {
  const AppGlassFilterGroup({
    super.key,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.info = const <Widget>[],
  });

  final String label;
  final VoidCallback onTap;
  final String? tooltip;
  final List<Widget> info;

  @override
  Widget build(BuildContext context) {
    return AppGlassHeaderGroup(
      children: [
        AppGlassHeaderButton(
          icon: Icons.tune_rounded,
          label: label,
          trailingIcon: Icons.expand_more_rounded,
          tooltip: tooltip ?? appL10n(context).baseFilterTooltip,
          onTap: onTap,
        ),
        ...info,
      ],
    );
  }
}

/// 玻璃多选顶栏里的一个批量动作。
class AppGlassSelectionAction {
  const AppGlassSelectionAction({
    required this.label,
    required this.onTap,
    this.icon = Icons.check_circle_outline,
    this.foregroundColor,
    this.isLoading = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData icon;
  final Color? foregroundColor;
  final bool isLoading;
  final String? tooltip;
}

/// 玻璃多选顶栏：左侧退出 + 已选计数，右侧前置辅助动作 + 全选 + 批量动作。
class AppGlassSelectionHeader extends StatelessWidget {
  const AppGlassSelectionHeader({
    super.key,
    required this.selectionLabel,
    required this.selectAllLabel,
    required this.onExitSelection,
    required this.onToggleAll,
    required this.actions,
    this.leadingActions = const <AppGlassSelectionAction>[],
  });

  final String selectionLabel;
  final String selectAllLabel;
  final VoidCallback? onExitSelection;
  final VoidCallback? onToggleAll;
  final List<AppGlassSelectionAction> actions;
  final List<AppGlassSelectionAction> leadingActions;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppGlassHeaderGroup(
                children: <Widget>[
                  AppGlassHeaderButton(
                    icon: Icons.close_rounded,
                    label: l10n.commonCancel,
                    onTap: onExitSelection ?? () {},
                    enabled: onExitSelection != null,
                  ),
                  AppGlassHeaderText(label: selectionLabel),
                ],
              ),
              SizedBox(width: context.appSpacing.sm),
              AppGlassHeaderGroup(
                children: <Widget>[
                  for (final action in leadingActions)
                    AppGlassHeaderButton(
                      icon: action.icon,
                      label: action.label,
                      tooltip: action.tooltip,
                      onTap: action.onTap ?? () {},
                      enabled: action.onTap != null,
                      foregroundColor: action.foregroundColor,
                      isLoading: action.isLoading,
                    ),
                  AppGlassHeaderButton(
                    icon: Icons.select_all_rounded,
                    label: selectAllLabel,
                    onTap: onToggleAll ?? () {},
                    enabled: onToggleAll != null,
                  ),
                  for (final action in actions)
                    AppGlassHeaderButton(
                      icon: action.icon,
                      label: action.label,
                      tooltip: action.tooltip,
                      onTap: action.onTap ?? () {},
                      enabled: action.onTap != null,
                      foregroundColor: action.foregroundColor,
                      isLoading: action.isLoading,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppGlassGroupContent extends StatelessWidget {
  const AppGlassGroupContent({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.appSpacing.md),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}
