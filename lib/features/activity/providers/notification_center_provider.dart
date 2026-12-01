import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

const Object _unset = Object();

@immutable
class NotificationCenterState {
  const NotificationCenterState({
    this.initialized = false,
    this.isInitialLoading = false,
    this.initialErrorMessage,
    this.unreadCount = 0,
    this.category,
    this.isMarkingAllRead = false,
    this.paged = const PagedListState<ActivityNotificationDto>(hasMore: true),
  });

  static const initial = NotificationCenterState();

  final bool initialized;
  final bool isInitialLoading;
  final String? initialErrorMessage;
  final int unreadCount;
  final String? category;
  final bool isMarkingAllRead;
  final PagedListState<ActivityNotificationDto> paged;

  FilterUpdateState get filterUpdate => paged.filterUpdate;
  bool get hasMore => paged.hasMore;
  bool get isLoadingMore => paged.isLoadingMore;
  String? get loadMoreErrorMessage => paged.loadMoreErrorMessage;
  List<ActivityNotificationDto> get notifications => paged.items;

  bool get canAutoLoadMore =>
      initialized &&
      !isInitialLoading &&
      initialErrorMessage == null &&
      paged.canAutoLoadMore;

  NotificationCenterState copyWith({
    bool? initialized,
    bool? isInitialLoading,
    Object? initialErrorMessage = _unset,
    int? unreadCount,
    Object? category = _unset,
    bool? isMarkingAllRead,
    PagedListState<ActivityNotificationDto>? paged,
  }) {
    return NotificationCenterState(
      initialized: initialized ?? this.initialized,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      initialErrorMessage: identical(initialErrorMessage, _unset)
          ? this.initialErrorMessage
          : initialErrorMessage as String?,
      unreadCount: unreadCount ?? this.unreadCount,
      category: identical(category, _unset)
          ? this.category
          : category as String?,
      isMarkingAllRead: isMarkingAllRead ?? this.isMarkingAllRead,
      paged: paged ?? this.paged,
    );
  }

  /// 30 秒轮询快照内容相等时跳过通知，避免无变化重建。
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationCenterState &&
          other.initialized == initialized &&
          other.isInitialLoading == isInitialLoading &&
          other.initialErrorMessage == initialErrorMessage &&
          other.unreadCount == unreadCount &&
          other.category == category &&
          other.isMarkingAllRead == isMarkingAllRead &&
          other.paged == paged;

  @override
  int get hashCode => Object.hash(
    initialized,
    isInitialLoading,
    initialErrorMessage,
    unreadCount,
    category,
    isMarkingAllRead,
    paged,
  );
}

/// 全局常驻通知中心，登录后通过快照轮询同步未读数与通知列表。
final notificationCenterProvider =
    NotifierProvider<NotificationCenter, NotificationCenterState>(
      NotificationCenter.new,
    );

class NotificationCenter extends Notifier<NotificationCenterState> {
  static const _pageSize = 20;
  static const _pollingInterval = Duration(seconds: 30);
  static const _readDebounceDelay = Duration(milliseconds: 400);

  Timer? _pollTimer;
  Timer? _readDebounce;
  final _filterRequests = DebouncedLatestRequest();
  int _lifecycleGeneration = 0;
  int _filterGeneration = 0;
  final _pendingReadIds = <int>{};
  final _inFlightReadIds = <int>{};

  /// 已读回执失败过的条目不再自动重试，等用户主动刷新或全部已读后恢复。
  final _failedReadIds = <int>{};

  ActivityApi get _api => ref.read(activityApiProvider);
  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  NotificationCenterState build() {
    final sessionStore = ref.watch(sessionStoreProvider);
    var lastHasSession = sessionStore.hasSession;

    void handleSessionChanged() {
      if (!ref.mounted) return;
      final hasSession = sessionStore.hasSession;
      if (hasSession == lastHasSession) return;
      lastHasSession = hasSession;
      if (hasSession) {
        initialize();
      } else {
        _teardown();
      }
    }

    sessionStore.addListener(handleSessionChanged);
    ref.onDispose(() {
      sessionStore.removeListener(handleSessionChanged);
      _pollTimer?.cancel();
      _readDebounce?.cancel();
      _filterRequests.dispose();
    });
    if (lastHasSession) scheduleMicrotask(initialize);
    return NotificationCenterState.initial;
  }

  Future<void> initialize() async {
    if (!ref.mounted || state.initialized || state.isInitialLoading) return;
    await reloadAll();
  }

  Future<void> reloadAll() async {
    final generation = ++_lifecycleGeneration;
    _pollTimer?.cancel();
    _filterRequests.cancel();
    _filterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      isInitialLoading: true,
      initialErrorMessage: null,
      paged: state.paged.copyWith(filterUpdate: const FilterUpdateState.idle()),
    );
    try {
      final bootstrap = await _api.getBootstrap(
        notificationCategory: state.category,
        taskScope: ActivityTaskRunScope.operations,
      );
      if (!ref.mounted || generation != _lifecycleGeneration) return;
      final items = _preparePage(bootstrap.notifications.items);
      state = state.copyWith(
        initialized: true,
        isInitialLoading: false,
        initialErrorMessage: null,
        unreadCount: bootstrap.unreadCount,
        paged:
            PagedListState<ActivityNotificationDto>.fromFirstPage(
              bootstrap.notifications,
            ).copyWith(
              items: items,
              hasMore: items.length < bootstrap.notifications.total,
            ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _lifecycleGeneration) return;
      state = state.copyWith(
        isInitialLoading: false,
        initialErrorMessage: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorNotificationLoadFailed,
        ),
      );
    }
    _startPolling(generation);
  }

  void _startPolling(int generation) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollingInterval, (_) {
      if (generation == _lifecycleGeneration) _refreshFromPolling();
    });
  }

  Future<void> applyCategory(String? category) {
    if (state.category == category) return Future.value();
    _filterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      category: category,
      paged: state.paged.copyWith(
        filterUpdate: const FilterUpdateState.waiting(),
        isLoadingMore: false,
        loadMoreErrorMessage: null,
      ),
    );
    return _filterRequests.schedule(_refreshNotifications);
  }

  Future<void> refreshNotifications() {
    _filterGeneration++;
    _failedReadIds.clear();
    state = state.copyWith(
      paged: state.paged.copyWith(
        isLoadingMore: false,
        filterUpdate: const FilterUpdateState.loading(),
        loadMoreErrorMessage: null,
      ),
    );
    return _filterRequests.runNow(_refreshNotifications);
  }

  Future<void> _refreshNotifications(int requestId) async {
    if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
    final category = state.category;
    state = state.copyWith(
      paged: state.paged.copyWith(
        filterUpdate: const FilterUpdateState.loading(),
      ),
    );
    try {
      final response = await _api.getNotifications(
        page: 1,
        pageSize: _pageSize,
        category: category,
      );
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final items = _preparePage(response.items);
      state = state.copyWith(
        paged: PagedListState<ActivityNotificationDto>.fromFirstPage(
          response,
        ).copyWith(items: items, hasMore: items.length < response.total),
      );
    } catch (error) {
      if (!ref.mounted || !_filterRequests.isCurrent(requestId)) return;
      final message = ref.apiErrorMessage(
        error,
        fallback: _l10n.errorNotificationFilterRefreshFailed,
      );
      state = state.copyWith(
        paged: state.paged.copyWith(
          filterUpdate: FilterUpdateState.failed(message),
        ),
      );
    }
  }

  Future<void> loadMoreNotifications() async {
    final paged = state.paged;
    if (paged.isLoadingMore || !paged.filterUpdate.isIdle || !paged.hasMore) {
      return;
    }
    state = state.copyWith(
      paged: paged.copyWith(isLoadingMore: true, loadMoreErrorMessage: null),
    );
    final generation = _filterGeneration;
    try {
      final response = await _api.getNotifications(
        page: paged.currentPage + 1,
        pageSize: _pageSize,
        category: state.category,
      );
      if (!ref.mounted || generation != _filterGeneration) return;
      final current = state.paged;
      final seen = {for (final item in current.items) item.id};
      final items = _withInFlightReads([
        ...current.items,
        ...response.items.where((item) => seen.add(item.id)),
      ]);
      state = state.copyWith(
        paged: current.copyWith(
          items: items,
          currentPage: response.page,
          total: response.total,
          hasMore: items.length < response.total,
          loadMoreErrorMessage: null,
          isLoadingMore: false,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _filterGeneration) return;
      state = state.copyWith(
        paged: state.paged.copyWith(
          loadMoreErrorMessage: ref.apiErrorMessage(
            error,
            fallback: _l10n.errorLoadMoreNotificationsFailed,
          ),
          isLoadingMore: false,
        ),
      );
    }
  }

  void onNotificationDisplayed(int id) {
    final item = state.notifications.where((e) => e.id == id).firstOrNull;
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
    final ids = _pendingReadIds.toList();
    _pendingReadIds.clear();
    _inFlightReadIds.addAll(ids);
    state = state.copyWith(
      paged: state.paged.copyWith(
        items: _setLocalRead(state.notifications, ids, isRead: true),
      ),
    );
    try {
      final result = await _api.markNotificationsRead(ids);
      if (ref.mounted) state = state.copyWith(unreadCount: result.unreadCount);
    } catch (_) {
      _failedReadIds.addAll(ids);
      if (ref.mounted) {
        state = state.copyWith(
          paged: state.paged.copyWith(
            items: _setLocalRead(state.notifications, ids, isRead: false),
          ),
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
    final previousUnread = state.unreadCount;
    state = state.copyWith(
      isMarkingAllRead: true,
      paged: state.paged.copyWith(
        items: [
          for (final item in state.notifications)
            item.isRead ? item : item.copyWith(isRead: true),
        ],
      ),
      unreadCount: 0,
    );
    try {
      final result = await _api.markAllNotificationsRead();
      if (ref.mounted) state = state.copyWith(unreadCount: result.unreadCount);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          paged: state.paged.copyWith(items: previous),
          unreadCount: previousUnread,
        );
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isMarkingAllRead: false);
    }
  }

  Future<void> _refreshFromPolling() async {
    try {
      final category = state.category;
      final (notifications, unread) = await (
        _api.getNotifications(page: 1, pageSize: _pageSize, category: category),
        _api.getNotifications(page: 1, pageSize: 1, isRead: false),
      ).wait;
      if (!ref.mounted) return;
      var nextPaged = state.paged;
      if (state.category == category && state.filterUpdate.isIdle) {
        final items = _preparePage(notifications.items);
        if (nextPaged.currentPage > 1) {
          // 已翻页时只就地更新首页命中的条目，避免截断后续页导致滚动回弹。
          final freshById = {for (final item in items) item.id: item};
          if (freshById.isNotEmpty) {
            nextPaged = nextPaged.copyWith(
              items: _withInFlightReads([
                for (final item in nextPaged.items) freshById[item.id] ?? item,
              ]),
            );
          }
        } else {
          nextPaged = PagedListState<ActivityNotificationDto>.fromFirstPage(
            notifications,
          ).copyWith(items: items, hasMore: items.length < notifications.total);
        }
      }
      state = state.copyWith(paged: nextPaged, unreadCount: unread.total);
    } catch (_) {
      // 轮询失败保持上次快照，等待下一周期重试。
    }
  }

  void _teardown() {
    _lifecycleGeneration++;
    _filterGeneration++;
    _pollTimer?.cancel();
    _filterRequests.cancel();
    _readDebounce?.cancel();
    _pendingReadIds.clear();
    _inFlightReadIds.clear();
    _failedReadIds.clear();
    state = NotificationCenterState.initial;
  }

  List<ActivityNotificationDto> _preparePage(
    List<ActivityNotificationDto> items,
  ) {
    final sorted = List<ActivityNotificationDto>.of(items)
      ..sort(
        (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
          a.createdAt?.millisecondsSinceEpoch ?? 0,
        ),
      );
    return _withInFlightReads(sorted);
  }

  List<ActivityNotificationDto> _withInFlightReads(
    List<ActivityNotificationDto> items,
  ) => _inFlightReadIds.isEmpty
      ? items
      : _setLocalRead(items, _inFlightReadIds, isRead: true);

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
}
