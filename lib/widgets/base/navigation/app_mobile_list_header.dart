import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/filter_update_state.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';

/// 移动端一级列表页的大标题。
class AppMobilePageTitle extends StatelessWidget {
  const AppMobilePageTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.md),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.appText.displayLarge.copyWith(
          height: 1.05,
          letterSpacing: -0.4,
        ),
      ),
    );
  }
}

/// 移动列表控制行左侧的标题与计数。
class AppMobileHeaderText extends StatelessWidget {
  const AppMobileHeaderText({
    super.key,
    this.title,
    this.countLabel,
    this.secondaryLabel,
  });

  final String? title;
  final String? countLabel;
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final countLabel = this.countLabel;
    final secondaryLabel = this.secondaryLabel;
    final hasTitle = title != null && title.isNotEmpty;
    final hasCount = countLabel != null && countLabel.isNotEmpty;
    final hasSecondary = secondaryLabel != null && secondaryLabel.isNotEmpty;
    if (!hasTitle && !hasCount && !hasSecondary) {
      return const SizedBox.shrink();
    }

    final titleStyle = context.appText.title;
    final metaStyle = context.appText.captionMuted;
    final primary = Row(
      children: <Widget>[
        if (hasTitle)
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            ),
          ),
        if (hasTitle && hasCount) SizedBox(width: context.appSpacing.xs),
        if (hasCount)
          Flexible(
            child: Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: metaStyle,
            ),
          ),
      ],
    );
    if (!hasSecondary) {
      return primary;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        primary,
        Text(
          secondaryLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: metaStyle,
        ),
      ],
    );
  }
}

/// 移动列表的透明控制行。
///
/// 标题与计数保持普通文本，操作使用独立的 44×44 玻璃图标钮。筛选项的完整摘要
/// 只放在 tooltip / semantics 中，避免窄屏上恢复文字摘要。
class AppMobileListHeader extends StatelessWidget {
  const AppMobileListHeader({
    super.key,
    this.leading,
    this.actions = const <Widget>[],
    this.filterUpdate = const FilterUpdateState.idle(),
    this.hasPreviousFilterItems = true,
    this.onRetryFilter,
  }) : assert(actions.length <= 4, '移动列表头最多放 4 个图标动作');

  final Widget? leading;
  final List<Widget> actions;
  final FilterUpdateState filterUpdate;
  final bool hasPreviousFilterItems;
  final VoidCallback? onRetryFilter;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final leadingWidget = leading;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: context.appComponentTokens.mobileTopTabHeight,
          child: Row(
            children: <Widget>[
              if (leadingWidget != null)
                Expanded(child: leadingWidget)
              else
                const Spacer(),
              if (actions.isNotEmpty) SizedBox(width: spacing.xs),
              for (var index = 0; index < actions.length; index++) ...[
                if (index > 0) SizedBox(width: spacing.xs),
                actions[index],
              ],
            ],
          ),
        ),
        AppFilterUpdateBar(
          state: filterUpdate,
          hasPreviousItems: hasPreviousFilterItems,
          onRetry: onRetryFilter,
        ),
      ],
    );
  }
}

/// 移动列表的紧凑多选头：只保留退出、计数、全选。
///
/// 批量动作仍由页面放在贴底 [AppSelectionBottomBar] 中，避免危险操作与退出挤在
/// 同一处。
class AppMobileSelectionHeader extends StatelessWidget {
  const AppMobileSelectionHeader({
    super.key,
    required this.selectionLabel,
    required this.onExitSelection,
    required this.onToggleAll,
    this.selectAllTooltip,
    this.extraActions = const <Widget>[],
  });

  final String selectionLabel;
  final VoidCallback? onExitSelection;
  final VoidCallback? onToggleAll;
  final String? selectAllTooltip;
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return SizedBox(
      height: context.appComponentTokens.mobileTopTabHeight,
      child: Row(
        children: <Widget>[
          AppGlassIconButton(
            tooltip: l10n.commonCancel,
            icon: Icons.close_rounded,
            onPressed: onExitSelection,
          ),
          SizedBox(width: context.appSpacing.sm),
          Expanded(
            child: Text(
              selectionLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodyMid,
            ),
          ),
          for (final action in extraActions) ...[
            action,
            SizedBox(width: context.appSpacing.xs),
          ],
          AppGlassIconButton(
            tooltip: selectAllTooltip ?? l10n.baseSelect,
            icon: Icons.select_all_rounded,
            onPressed: onToggleAll,
          ),
        ],
      ),
    );
  }
}

/// 移动列表的筛选入口图标钮。
class AppGlassFilterIconButton extends StatelessWidget {
  const AppGlassFilterIconButton({
    super.key,
    required this.summary,
    required this.isActive,
    required this.onPressed,
  });

  final String summary;
  final bool isActive;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AppGlassIconButton(
      tooltip: summary,
      semanticLabel: summary,
      icon: Icons.tune_rounded,
      foregroundColor: isActive ? Theme.of(context).colorScheme.primary : null,
      onPressed: onPressed,
    );
  }
}
