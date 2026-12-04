import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 桌面顶栏通知入口按钮（带未读红点角标）。
///
/// 视觉分支与 [TopBarRefreshButton] 对齐：玻璃壳层用透明玻璃圆钮，
/// 高对比度回退带描边实色圆钮，非玻璃壳层用紧凑图标按钮。
class TopBarNotificationButton extends StatelessWidget {
  const TopBarNotificationButton({
    super.key,
    required this.onPressed,
    this.unreadCount = 0,
    this.selected = false,
    this.glass = false,
    this.overlay = false,
  });

  final VoidCallback onPressed;
  final int unreadCount;
  final bool selected;
  final bool glass;
  final bool overlay;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final iconData = selected
        ? Icons.notifications_rounded
        : Icons.notifications_none_outlined;
    final accentColor = Theme.of(context).colorScheme.primary;
    final foreground = overlay
        ? context.appTextPalette.onMedia
        : selected
        ? accentColor
        : context.appTextPalette.primary;

    final Widget button;
    if (glass && !highContrast) {
      button = AppGlassIconButton(
        key: const Key('topbar-notifications-button'),
        tooltip: l10n.routeNotificationsTitle,
        semanticLabel: l10n.routeNotificationsTitle,
        icon: iconData,
        foregroundColor: foreground,
        iconSize: 18,
        size: 32,
        tone: AppGlassTone.toolbar,
        onPressed: onPressed,
      );
    } else if (glass && highContrast) {
      button = SizedBox(
        width: 32,
        height: 32,
        child: AppIconButton(
          key: const Key('topbar-notifications-button'),
          tooltip: l10n.routeNotificationsTitle,
          semanticLabel: l10n.routeNotificationsTitle,
          padding: EdgeInsets.zero,
          size: AppIconButtonSize.inline,
          isSelected: selected,
          iconColor: foreground,
          selectedIconColor: accentColor,
          backgroundColor: context.appColors.surfaceElevated,
          borderColor: context.appColors.borderStrong,
          borderRadius: context.appRadius.pillBorder,
          icon: Icon(iconData, size: 18),
          onPressed: onPressed,
        ),
      );
    } else {
      button = SizedBox(
        width: appCompactIconButtonSize,
        child: AppIconButton(
          key: const Key('topbar-notifications-button'),
          tooltip: l10n.routeNotificationsTitle,
          semanticLabel: l10n.routeNotificationsTitle,
          isSelected: selected,
          padding: EdgeInsets.zero,
          iconColor: overlay ? context.appTextPalette.onMedia : null,
          selectedIconColor: accentColor,
          icon: Icon(iconData, size: context.appComponentTokens.iconSizeSm),
          onPressed: onPressed,
        ),
      );
    }

    if (unreadCount <= 0) {
      return button;
    }

    final badgeOffset = -context.appSpacing.xs;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          top: badgeOffset,
          right: badgeOffset,
          child: IgnorePointer(
            child: Container(
              key: const Key('topbar-notifications-badge'),
              constraints: BoxConstraints(
                minWidth: context.appComponentTokens.iconSizeXs,
                minHeight: context.appComponentTokens.iconSizeXs,
              ),
              padding: EdgeInsets.symmetric(horizontal: context.appSpacing.xs),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: context.appRadius.pillBorder,
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: context.appText.micro.copyWith(
                  color: Theme.of(context).colorScheme.onError,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
