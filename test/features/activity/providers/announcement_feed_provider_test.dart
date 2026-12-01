import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/app_version_info_state.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/features/activity/providers/announcement_feed_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/test_api_bundle.dart';

Map<String, dynamic> _announcementJson(
  String id, {
  String level = 'info',
  String component = 'all',
  String? affectedFromVersion,
  String? resolvedInVersion,
  DateTime? publishedAt,
  DateTime? expiresAt,
}) {
  return <String, dynamic>{
    'id': id,
    'level': level,
    'title_i18n': const <String, String>{'zh-CN': '标题', 'en': 'Title'},
    'body_i18n': const <String, String>{'zh-CN': '正文', 'en': 'Body'},
    'published_at': (publishedAt ??
            DateTime.now().toUtc().subtract(const Duration(minutes: 1)))
        .toIso8601String(),
    if (expiresAt != null) 'expires_at': expiresAt.toIso8601String(),
    'component': component,
    if (affectedFromVersion != null)
      'affected_from_version': affectedFromVersion,
    if (resolvedInVersion != null) 'resolved_in_version': resolvedInVersion,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late InMemoryAnnouncementStateStore store;

  setUp(() async {
    bundle = await createTestApiBundle();
    store = InMemoryAnnouncementStateStore();
  });

  tearDown(() => bundle.dispose());

  ProviderContainer buildContainer({bool unknownBackendVersion = false}) {
    final container = ProviderContainer(
      overrides: <Override>[
        ...bundle.riverpodOverrides(),
        announcementStateStoreProvider.overrideWithValue(store),
        appVersionInfoProvider.overrideWith(
          unknownBackendVersion
              ? _UnknownBackendVersionInfo.new
              : _FixedVersionInfo.new,
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  void enqueueItems(List<Map<String, dynamic>> items) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/announcements',
      body: <String, dynamic>{'items': items},
    );
  }

  test('filters active and version-targeted announcements', () async {
    final now = DateTime.now().toUtc();
    enqueueItems(<Map<String, dynamic>>[
      _announcementJson(
        'info',
        publishedAt: now.subtract(const Duration(minutes: 20)),
      ),
      _announcementJson(
        'backend-warning',
        level: 'warning',
        component: 'backend',
        affectedFromVersion: '0.10.0',
        resolvedInVersion: '0.20.0',
        publishedAt: now.subtract(const Duration(minutes: 10)),
      ),
      _announcementJson(
        'hidden-frontend',
        component: 'frontend',
        resolvedInVersion: '0.14.0',
        publishedAt: now.subtract(const Duration(minutes: 5)),
      ),
      _announcementJson(
        'critical',
        level: 'critical',
        component: 'backend',
        affectedFromVersion: '0.10.0',
        resolvedInVersion: '0.20.0',
        publishedAt: now.subtract(const Duration(minutes: 1)),
      ),
      _announcementJson(
        'expired',
        publishedAt: now.subtract(const Duration(hours: 2)),
        expiresAt: now.subtract(const Duration(minutes: 1)),
      ),
      _announcementJson(
        'future',
        publishedAt: now.add(const Duration(minutes: 1)),
      ),
    ]);

    final container = buildContainer();
    container.listen(announcementFeedProvider, (_, _) {});
    await container.read(announcementFeedProvider.notifier).load();

    final state = container.read(announcementFeedProvider);
    expect(
      state.active.map((item) => item.id),
      containsAll(<String>['info', 'backend-warning', 'critical']),
    );
    expect(
      state.active.map((item) => item.id),
      isNot(anyOf(contains('hidden-frontend'), contains('expired'), contains('future'))),
    );
    expect(state.criticalUnacknowledged.single.id, 'critical');
    expect(state.hasUnseen, isTrue);

    await container.read(announcementFeedProvider.notifier).markSeen();
    expect(container.read(announcementFeedProvider).hasUnseen, isFalse);

    await container
        .read(announcementFeedProvider.notifier)
        .acknowledgeCritical(<String>['critical']);
    expect(
      container.read(announcementFeedProvider).criticalUnacknowledged,
      isEmpty,
    );
    expect(
      container.read(announcementFeedProvider).active.map((item) => item.id),
      contains('critical'),
    );
  });

  test('fails open when the installed version is unknown', () async {
    enqueueItems(<Map<String, dynamic>>[
      _announcementJson(
        'backend-only',
        component: 'backend',
        affectedFromVersion: '0.99.0',
      ),
    ]);

    final container = buildContainer(unknownBackendVersion: true);
    container.listen(announcementFeedProvider, (_, _) {});
    await container.read(announcementFeedProvider.notifier).load();

    expect(
      container.read(announcementFeedProvider).active.single.id,
      'backend-only',
    );
  });

  test(
    'critical announcements do not drive the version-menu red dot',
    () async {
      enqueueItems(<Map<String, dynamic>>[
        _announcementJson('critical-only', level: 'critical'),
      ]);
      final container = buildContainer();
      container.listen(announcementFeedProvider, (_, _) {});
      await container.read(announcementFeedProvider.notifier).load();

      expect(
        container.read(announcementFeedProvider).criticalUnacknowledged.single.id,
        'critical-only',
      );
      expect(container.read(announcementFeedProvider).hasUnseen, isFalse);

      await container
          .read(announcementFeedProvider.notifier)
          .acknowledgeCritical(<String>['critical-only']);
      expect(container.read(announcementFeedProvider).hasUnseen, isFalse);
      expect(
        container.read(announcementFeedProvider).criticalUnacknowledged,
        isEmpty,
      );
    },
  );

  test('keeps the previous state when a refresh fails', () async {
    enqueueItems(<Map<String, dynamic>>[_announcementJson('before')]);
    final container = buildContainer();
    container.listen(announcementFeedProvider, (_, _) {});
    await container.read(announcementFeedProvider.notifier).load();

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/announcements',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'offline'},
    );
    await container.read(announcementFeedProvider.notifier).load();

    expect(container.read(announcementFeedProvider).active.single.id, 'before');
  });

  group('SharedPreferencesAnnouncementStateStore', () {
    test('persists last seen time and acknowledged critical ids', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefsStore = await SharedPreferencesAnnouncementStateStore.create();
      final seenAt = DateTime.utc(2026, 11, 12, 8);

      await prefsStore.markSeen(seenAt);
      await prefsStore.acknowledge(<String>['critical-1']);

      final reloaded = await SharedPreferencesAnnouncementStateStore.create();
      expect(reloaded.lastSeenAt, seenAt);
      expect(reloaded.acknowledgedIds, contains('critical-1'));
    });

    test('does not move last seen time backwards', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefsStore = await SharedPreferencesAnnouncementStateStore.create();
      final later = DateTime.utc(2026, 11, 12, 9);

      await prefsStore.markSeen(later);
      await prefsStore.markSeen(later.subtract(const Duration(hours: 1)));

      expect(prefsStore.lastSeenAt, later);
    });
  });
}

class _FixedVersionInfo extends AppVersionInfo {
  @override
  AppVersionInfoState build() => const AppVersionInfoState(
    frontendVersion: '0.15.0',
    backendVersion: '0.15.0',
  );

  @override
  Future<void> load() async {}
}

class _UnknownBackendVersionInfo extends AppVersionInfo {
  @override
  AppVersionInfoState build() => const AppVersionInfoState(
    frontendVersion: '0.15.0',
    backendVersion: 'dev-local',
  );

  @override
  Future<void> load() async {}
}
