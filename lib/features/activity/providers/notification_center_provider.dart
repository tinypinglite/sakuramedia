import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';

const Object _sentinel = Object();

enum NotificationConnectionState { connecting, polling }

@immutable
class NotificationCenterState {
  const NotificationCenterState({
    this.initialized = false,
    this.isInitialLoading = false,
    this.initialErrorMessage,
    this.unreadCount = 0,
    this.connectionState = NotificationConnectionState.connecting,
    this.connectionMessage,
    this.filter = ActivityNotificationFilterState.initial,
    this.filterUpdate = const FilterUpdateState.idle(),
    this.hasMore = true,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.loadMoreErrorMessage,
    this.refreshErrorMessage,
    this.isMarkingAllRead = false,
    this.notifications = const <ActivityNotificationDto>[],
  });

  static const NotificationCenterState initial = NotificationCenterState();

  final bool initialized;
  final bool isInitialLoading;
  final String? initialErrorMessage;
  final int unreadCount;
  final NotificationConnectionState connectionState;
  final String? connectionMessage;
  final ActivityNotificationFilterState filter;
  final FilterUpdateState filterUpdate;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;
  final String? loadMoreErrorMessage;
  final String? refreshErrorMessage;
  final bool isMarkingAllRead;
  final List<ActivityNotificationDto> notifications;

  bool get isPollingFallback =>
      connectionState == NotificationConnectionState.polling;

  /// 当前是否允许自动请求下一页；失败后只保留页脚的显式重试。
  bool get canAutoLoadMore =>
      initialized &&
      !isInitialLoading &&
      initialErrorMessage == null &&
      filterUpdate.isIdle &&
      !isRefreshing &&
      hasMore &&
      !isLoadingMore &&
      loadMoreErrorMessage == null;

  NotificationCenterState copyWith({
    bool? initialized,
    bool? isInitialLoading,
    Object? initialErrorMessage = _sentinel,
    int? unreadCount,
    NotificationConnectionState? connectionState,
    Object? connectionMessage = _sentinel,
    ActivityNotificationFilterState? filter,
    FilterUpdateState? filterUpdate,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isRefreshing,
    Object? loadMoreErrorMessage = _sentinel,
    Object? refreshErrorMessage = _sentinel,
    bool? isMarkingAllRead,
    List<ActivityNotificationDto>? notifications,
  }) {
    return NotificationCenterState(
      initialized: initialized ?? this.initialized,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      initialErrorMessage: identical(initialErrorMessage, _sentinel)
          ? this.initialErrorMessage
          : initialErrorMessage as String?,
      unreadCount: unreadCount ?? this.unreadCount,
      connectionState: connectionState ?? this.connectionState,
      connectionMessage: identical(connectionMessage, _sentinel)
          ? this.connectionMessage
          : connectionMessage as String?,
      filter: filter ?? this.filter,
      filterUpdate: filterUpdate ?? this.filterUpdate,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      loadMoreErrorMessage: identical(loadMoreErrorMessage, _sentinel)
          ? this.loadMoreErrorMessage
          : loadMoreErrorMessage as String?,
      refreshErrorMessage: identical(refreshErrorMessage, _sentinel)
          ? this.refreshErrorMessage
          : refreshErrorMessage as String?,
      isMarkingAllRead: isMarkingAllRead ?? this.isMarkingAllRead,
      notifications: List<ActivityNotificationDto>.unmodifiable(
        notifications ?? this.notifications,
      ),
    );
  }

  /// 内容相等：Riverpod 默认按 `==` 决定要不要通知订阅者（`updateShouldNotify`），
  /// 全等时跳过通知，30 秒轮询 tick / 已读回执无实质变化就不会凭空重建。
  /// 必须覆盖全部字段：漏比的字段会静默丢掉该字段的更新。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationCenterState &&
        other.initialized == initialized &&
        other.isInitialLoading == isInitialLoading &&
        other.initialErrorMessage == initialErrorMessage &&
        other.unreadCount == unreadCount &&
        other.connectionState == connectionState &&
        other.connectionMessage == connectionMessage &&
        other.filter == filter &&
        other.filterUpdate == filterUpdate &&
        other.hasMore == hasMore &&
        other.isLoadingMore == isLoadingMore &&
        other.isRefreshing == isRefreshing &&
        other.loadMoreErrorMessage == loadMoreErrorMessage &&
        other.refreshErrorMessage == refreshErrorMessage &&
        other.isMarkingAllRead == isMarkingAllRead &&
        listEquals(other.notifications, notifications);
  }

  @override
  int get hashCode => Object.hash(
    initialized,
    isInitialLoading,
    initialErrorMessage,
    unreadCount,
    connectionState,
    connectionMessage,
    filter,
    filterUpdate,
    hasMore,
    isLoadingMore,
    isRefreshing,
    loadMoreErrorMessage,
    refreshErrorMessage,
    isMarkingAllRead,
    Object.hashAll(notifications),
  );
}

/// 全局常驻通知中心，登录后通过通知列表快照轮询。
final notificationCenterProvider =
    NotifierProvider<NotificationCenter, NotificationCenterState>(
      NotificationCenter.new,
    );

class NotificationCenter extends Notifier<NotificationCenterState> {
  static const int _pageSize = 20;
  static const Duration _pollingInterval = Duration(seconds: 30);
  static const Duration _readDebounceDelay = Duration(milliseconds: 400);

  SessionStore? _sessionStore;
  bool _lastHasSession = false;
  Timer? _pollTimer;
  Timer? _readDebounce;
  int _nextPage = 1;
  late final DebouncedLatestRequest _filterRequests = DebouncedLatestRequest();
  int _lifecycleGeneration = 0;
  int _notificationFilterGeneration = 0;
  final Set<int> _pendingReadIds = <int>{};
  final Set<int> _inFlightReadIds = <int>{};

  /// 已读回执失败过的通知：失败回滚为未读后，行重建会再次触发
  /// [onNotificationDisplayed]，无抑制会形成无退避的重试风暴。
  /// 只在用户主动刷新（下拉 / 切筛选 / 全部已读）时清空给一次新机会。
  final Set<int> _failedReadIds = <int>{};

  @override
  NotificationCenterState build() {
    final sessionStore = ref.watch(sessionStoreProvider);
    _sessionStore = sessionStore;
    _lastHasSession = sessionStore.hasSession;
    sessionStore.addListener(_handleSessionChanged);
    ref.onDispose(() {
      sessionStore.removeListener(_handleSessionChanged);
      _pollTimer?.cancel();
      _readDebounce?.cancel();
      _filterRequests.dispose();
    });
    if (_lastHasSession) scheduleMicrotask(initialize);
    return NotificationCenterState.initial;
  }

  void _handleSessionChanged() {
    if (!ref.mounted) return;
    final hasSession = _sessionStore?.hasSession ?? false;
    if (hasSession == _lastHasSession) return;
    _lastHasSession = hasSession;
    if (hasSession) {
      unawaited(initialize());
    } else {
      _teardown();
    }
  }

  Future<void> initialize() async {
    if (!ref.mounted || state.initialized || state.isInitialLoading) return;
    await reloadAll();
  }

  Future<void> reloadAll() async {
    final generation = ++_lifecycleGeneration;
    _pollTimer?.cancel();
    _filterRequests.cancel();
    _notificationFilterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      isInitialLoading: true,
      initialErrorMessage: null,
      refreshErrorMessage: null,
      filterUpdate: const FilterUpdateState.idle(),
      connectionState: NotificationConnectionState.connecting,
      connectionMessage: ref
          .read(appLocalizationsProvider)
          .activityConnectionConnectingNotifications,
    );
    try {
      final bootstrap = await _loadBootstrapState();
      if (!ref.mounted || generation != _lifecycleGeneration) return;
      _applyBootstrapState(bootstrap);
      state = state.copyWith(
        initialized: true,
        isInitialLoading: false,
        initialErrorMessage: null,
        connectionState: NotificationConnectionState.polling,
        connectionMessage: ref
            .read(appLocalizationsProvider)
            .activityConnectionPollingNotifications,
      );
      _startPolling(generation);
    } catch (error) {
      if (!ref.mounted || generation != _lifecycleGeneration) return;
      state = state.copyWith(
        isInitialLoading: false,
        initialErrorMessage: ref.apiErrorMessage(
          error,
          fallback: ref
              .read(appLocalizationsProvider)
              .errorNotificationLoadFailed,
        ),
        connectionState: NotificationConnectionState.polling,
        connectionMessage: ref
            .read(appLocalizationsProvider)
            .activityConnectionNotificationSyncFailed,
      );
      _startPolling(generation);
    }
  }

  void _startPolling(int generation) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollingInterval, (_) {
      if (generation == _lifecycleGeneration) unawaited(_refreshFromPolling());
    });
  }

  Future<void> applyNotificationFilter(ActivityNotificationFilterState next) {
    if (state.filter == next) return Future<void>.value();
    _notificationFilterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      filter: next,
      filterUpdate: const FilterUpdateState.waiting(),
      isRefreshing: true,
      isLoadingMore: false,
      refreshErrorMessage: null,
      loadMoreErrorMessage: null,
    );
    return _filterRequests.schedule(_refreshNotifications);
  }

  Future<void> refreshNotifications() {
    _notificationFilterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      isRefreshing: true,
      isLoadingMore: false,
      filterUpdate: const FilterUpdateState.loading(),
      refreshErrorMessage: null,
      loadMoreErrorMessage: null,
    );
    return _filterRequests.runNow(_refreshNotifications);
  }

  Future<void> _refreshNotifications(int requestId) async {
    if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
    final filter = state.filter;
    state = state.copyWith(filterUpdate: const FilterUpdateState.loading());
    try {
      final response = await ref
          .read(activityApiProvider)
          .getNotifications(
            page: 1,
            pageSize: _pageSize,
            category: filter.category,
          );
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final notifications = _withInFlightReadOverrides(
        _sortNotifications(response.items),
      );
      _nextPage = response.page + 1;
      state = state.copyWith(
        notifications: notifications,
        hasMore: notifications.length < response.total,
        loadMoreErrorMessage: null,
        refreshErrorMessage: null,
        filterUpdate: const FilterUpdateState.idle(),
      );
    } catch (error) {
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final message = ref.apiErrorMessage(
        error,
        fallback: ref
            .read(appLocalizationsProvider)
            .errorNotificationFilterRefreshFailed,
      );
      state = state.copyWith(
        refreshErrorMessage: message,
        filterUpdate: FilterUpdateState.failed(message),
      );
    } finally {
      if (ref.mounted && _filterRequests.isCurrent(requestId)) {
        state = state.copyWith(isRefreshing: false);
      }
    }
  }

  Future<void> loadMoreNotifications() async {
    if (state.isLoadingMore ||
        state.isRefreshing ||
        !state.filterUpdate.isIdle ||
        !state.hasMore) {
      return;
    }
    state = state.copyWith(isLoadingMore: true, loadMoreErrorMessage: null);
    final generation = _notificationFilterGeneration;
    try {
      final response = await ref
          .read(activityApiProvider)
          .getNotifications(
            page: _nextPage,
            pageSize: _pageSize,
            category: state.filter.category,
          );
      if (!ref.mounted || generation != _notificationFilterGeneration) return;
      final ids = state.notifications.map((item) => item.id).toSet();
      final notifications =
          _withInFlightReadOverrides(<ActivityNotificationDto>[
            ...state.notifications,
            ...response.items.where((item) => ids.add(item.id)),
          ]);
      _nextPage = response.page + 1;
      state = state.copyWith(
        notifications: notifications,
        hasMore: notifications.length < response.total,
        loadMoreErrorMessage: null,
      );
    } catch (error) {
      if (ref.mounted && generation == _notificationFilterGeneration) {
        state = state.copyWith(
          loadMoreErrorMessage: ref.apiErrorMessage(
            error,
            fallback: ref
                .read(appLocalizationsProvider)
                .errorLoadMoreNotificationsFailed,
          ),
        );
      }
    } finally {
      if (ref.mounted && generation == _notificationFilterGeneration) {
        state = state.copyWith(isLoadingMore: false);
      }
    }
  }

  void onNotificationDisplayed(int id) {
    final item = _findNotification(state.notifications, id);
    if (item == null ||
        item.isRead ||
        _inFlightReadIds.contains(id) ||
        _pendingReadIds.contains(id) ||
        _failedReadIds.contains(id)) {
      return;
    }
    _pendingReadIds.add(id);
    _readDebounce?.cancel();
    _readDebounce = Timer(_readDebounceDelay, _flushPendingReads);
  }

  Future<void> _flushPendingReads() async {
    if (!ref.mounted || _pendingReadIds.isEmpty) return;
    final ids = _pendingReadIds.toList(growable: false);
    _pendingReadIds.clear();
    _inFlightReadIds.addAll(ids);
    state = state.copyWith(
      notifications: _setLocalRead(state.notifications, ids, isRead: true),
    );
    try {
      final result = await ref
          .read(activityApiProvider)
          .markNotificationsRead(ids);
      if (ref.mounted) state = state.copyWith(unreadCount: result.unreadCount);
    } catch (_) {
      // 失败后抑制自动重试（行回滚为未读会再次触发 onNotificationDisplayed），
      // 等用户主动刷新再给一次机会。
      _failedReadIds.addAll(ids);
      if (ref.mounted) {
        state = state.copyWith(
          notifications: _setLocalRead(state.notifications, ids, isRead: false),
        );
      }
    } finally {
      _inFlightReadIds.removeAll(ids);
    }
  }

  Future<void> markAllRead() async {
    if (!ref.mounted || state.isMarkingAllRead) return;
    _readDebounce?.cancel();
    _pendingReadIds.clear();
    _failedReadIds.clear();
    final previous = state.notifications;
    final unread = state.unreadCount;
    state = state.copyWith(
      isMarkingAllRead: true,
      notifications: <ActivityNotificationDto>[
        for (final item in state.notifications)
          item.isRead ? item : item.copyWith(isRead: true),
      ],
      unreadCount: 0,
    );
    try {
      final result = await ref
          .read(activityApiProvider)
          .markAllNotificationsRead();
      if (ref.mounted) state = state.copyWith(unreadCount: result.unreadCount);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(notifications: previous, unreadCount: unread);
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isMarkingAllRead: false);
    }
  }

  Future<void> _refreshFromPolling() async {
    try {
      final filter = state.filter;
      final api = ref.read(activityApiProvider);
      // 两个请求必须一起 await：只 await 第一个时，第二个失败会变成
      // 未处理异步异常（测试/真机上都会冒出来）。
      final results = await Future.wait<Object>([
        api.getNotifications(
          page: 1,
          pageSize: _pageSize,
          category: filter.category,
        ),
        api.getNotifications(page: 1, pageSize: 1, isRead: false),
      ]);
      final notifications =
          results[0] as PaginatedResponseDto<ActivityNotificationDto>;
      final unread =
          results[1] as PaginatedResponseDto<ActivityNotificationDto>;
      if (!ref.mounted) return;
      if (state.filter == filter && state.filterUpdate.isIdle) {
        final items = _withInFlightReadOverrides(
          _sortNotifications(notifications.items),
        );
        if (_nextPage > 2) {
          // 已翻页：只按 id 就地刷新首页命中的条目，保留已加载的后续页。
          // 整体替换会把列表截回第一页并重置 _nextPage，页面在底部滚动时表现为
          // 列表塌缩、视口回弹闪屏，并让自动加载更多反复重拉第二页。
          state = state.copyWith(
            notifications: _patchLoadedNotifications(
              state.notifications,
              items,
            ),
          );
        } else {
          _nextPage = notifications.page + 1;
          state = state.copyWith(
            notifications: items,
            hasMore: items.length < notifications.total,
            loadMoreErrorMessage: null,
            refreshErrorMessage: null,
          );
        }
      }
      state = state.copyWith(
        unreadCount: unread.total,
        connectionState: NotificationConnectionState.polling,
        connectionMessage: ref
            .read(appLocalizationsProvider)
            .activityConnectionPollingNotifications,
      );
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          connectionState: NotificationConnectionState.polling,
          connectionMessage: ref
              .read(appLocalizationsProvider)
              .activityConnectionNotificationSyncFailed,
        );
      }
    }
  }

  void _teardown() {
    _lifecycleGeneration++;
    _notificationFilterGeneration++;
    _pollTimer?.cancel();
    _filterRequests.cancel();
    _readDebounce?.cancel();
    _pendingReadIds.clear();
    _inFlightReadIds.clear();
    _failedReadIds.clear();
    _nextPage = 1;
    state = NotificationCenterState.initial;
  }

  /// 通知中心不按任务筛选，bootstrap 里的任务快照固定走 `operations` 范围，
  /// 不把定时成功的例行记录带进通知页的响应。
  Future<ActivityBootstrapDto> _loadBootstrapState() => ref
      .read(activityApiProvider)
      .getBootstrap(
        notificationCategory: state.filter.category,
        taskScope: ActivityTaskRunScope.operations,
      );

  void _applyBootstrapState(ActivityBootstrapDto response) {
    final notifications = _withInFlightReadOverrides(
      _sortNotifications(response.notifications.items),
    );
    _nextPage = response.notifications.page + 1;
    state = state.copyWith(
      notifications: notifications,
      unreadCount: response.unreadCount,
      hasMore: notifications.length < response.notifications.total,
      loadMoreErrorMessage: null,
      refreshErrorMessage: null,
    );
  }

  List<ActivityNotificationDto> _setLocalRead(
    List<ActivityNotificationDto> source,
    Iterable<int> ids, {
    required bool isRead,
  }) {
    final idSet = ids.toSet();
    return [
      for (final item in source)
        idSet.contains(item.id) && item.isRead != isRead
            ? item.copyWith(isRead: isRead)
            : item,
    ];
  }

  ActivityNotificationDto? _findNotification(
    List<ActivityNotificationDto> source,
    int id,
  ) {
    for (final item in source) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// 服务端快照落地前的在途已读保护：本地已置读、请求尚未回执的条目，
  /// 若快照仍是未读（轮询发起早于已读提交），直接写回会把刚读过的行翻回未读。
  /// 已读回执只更新 [unreadCount]，不修复列表条目，所以这里统一覆盖。
  List<ActivityNotificationDto> _withInFlightReadOverrides(
    List<ActivityNotificationDto> items,
  ) {
    if (_inFlightReadIds.isEmpty) return items;
    return _setLocalRead(items, _inFlightReadIds, isRead: true);
  }

  /// 已翻页时的轮询合并：按 id 就地更新已加载条目，不增删条目、不重置
  /// [_nextPage] / [NotificationCenterState.hasMore]。
  List<ActivityNotificationDto> _patchLoadedNotifications(
    List<ActivityNotificationDto> currentItems,
    List<ActivityNotificationDto> freshItems,
  ) {
    final freshById = <int, ActivityNotificationDto>{
      for (final item in freshItems) item.id: item,
    };
    if (freshById.isEmpty) return currentItems;
    return _withInFlightReadOverrides(<ActivityNotificationDto>[
      for (final item in currentItems) freshById[item.id] ?? item,
    ]);
  }

  List<ActivityNotificationDto> _sortNotifications(
    List<ActivityNotificationDto> items,
  ) {
    final sorted = List<ActivityNotificationDto>.from(items);
    sorted.sort((left, right) {
      final leftAt = left.createdAt?.millisecondsSinceEpoch ?? 0;
      final rightAt = right.createdAt?.millisecondsSinceEpoch ?? 0;
      return rightAt.compareTo(leftAt);
    });
    return sorted;
  }
}
