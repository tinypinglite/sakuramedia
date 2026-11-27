import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/features/activity/data/activity_notification_dto.dart';
import 'package:sakuramedia/features/activity/presentation/activity_filter_state.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 通知列表卡片。桌面端不区分已读/未读视觉（未读信号交由侧边栏角标）；
/// 移动端由 [isUnread]（冻结未读快照）驱动左侧红点与轻微高亮底色。
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    this.mobile = false,
    this.isUnread = false,
  });

  final ActivityNotificationDto notification;
  final bool mobile;
  final bool isUnread;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final categoryLabel = labelForNotificationCategory(
      notification.category,
      l10n,
    );
    final categoryTone = notificationCategoryTone(notification.category);
    final createdAtLabel =
        formatUpdatedAtLabel(notification.createdAt) ??
        l10n.activityTimeUnknown;

    if (mobile) {
      final colors = context.appColors;
      return AppContentCard(
        key: Key('mobile-activity-notification-${notification.id}'),
        padding: EdgeInsets.all(spacing.md),
        backgroundColor: isUnread
            ? colors.selectionSurface
            : colors.surfaceCard,
        borderRadius: context.appRadius.mdBorder,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: spacing.sm,
              child: isUnread
                  ? Padding(
                      padding: EdgeInsets.only(top: spacing.xs),
                      child: Container(
                        key: Key(
                          'mobile-activity-notification-${notification.id}-dot',
                        ),
                        width: spacing.sm,
                        height: spacing.sm,
                        decoration: BoxDecoration(
                          color: context.appTextPalette.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AppBadge(
                        label: categoryLabel,
                        tone: categoryTone,
                        size: AppBadgeSize.compact,
                      ),
                      const Spacer(),
                      Text(createdAtLabel, style: context.appText.captionMuted),
                    ],
                  ),
                  SizedBox(height: spacing.sm),
                  Text(
                    notification.title,
                    style: isUnread
                        ? context.appText.bodyBold
                        : context.appText.bodyMid,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(notification.content, style: context.appText.bodySoft),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppContentCard(
      key: Key('activity-notification-${notification.id}'),
      borderRadius: context.appRadius.mdBorder,
      borderColor: Theme.of(
        context,
      ).colorScheme.primary.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(notification.title, style: context.appText.bodySoft),
          SizedBox(height: spacing.xs),
          Text(notification.content, style: context.appText.bodySoft),
          SizedBox(height: spacing.md),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppBadge(label: categoryLabel, tone: categoryTone),
              Text(createdAtLabel, style: context.appText.captionMuted),
            ],
          ),
        ],
      ),
    );
  }
}

/// 通知页顶栏：`AppGlassListHeader`（桌面） / `AppMobileListHeader`（移动）的薄适配器。
///
/// 分类筛选、全部已读与筛选更新反馈都留在 Header 内，页面不再外挂第二条
/// `AppFilterUpdateBar`。纯状态输入与动作回调，不持有业务控制器。
class NotificationFilterBar extends StatelessWidget {
  const NotificationFilterBar({
    super.key,
    required this.mobile,
    required this.filter,
    required this.onFilterChanged,
    this.filterUpdate = const FilterUpdateState.idle(),
    this.hasPreviousItems = true,
    this.onRetryFilter,
    this.unreadCount = 0,
    this.isMarkingAllRead = false,
    this.onMarkAllRead,
    this.mobileLeading,
  });

  final bool mobile;
  final ActivityNotificationFilterState filter;
  final ValueChanged<ActivityNotificationFilterState> onFilterChanged;
  final FilterUpdateState filterUpdate;
  final bool hasPreviousItems;
  final VoidCallback? onRetryFilter;
  final int unreadCount;
  final bool isMarkingAllRead;
  final VoidCallback? onMarkAllRead;

  /// 移动端 Header 左侧内容（通知页的「全部/未读」分段）。
  final Widget? mobileLeading;

  static const List<String> _categories = <String>[
    'info',
    'warning',
    'error',
    'reminder',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canMarkAllRead = unreadCount > 0 && !isMarkingAllRead;

    if (mobile) {
      return AppMobileListHeader(
        leading:
            mobileLeading ??
            AppMobileHeaderText(
              countLabel: notificationCategoryFilterSummary(filter, l10n),
            ),
        actions: <Widget>[
          AppGlassIconButton(
            key: const Key('mobile-notifications-mark-all-read'),
            tooltip: l10n.activityMarkAllRead,
            icon: Icons.done_all_rounded,
            onPressed: canMarkAllRead ? onMarkAllRead : null,
          ),
        ],
        filterUpdate: filterUpdate,
        hasPreviousFilterItems: hasPreviousItems,
        onRetryFilter: onRetryFilter,
      );
    }

    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('notification-category-filter-panel'),
        triggerKey: const Key('notification-category-filter'),
        label: notificationCategoryFilterSummary(filter, l10n),
        tooltip: l10n.baseFilterTooltip,
        isDefault: filter.category == null,
        resetKey: const Key('notification-category-filter-reset'),
        onReset: () => onFilterChanged(filter.copyWith(category: null)),
        panelBuilder: (context) => AppFilterChoiceSection<String?>(
          title: l10n.baseFilterTooltip,
          controlKey: const Key('notification-category-filter-options'),
          items: <AppSegmentedItem<String?>>[
            AppSegmentedItem<String?>(value: null, label: l10n.activityAll),
            for (final value in _categories)
              AppSegmentedItem<String?>(
                value: value,
                label: labelForNotificationCategory(value, l10n),
              ),
          ],
          selected: filter.category,
          onChanged: (value) =>
              onFilterChanged(filter.copyWith(category: value)),
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          AppGlassHeaderButton(
            key: const Key('notifications-mark-all-read'),
            icon: Icons.done_all_rounded,
            label: l10n.activityMarkAllRead,
            enabled: canMarkAllRead,
            isLoading: isMarkingAllRead,
            onTap: onMarkAllRead ?? () {},
          ),
        ],
      ),
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasPreviousItems,
      onRetryFilter: onRetryFilter,
    );
  }
}

String notificationCategoryFilterSummary(
  ActivityNotificationFilterState filter,
  AppLocalizations l10n,
) {
  final category = filter.category;
  return category == null
      ? l10n.activityAll
      : labelForNotificationCategory(category, l10n);
}

AppBadgeTone notificationCategoryTone(String category) {
  return switch (category) {
    'error' => AppBadgeTone.error,
    'warning' => AppBadgeTone.warning,
    'info' => AppBadgeTone.primary,
    _ => AppBadgeTone.neutral,
  };
}

String labelForNotificationCategory(String value, AppLocalizations l10n) {
  return switch (value) {
    'info' => l10n.activityNotificationCategoryInfo,
    'warning' => l10n.activityNotificationCategoryWarning,
    'error' => l10n.activityNotificationCategoryError,
    'reminder' => l10n.activityNotificationCategoryReminder,
    _ => value,
  };
}
