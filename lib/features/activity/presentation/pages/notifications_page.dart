import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_notification_dto.dart';
import 'package:sakuramedia/features/activity/presentation/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/presentation/notification_card.dart';
import 'package:sakuramedia/features/activity/presentation/providers/notification_center_provider.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 通知/消息中心页（桌面/移动共用，通过 [mobile] 区分筛选栏与未读分段）。
///
/// 列表、分页与无感已读由全局 [notificationCenterProvider] 驱动，卡片被构建时
/// 即上报已读。移动端在此之上维护冻结的未读快照 [_unreadSnapshotIds]，避免刚滚进
/// 视口的卡片因无感已读导致红点闪烁或「未读」列表塌陷。
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

enum _NotificationSegment { all, unread }

class _NotificationsPageState extends ConsumerState<NotificationsPage>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();

  TabController? _segmentController;
  _NotificationSegment _segment = _NotificationSegment.all;
  Set<int> _unreadSnapshotIds = <int>{};
  bool _snapshotDirty = true;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _segmentController = TabController(length: 2, vsync: this);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(notificationCenterProvider.notifier).initialize());
      }
    });
  }

  @override
  void dispose() {
    _segmentController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 仅在快照「脏」且数据就绪时重拍未读快照；期间冻结以保持浏览稳定。
  void _ensureSnapshot() {
    if (!_snapshotDirty) return;
    final state = ref.read(notificationCenterProvider);
    if (!state.initialized || state.isInitialLoading) {
      return;
    }
    _unreadSnapshotIds = state.notifications
        .where((item) => !item.isRead)
        .map((item) => item.id)
        .toSet();
    _snapshotDirty = false;
  }

  void _onSegmentTap(int index) {
    final next = index == 0
        ? _NotificationSegment.all
        : _NotificationSegment.unread;
    if (next == _segment) return;
    setState(() {
      _segment = next;
      // 每次切入「未读」段都以当下未读为准重拍快照。
      if (next == _NotificationSegment.unread) {
        _snapshotDirty = true;
      }
    });
  }

  Future<void> _handleMobileRefresh() async {
    await ref.read(notificationCenterProvider.notifier).refreshNotifications();
    if (mounted) {
      setState(() => _snapshotDirty = true);
    }
  }

  Future<void> _handleMarkAllRead() async {
    await ref.read(notificationCenterProvider.notifier).markAllRead();
    if (mounted && widget.mobile) {
      setState(() => _snapshotDirty = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 只订阅头部与快照就绪态所需字段：轮询 tick 与已读回执只重建变化的行/页脚，
    // 不重建整页。
    final header = ref.watch(
      notificationCenterProvider.select((state) {
        return (
          filter: state.filter,
          unreadCount: state.unreadCount,
          isMarkingAllRead: state.isMarkingAllRead,
          filterUpdate: state.filterUpdate,
          hasItems: state.notifications.isNotEmpty,
          snapshotReady:
              widget.mobile && state.initialized && !state.isInitialLoading,
        );
      }),
    );

    if (widget.mobile) {
      if (!header.snapshotReady) {
        _snapshotDirty = true;
      } else {
        _ensureSnapshot();
      }
    } else {
      ref.listen(notificationCenterProvider.select((value) => value.filter), (
        previous,
        next,
      ) {
        if (previous != next && _scrollController.hasClients) {
          // Header 固定在滚动区外，结果区起点就是 minScrollExtent。
          _scrollController.jumpTo(_scrollController.position.minScrollExtent);
        }
      });
    }

    final notifier = ref.read(notificationCenterProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final filterBar = NotificationFilterBar(
      mobile: widget.mobile,
      filter: header.filter,
      onFilterChanged: notifier.applyNotificationFilter,
      filterUpdate: header.filterUpdate,
      hasPreviousItems: header.hasItems,
      onRetryFilter: notifier.refreshNotifications,
      unreadCount: header.unreadCount,
      isMarkingAllRead: header.isMarkingAllRead,
      onMarkAllRead: _handleMarkAllRead,
      mobileLeading: widget.mobile
          ? AppTabBar(
              key: const Key('mobile-notifications-segments'),
              variant: AppTabBarVariant.compact,
              controller: _segmentController!,
              onTap: _onSegmentTap,
              tabs: <Widget>[
                Tab(text: l10n.activityAll),
                Tab(text: l10n.activityUnread),
              ],
            )
          : null,
    );

    final slivers = <Widget>[
      _NotificationsBodySliver(
        mobile: widget.mobile,
        segment: _segment,
        unreadSnapshotIds: _unreadSnapshotIds,
      ),
      // 通知列表页脚常驻：loading / 失败时显示行，空闲只留上下间距
      // （桌面空列表 + 筛选失败时不占位，与原逻辑一致）。
      PagedLoadMoreFooterSliver(
        topSpacing: widget.mobile
            ? PagedFooterSpacing.md
            : PagedFooterSpacing.lg,
        bottomSpacing: PagedFooterSpacing.xl,
        padWhenIdle: true,
        watchFooter: (ref) => ref.watch(
          notificationCenterProvider.select((state) {
            if (!widget.mobile &&
                state.notifications.isEmpty &&
                state.filterUpdate.hasFailed) {
              return null;
            }
            return (
              isLoading: state.isLoadingMore,
              errorMessage: state.loadMoreErrorMessage,
            );
          }),
        ),
        onLoadMore: (ref) => unawaited(
          ref.read(notificationCenterProvider.notifier).loadMoreNotifications(),
        ),
      ),
    ];

    final pagedScroll = AppPagedLoadMoreScope(
      enabled: !widget.mobile || _segment == _NotificationSegment.all,
      canLoadMore: () => ref.read(notificationCenterProvider).canAutoLoadMore,
      onLoadMore: notifier.loadMoreNotifications,
      child: widget.mobile
          ? AppAdaptiveRefreshScrollView(
              controller: _scrollController,
              onRefresh: _handleMobileRefresh,
              // 收敛视口外预构建，避免「无感已读」把未展示卡片提前标已读。
              cacheExtent: 0,
              slivers: slivers,
            )
          : CustomScrollView(
              controller: _scrollController,
              cacheExtent: 0,
              slivers: slivers,
            ),
    );

    if (widget.mobile) {
      return Column(
        key: const Key('mobile-notifications-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          filterBar,
          SizedBox(height: spacing.sm),
          Expanded(child: pagedScroll),
        ],
      );
    }

    return AppPageRefreshScope(
      onRefresh: notifier.refreshNotifications,
      child: AppFixedHeaderLayout(
        header: Padding(
          key: const Key('desktop-notifications-page'),
          padding: EdgeInsets.only(bottom: spacing.lg),
          child: filterBar,
        ),
        child: AppFilterResultLoadingOverlay(
          isLoading: header.filterUpdate.isLoading,
          hasPreviousItems: header.hasItems,
          child: pagedScroll,
        ),
      ),
    );
  }
}

/// 通知列表本体：只订阅可见条目 id 序列与四态。
///
/// 轮询 tick / 已读回执只改变行内数据（序列不变），不重建列表；
/// 各行通过 [_NotificationRowItem] 独立订阅自己的已读态。
class _NotificationsBodySliver extends ConsumerWidget {
  const _NotificationsBodySliver({
    required this.mobile,
    required this.segment,
    required this.unreadSnapshotIds,
  });

  static const int _mobileSkeletonCount = 6;

  final bool mobile;
  final _NotificationSegment segment;
  final Set<int> unreadSnapshotIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final body = ref.watch(
      notificationCenterProvider.select((state) {
        final visible = mobile && segment == _NotificationSegment.unread
            ? state.notifications.where(
                (item) => unreadSnapshotIds.contains(item.id),
              )
            : state.notifications;
        return (
          visibleIds: visible.map((item) => item.id).join(','),
          hasNotifications: state.notifications.isNotEmpty,
          isInitialLoading: state.isInitialLoading,
          initialError: state.initialErrorMessage,
          filterFailed: state.filterUpdate.hasFailed,
        );
      }),
    );

    final spacing = context.appSpacing;
    final itemSpacing = mobile ? spacing.sm : spacing.md;
    final l10n = AppLocalizations.of(context);

    if (body.isInitialLoading && !body.hasNotifications) {
      // loading 用占位通知渲染真实卡片，由 [AppSkeletonizer] 灰化。
      final placeholders = mobile
          ? activityNotificationPlaceholders(count: _mobileSkeletonCount)
          : activityNotificationPlaceholders();
      return AppSkeletonizer.sliver(
        enabled: true,
        child: SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final isLast = index == placeholders.length - 1;
            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : itemSpacing),
              child: RepaintBoundary(
                child: NotificationCard(
                  notification: placeholders[index],
                  mobile: mobile,
                ),
              ),
            );
          }, childCount: placeholders.length),
        ),
      );
    }

    if (body.initialError != null && !body.hasNotifications) {
      final errorState = AppErrorState(
        key: Key(
          mobile ? 'mobile-notifications-error' : 'desktop-notifications-error',
        ),
        title: l10n.baseActionFailed,
        message: body.initialError!,
        onRetry: ref.read(notificationCenterProvider.notifier).reloadAll,
        retryKey: Key(
          mobile
              ? 'mobile-notifications-retry-button'
              : 'desktop-notifications-retry-button',
        ),
      );
      return mobile
          ? SliverFillRemaining(hasScrollBody: false, child: errorState)
          : SliverToBoxAdapter(child: errorState);
    }

    if (body.visibleIds.isEmpty) {
      if (!mobile && body.filterFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final emptyState = AppEmptyState(
        key: mobile ? const Key('mobile-notifications-empty') : null,
        message: !mobile
            ? l10n.activityEmptyNotificationsFiltered
            : segment == _NotificationSegment.unread
            ? l10n.activityNoUnreadNotifications
            : l10n.activityNoNotifications,
      );
      return mobile
          ? SliverFillRemaining(hasScrollBody: false, child: emptyState)
          : SliverToBoxAdapter(child: emptyState);
    }

    final ids = body.visibleIds
        .split(',')
        .map(int.parse)
        .toList(growable: false);
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final itemId = ids[index];
        final isLast = index == ids.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : itemSpacing),
          child: RepaintBoundary(
            child: _NotificationRowItem(
              itemId: itemId,
              mobile: mobile,
              snapshotUnread: mobile && unreadSnapshotIds.contains(itemId),
            ),
          ),
        );
      }, childCount: ids.length),
    );
  }
}

/// 通知单行：独立订阅自己的通知对象（已读翻转只重建本行）。
class _NotificationRowItem extends ConsumerWidget {
  const _NotificationRowItem({
    required this.itemId,
    required this.mobile,
    required this.snapshotUnread,
  });

  final int itemId;
  final bool mobile;
  final bool snapshotUnread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(
      notificationCenterProvider.select(
        (state) => _notificationById(state.notifications, itemId),
      ),
    );
    // 缺席（被删除）时整行隐藏；结构变化会重建列表清掉它。
    if (item == null) return const SizedBox.shrink();
    // 卡片被构建（展示）即视为已读，帧后上报避免在 build 中改状态。
    if (!item.isRead) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(notificationCenterProvider.notifier)
            .onNotificationDisplayed(item.id);
      });
    }
    return NotificationCard(
      notification: item,
      mobile: mobile,
      isUnread: snapshotUnread,
    );
  }
}

ActivityNotificationDto? _notificationById(
  List<ActivityNotificationDto> notifications,
  int id,
) {
  for (final item in notifications) {
    if (item.id == id) return item;
  }
  return null;
}
