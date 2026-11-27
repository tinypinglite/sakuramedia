import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/notification_center_provider.dart';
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

/// 通知列表卡片。桌面端不区分已读/未读视觉；移动端由 [isUnread] 驱动红点与底色。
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

/// 通知页顶栏：直连 [notificationCenterProvider]，包含分类筛选与全部已读动作。
class NotificationFilterBar extends ConsumerWidget {
  const NotificationFilterBar({
    super.key,
    required this.mobile,
    required this.onMarkAllRead,
    this.mobileLeading,
  });

  final bool mobile;
  final VoidCallback onMarkAllRead;
  final Widget? mobileLeading;

  static const _categories = ['info', 'warning', 'error', 'reminder'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final header = ref.watch(
      notificationCenterProvider.select(
        (s) => (
          category: s.category,
          unreadCount: s.unreadCount,
          isMarkingAllRead: s.isMarkingAllRead,
          filterUpdate: s.filterUpdate,
          hasItems: s.notifications.isNotEmpty,
        ),
      ),
    );
    final notifier = ref.read(notificationCenterProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final canMarkAllRead = header.unreadCount > 0 && !header.isMarkingAllRead;
    final summary = header.category == null
        ? l10n.activityAll
        : labelForNotificationCategory(header.category!, l10n);

    if (mobile) {
      return AppMobileListHeader(
        leading: mobileLeading ?? AppMobileHeaderText(countLabel: summary),
        actions: [
          AppGlassIconButton(
            key: const Key('mobile-notifications-mark-all-read'),
            tooltip: l10n.activityMarkAllRead,
            icon: Icons.done_all_rounded,
            onPressed: canMarkAllRead ? onMarkAllRead : null,
          ),
        ],
        filterUpdate: header.filterUpdate,
        hasPreviousFilterItems: header.hasItems,
        onRetryFilter: notifier.refreshNotifications,
      );
    }

    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('notification-category-filter-panel'),
        triggerKey: const Key('notification-category-filter'),
        label: summary,
        tooltip: l10n.baseFilterTooltip,
        isDefault: header.category == null,
        resetKey: const Key('notification-category-filter-reset'),
        onReset: () => notifier.applyCategory(null),
        panelBuilder: (context) => AppFilterChoiceSection<String?>(
          title: l10n.baseFilterTooltip,
          controlKey: const Key('notification-category-filter-options'),
          items: [
            AppSegmentedItem(value: null, label: l10n.activityAll),
            for (final value in _categories)
              AppSegmentedItem(
                value: value,
                label: labelForNotificationCategory(value, l10n),
              ),
          ],
          selected: header.category,
          onChanged: notifier.applyCategory,
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: [
          AppGlassHeaderButton(
            key: const Key('notifications-mark-all-read'),
            icon: Icons.done_all_rounded,
            label: l10n.activityMarkAllRead,
            enabled: canMarkAllRead,
            isLoading: header.isMarkingAllRead,
            onTap: onMarkAllRead,
          ),
        ],
      ),
      filterUpdate: header.filterUpdate,
      hasPreviousFilterItems: header.hasItems,
      onRetryFilter: notifier.refreshNotifications,
    );
  }
}

AppBadgeTone notificationCategoryTone(String category) => switch (category) {
  'error' => AppBadgeTone.error,
  'warning' => AppBadgeTone.warning,
  'info' => AppBadgeTone.primary,
  _ => AppBadgeTone.neutral,
};

String labelForNotificationCategory(String value, AppLocalizations l10n) =>
    switch (value) {
      'info' => l10n.activityNotificationCategoryInfo,
      'warning' => l10n.activityNotificationCategoryWarning,
      'error' => l10n.activityNotificationCategoryError,
      'reminder' => l10n.activityNotificationCategoryReminder,
      _ => value,
    };
