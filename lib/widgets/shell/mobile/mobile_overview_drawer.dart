import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/shell/app_sidebar_account_card.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';

/// 概览分支的侧滑抽屉：菜单分组 + 未读消息徽标 + 桌面同款账户卡。
///
/// 只负责展示与收起；菜单数据、未读数与版本区块由路由层注入，点选后把条目交给
/// [onSelected]，避免壳层反向依赖具体业务域和路由。
class MobileOverviewDrawer extends StatelessWidget {
  const MobileOverviewDrawer({
    super.key,
    required this.hostContext,
    required this.sections,
    required this.onSelected,
    required this.onLogout,
    this.unreadNotificationCount = 0,
    this.appearanceMenu,
    this.versionFooter,
  });

  /// 壳的宿主 context：抽屉关闭动画先于路由跳转，postFrame 里的跳转、
  /// 主题读取都以它为准。
  final BuildContext hostContext;
  final List<AppDrawerSection> sections;
  final void Function(AppDrawerEntry entry) onSelected;
  final VoidCallback onLogout;
  final int unreadNotificationCount;
  final Widget? appearanceMenu;
  final Widget? versionFooter;

  @override
  Widget build(BuildContext context) {
    final spacing = hostContext.appSpacing;
    final drawerWidth = math.min(
      MediaQuery.sizeOf(context).width * 0.88,
      380.0,
    );
    final sectionWidgets = <Widget>[];
    for (final section in sections) {
      final entries = section.entries
          .where((entry) => entry.visible?.call() ?? true)
          .toList();
      if (entries.isEmpty) {
        continue;
      }
      if (sectionWidgets.isNotEmpty) {
        sectionWidgets.add(SizedBox(height: spacing.md));
      }
      sectionWidgets.add(
        _MobileOverviewDrawerSection(
          key: Key('mobile-overview-drawer-${section.id}-section'),
          header: section.header,
          items: entries
              .map((entry) => _buildMenuEntry(context: context, entry: entry))
              .toList(),
        ),
      );
    }

    return Drawer(
      key: const Key('mobile-overview-drawer'),
      width: drawerWidth,
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: AppSurface(
        width: drawerWidth,
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(context.appRadius.xl),
        ),
        role: AppSurfaceRole.popover,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              spacing.lg,
              spacing.lg,
              spacing.lg,
              spacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: sectionWidgets,
                    ),
                  ),
                ),
                SizedBox(height: spacing.md),
                AppSidebarAccountCard(
                  key: const Key('mobile-overview-drawer-account-card'),
                  logoutKey: const Key('mobile-overview-drawer-logout'),
                  onLogout: () => _closeThen(context, onLogout),
                  appearanceMenu: appearanceMenu,
                  versionFooter: versionFooter,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuEntry({
    required BuildContext context,
    required AppDrawerEntry entry,
  }) {
    final showBadge =
        entry.badge == AppDrawerBadge.notifications &&
        unreadNotificationCount > 0;
    return _MobileOverviewDrawerItem(
      key: Key('mobile-overview-drawer-${entry.key}'),
      icon: entry.icon,
      label: entry.label,
      trailing: showBadge
          ? AppBadge(
              key: const Key('mobile-overview-drawer-notifications-badge'),
              label: unreadNotificationCount > 99
                  ? '99+'
                  : '$unreadNotificationCount',
              tone: AppBadgeTone.error,
              size: AppBadgeSize.compact,
            )
          : null,
      onTap: () => _selectEntry(context, entry),
    );
  }

  /// 先收起抽屉，下一帧再交给宿主跳转（宿主 context 仍在时）。
  void _selectEntry(BuildContext context, AppDrawerEntry entry) {
    if (entry.onTap case final onTap?) {
      _closeThen(context, onTap);
      return;
    }
    _closeThen(context, () => onSelected(entry));
  }

  void _closeThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!hostContext.mounted) {
        return;
      }
      action();
    });
  }
}

class _MobileOverviewDrawerSection extends StatelessWidget {
  const _MobileOverviewDrawerSection({
    super.key,
    required this.items,
    this.header,
  });

  final List<Widget> items;
  final String? header;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final componentTokens = context.appComponentTokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null) ...[
          Padding(
            padding: EdgeInsets.only(left: spacing.xs, bottom: spacing.sm),
            child: Text(header!, style: context.appText.captionMuted),
          ),
        ],
        Column(
          children: [
            for (var index = 0; index < items.length; index++) ...[
              items[index],
              if (index < items.length - 1)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start:
                        spacing.md +
                        componentTokens.iconSizeXl +
                        spacing.sm +
                        spacing.md,
                    end: spacing.md,
                  ),
                  child: Divider(
                    height: spacing.xs,
                    thickness: 1,
                    color: colors.borderSubtle.fadedBy(0.42),
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}

class _MobileOverviewDrawerItem extends StatelessWidget {
  const _MobileOverviewDrawerItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final componentTokens = context.appComponentTokens;

    return AppInteractiveSurface(
      onTap: onTap,
      focusRingRadius: context.appRadius.lgBorder,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: componentTokens.iconSizeXl + spacing.sm,
              height: componentTokens.iconSizeXl + spacing.sm,
              decoration: BoxDecoration(
                color: colors.surfaceCard.withValues(alpha: 0.28),
                borderRadius: context.appRadius.smBorder,
                border: Border.all(color: colors.borderSubtle.fadedBy(0.40)),
              ),
              child: Icon(
                icon,
                size: componentTokens.iconSizeMd,
                color: context.appTextPalette.primary,
              ),
            ),
            SizedBox(width: spacing.md),
            Expanded(child: Text(label, style: context.appText.bodyMid)),
            if (trailing != null) ...[SizedBox(width: spacing.sm), trailing!],
          ],
        ),
      ),
    );
  }
}
