import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/app_version_info_state.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/platform/clipboard_copy.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/activity/data/announcements_api.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 公告已读/已确认状态。生产在应用组合根注入 SharedPreferences 实现。
final announcementStateStoreProvider = Provider<AnnouncementStateStore>(
  (ref) => InMemoryAnnouncementStateStore(),
);

abstract class AnnouncementStateStore {
  DateTime? get lastSeenAt;

  Set<String> get acknowledgedIds;

  Future<void> markSeen(DateTime publishedAt);

  Future<void> acknowledge(Iterable<String> ids);
}

class SharedPreferencesAnnouncementStateStore
    implements AnnouncementStateStore {
  SharedPreferencesAnnouncementStateStore(this._preferences);

  static const String lastSeenAtKey = 'announcements.last_seen_at';
  static const String acknowledgedIdsKey = 'announcements.acknowledged_ids';

  final SharedPreferences _preferences;

  static Future<AnnouncementStateStore> create() async {
    final preferences = await SharedPreferences.getInstance();
    return SharedPreferencesAnnouncementStateStore(preferences);
  }

  @override
  DateTime? get lastSeenAt {
    final rawValue = _preferences.getString(lastSeenAtKey);
    return rawValue == null ? null : DateTime.tryParse(rawValue);
  }

  @override
  Set<String> get acknowledgedIds =>
      (_preferences.getStringList(acknowledgedIdsKey) ?? const <String>[])
          .toSet();

  @override
  Future<void> markSeen(DateTime publishedAt) async {
    final previous = lastSeenAt;
    if (previous != null && !publishedAt.isAfter(previous)) {
      return;
    }
    try {
      await _preferences.setString(
        lastSeenAtKey,
        publishedAt.toUtc().toIso8601String(),
      );
    } catch (_) {
      // 本地记录失败不阻塞 UI；最坏情况下下次再提示一次。
    }
  }

  @override
  Future<void> acknowledge(Iterable<String> ids) async {
    final merged = <String>{...acknowledgedIds, ...ids};
    try {
      await _preferences.setStringList(
        acknowledgedIdsKey,
        merged.toList(growable: false),
      );
    } catch (_) {
      // 确认失败时仍允许关闭弹窗，避免用户被无法关闭的界面卡住。
    }
  }
}

class InMemoryAnnouncementStateStore implements AnnouncementStateStore {
  InMemoryAnnouncementStateStore({
    DateTime? lastSeenAt,
    Iterable<String> acknowledgedIds = const <String>[],
  }) : _lastSeenAt = lastSeenAt,
       _acknowledgedIds = acknowledgedIds.toSet();

  DateTime? _lastSeenAt;
  final Set<String> _acknowledgedIds;

  @override
  DateTime? get lastSeenAt => _lastSeenAt;

  @override
  Set<String> get acknowledgedIds => Set<String>.unmodifiable(_acknowledgedIds);

  @override
  Future<void> markSeen(DateTime publishedAt) async {
    final previous = _lastSeenAt;
    if (previous == null || publishedAt.isAfter(previous)) {
      _lastSeenAt = publishedAt;
    }
  }

  @override
  Future<void> acknowledge(Iterable<String> ids) async {
    _acknowledgedIds.addAll(ids);
  }
}

Future<void> openAnnouncementLink(
  BuildContext context,
  WidgetRef ref,
  String url,
) async {
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return;
  }
  final l10n = appL10n(context);
  final opened = await ref.read(externalUrlOpenerProvider)(uri);
  if (opened || !context.mounted) {
    return;
  }
  final copied = await copyTextToClipboard(url);
  if (!context.mounted) {
    return;
  }
  showToast(
    copied ? l10n.shellBrowserOpenFailedCopied : l10n.shellBrowserOpenFailed,
    tone: AppToastTone.error,
  );
}

@immutable
class AnnouncementFeedState {
  const AnnouncementFeedState({
    this.active = const <AnnouncementDto>[],
    this.criticalUnacknowledged = const <AnnouncementDto>[],
    this.hasUnseen = false,
    this.unseenCount = 0,
  });

  static const AnnouncementFeedState initial = AnnouncementFeedState();

  final List<AnnouncementDto> active;
  final List<AnnouncementDto> criticalUnacknowledged;
  final bool hasUnseen;
  final int unseenCount;

  AnnouncementFeedState copyWith({
    List<AnnouncementDto>? active,
    List<AnnouncementDto>? criticalUnacknowledged,
    bool? hasUnseen,
    int? unseenCount,
  }) {
    return AnnouncementFeedState(
      active: active ?? this.active,
      criticalUnacknowledged:
          criticalUnacknowledged ?? this.criticalUnacknowledged,
      hasUnseen: hasUnseen ?? this.hasUnseen,
      unseenCount: unseenCount ?? this.unseenCount,
    );
  }
}

final announcementFeedProvider =
    NotifierProvider<AnnouncementFeed, AnnouncementFeedState>(
      AnnouncementFeed.new,
    );

class AnnouncementFeed extends Notifier<AnnouncementFeedState> {
  Future<void>? _loadFuture;

  @override
  AnnouncementFeedState build() {
    scheduleMicrotask(load);
    return AnnouncementFeedState.initial;
  }

  Future<void> load() {
    final inFlight = _loadFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final next = _load();
    _loadFuture = next;
    return next.whenComplete(() {
      if (identical(_loadFuture, next)) {
        _loadFuture = null;
      }
    });
  }

  Future<void> _load() async {
    try {
      final session = ref.read(sessionStoreProvider);
      if (!session.hasSession) {
        state = AnnouncementFeedState.initial;
        return;
      }

      await ref.read(appVersionInfoProvider.notifier).load();
      if (!ref.mounted) {
        return;
      }
      final versionInfo =
          ref.read(appVersionInfoProvider).value ?? AppVersionInfoState.initial;
      final items = await ref.read(announcementsApiProvider).getAnnouncements();
      if (!ref.mounted) {
        return;
      }
      if (!ref.read(sessionStoreProvider).hasSession) {
        state = AnnouncementFeedState.initial;
        return;
      }
      _apply(
        items: items,
        frontendVersion: versionInfo.frontendVersion,
        backendVersion: versionInfo.backendVersion,
      );
    } catch (_) {
      // 公告是尽力而为的通知，网络/解析失败不阻塞主流程。
    }
  }

  void _apply({
    required List<AnnouncementDto> items,
    required String frontendVersion,
    required String backendVersion,
  }) {
    final now = DateTime.now();
    final active =
        items
            .where(
              (item) =>
                  item.isActiveAt(now) &&
                  item.targetsVersions(
                    frontendVersion: frontendVersion,
                    backendVersion: backendVersion,
                  ),
            )
            .toList(growable: false)
          ..sort(_compareAnnouncements);

    final store = ref.read(announcementStateStoreProvider);
    final acknowledgedIds = store.acknowledgedIds;
    final criticalUnacknowledged = active
        .where(
          (item) =>
              item.level == AnnouncementLevel.critical &&
              !acknowledgedIds.contains(item.id),
        )
        .toList(growable: false);
    final lastSeenAt = store.lastSeenAt;
    final unseenCount = active
        .where(
          (item) =>
              item.level != AnnouncementLevel.critical &&
              (lastSeenAt == null || item.publishedAt.isAfter(lastSeenAt)),
        )
        .length;

    state = AnnouncementFeedState(
      active: List<AnnouncementDto>.unmodifiable(active),
      criticalUnacknowledged: List<AnnouncementDto>.unmodifiable(
        criticalUnacknowledged,
      ),
      hasUnseen: unseenCount > 0,
      unseenCount: unseenCount,
    );
  }

  Future<void> markSeen() async {
    DateTime? latest;
    for (final item in state.active) {
      if (latest == null || item.publishedAt.isAfter(latest)) {
        latest = item.publishedAt;
      }
    }
    if (latest == null) {
      return;
    }
    await ref.read(announcementStateStoreProvider).markSeen(latest);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(hasUnseen: false, unseenCount: 0);
  }

  Future<void> acknowledgeCritical(Iterable<String> ids) async {
    final acknowledged = ids.toSet();
    await ref.read(announcementStateStoreProvider).acknowledge(acknowledged);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      criticalUnacknowledged: state.criticalUnacknowledged
          .where((item) => !acknowledged.contains(item.id))
          .toList(growable: false),
    );
  }

  void reset() {
    state = AnnouncementFeedState.initial;
  }
}

int _compareAnnouncements(AnnouncementDto left, AnnouncementDto right) {
  final levelComparison = _levelRank(
    left.level,
  ).compareTo(_levelRank(right.level));
  if (levelComparison != 0) {
    return levelComparison;
  }
  return right.publishedAt.compareTo(left.publishedAt);
}

int _levelRank(AnnouncementLevel level) {
  return switch (level) {
    AnnouncementLevel.critical => 0,
    AnnouncementLevel.warning => 1,
    AnnouncementLevel.info => 2,
  };
}
