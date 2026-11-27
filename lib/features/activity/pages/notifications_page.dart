import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/providers/notification_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/notification_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 通知中心页（桌面/移动共用，移动端额外维护未读分段与冻结的未读快照）。
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

enum _NotificationSegment { all, unread }

class _NotificationsPageState extends ConsumerState<NotificationsPage>
    with SingleTickerProviderStateMixin {
  final _scrollController = ScrollController();

  TabController? _segmentController;
  _NotificationSegment _segment = _NotificationSegment.all;
  Set<int> _unreadSnapshotIds = const {};
  bool _snapshotDirty = true;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _segmentController = TabController(length: 2, vsync: this);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(notificationCenterProvider.notifier).initialize();
      }
    });
  }

  @override
  void dispose() {
    _segmentController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncUnreadSnapshot(bool ready) {
    if (!ready) {
      _snapshotDirty = true;
      return;
    }
    if (!_snapshotDirty) return;
    final state = ref.read(notificationCenterProvider);
    _unreadSnapshotIds = {
      for (final item in state.notifications)
        if (!item.isRead) item.id,
    };
    _snapshotDirty = false;
  }

  void _onSegmentTap(int index) {
    final next = index == 0
        ? _NotificationSegment.all
        : _NotificationSegment.unread;
    if (next == _segment) return;
    setState(() {
      _segment = next;
      if (next == _NotificationSegment.unread) _snapshotDirty = true;
    });
  }

  Future<void> _handleMobileRefresh() async {
    await ref.read(notificationCenterProvider.notifier).refreshNotifications();
    if (mounted) setState(() => _snapshotDirty = true);
  }

  Future<void> _handleMarkAllRead() async {
    await ref.read(notificationCenterProvider.notifier).markAllRead();
    if (mounted && widget.mobile) setState(() => _snapshotDirty = true);
  }

  @override
  Widget build(BuildContext context) {
    final pageState = ref.watch(
      notificationCenterProvider.select(
        (s) => (
          isFilterLoading: s.filterUpdate.isLoading,
          hasItems: s.notifications.isNotEmpty,
          snapshotReady: widget.mobile && s.initialized && !s.isInitialLoading,
        ),
      ),
    );

    if (widget.mobile) {
      _syncUnreadSnapshot(pageState.snapshotReady);
    } else {
      ref.listen(notificationCenterProvider.select((s) => s.category), (
        previous,
        next,
      ) {
        if (previous != next && _scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.minScrollExtent);
        }
      });
    }

    final notifier = ref.read(notificationCenterProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final filterBar = NotificationFilterBar(
      mobile: widget.mobile,
      onMarkAllRead: _handleMarkAllRead,
      mobileLeading: widget.mobile
          ? AppTabBar(
              key: const Key('mobile-notifications-segments'),
              variant: AppTabBarVariant.compact,
              controller: _segmentController!,
              onTap: _onSegmentTap,
              tabs: [
                Tab(text: l10n.activityAll),
                Tab(text: l10n.activityUnread),
              ],
            )
          : null,
    );

    final slivers = [
      _NotificationsBodySliver(
        mobile: widget.mobile,
        segment: _segment,
        unreadSnapshotIds: _unreadSnapshotIds,
      ),
      _NotificationsLoadMoreFooterSliver(mobile: widget.mobile),
    ];

    final pagedScroll = AppPagedLoadMoreScope(
      enabled: !widget.mobile || _segment == _NotificationSegment.all,
      canLoadMore: () => ref.read(notificationCenterProvider).canAutoLoadMore,
      onLoadMore: notifier.loadMoreNotifications,
      child: widget.mobile
          ? AppAdaptiveRefreshScrollView(
              controller: _scrollController,
              onRefresh: _handleMobileRefresh,
              // 收敛视口外预构建，避免卡片尚未展示就被标已读。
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
          isLoading: pageState.isFilterLoading,
          hasPreviousItems: pageState.hasItems,
          child: pagedScroll,
        ),
      ),
    );
  }
}

class _NotificationsBodySliver extends ConsumerWidget {
  const _NotificationsBodySliver({
    required this.mobile,
    required this.segment,
    required this.unreadSnapshotIds,
  });

  final bool mobile;
  final _NotificationSegment segment;
  final Set<int> unreadSnapshotIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationCenterProvider);
    final spacing = context.appSpacing;
    final itemSpacing = mobile ? spacing.sm : spacing.md;
    final l10n = AppLocalizations.of(context);

    if (state.isInitialLoading && state.notifications.isEmpty) {
      final placeholders = activityNotificationPlaceholders(
        count: mobile ? 6 : 5,
      );
      return AppSkeletonizer.sliver(
        enabled: true,
        child: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: EdgeInsets.only(
                bottom: index == placeholders.length - 1 ? 0 : itemSpacing,
              ),
              child: NotificationCard(
                notification: placeholders[index],
                mobile: mobile,
              ),
            ),
            childCount: placeholders.length,
          ),
        ),
      );
    }

    if (state.initialErrorMessage != null && state.notifications.isEmpty) {
      final errorState = AppErrorState(
        key: Key(
          mobile ? 'mobile-notifications-error' : 'desktop-notifications-error',
        ),
        title: l10n.baseActionFailed,
        message: state.initialErrorMessage!,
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

    final visible = mobile && segment == _NotificationSegment.unread
        ? [
            for (final item in state.notifications)
              if (unreadSnapshotIds.contains(item.id)) item,
          ]
        : state.notifications;

    if (visible.isEmpty) {
      if (!mobile && state.filterUpdate.hasFailed) {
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

    final notifier = ref.read(notificationCenterProvider.notifier);
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = visible[index];
        if (!item.isRead) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            notifier.onNotificationDisplayed(item.id);
          });
        }
        return Padding(
          padding: EdgeInsets.only(
            bottom: index == visible.length - 1 ? 0 : itemSpacing,
          ),
          child: RepaintBoundary(
            child: NotificationCard(
              notification: item,
              mobile: mobile,
              isUnread: mobile && unreadSnapshotIds.contains(item.id),
            ),
          ),
        );
      }, childCount: visible.length),
    );
  }
}

class _NotificationsLoadMoreFooterSliver extends ConsumerWidget {
  const _NotificationsLoadMoreFooterSliver({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final footer = ref.watch(
      notificationCenterProvider.select((s) {
        if (!mobile && s.notifications.isEmpty && s.filterUpdate.hasFailed) {
          return null;
        }
        return (
          isLoading: s.isLoadingMore,
          errorMessage: s.loadMoreErrorMessage,
        );
      }),
    );
    if (footer == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final spacing = context.appSpacing;
    final active = footer.isLoading || footer.errorMessage != null;
    return SliverToBoxAdapter(
      child: Column(
        children: [
          SizedBox(height: mobile ? spacing.md : spacing.lg),
          if (active)
            AppPagedLoadMoreFooter(
              isLoading: footer.isLoading,
              errorMessage: footer.errorMessage,
              onRetry: () => ref
                  .read(notificationCenterProvider.notifier)
                  .loadMoreNotifications(),
            ),
          SizedBox(height: spacing.xl),
        ],
      ),
    );
  }
}
