import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/activity/presentation/pages/notifications_page.dart';
import 'package:sakuramedia/features/activity/presentation/providers/notification_center_provider.dart';
import 'package:sakuramedia/theme.dart';

import '../../../../support/logged_in_session_store.dart';
import '../../../../support/preview_helpers.dart';
import '../../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore sessionStore;
  late TestApiBundle bundle;

  setUp(() async {
    sessionStore = await buildLoggedInSessionStore();
    bundle = await createTestApiBundle(sessionStore);
  });

  tearDown(() {
    bundle.dispose();
    sessionStore.dispose();
  });

  testWidgets('desktop header is the only filter failure feedback surface', (
    tester,
  ) async {
    _enqueueBootstrap(bundle);
    await pumpPreviewApp(
      tester,
      home: const NotificationsPage(mobile: false),
      size: const Size(1100, 760),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
      settle: false,
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('desktop-notifications-page')), findsOneWidget);
    expect(find.byKey(const Key('activity-notification-5')), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/notifications',
      statusCode: 500,
      body: <String, dynamic>{'detail': 'failed'},
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NotificationsPage)),
    );
    await tester.runAsync(
      () => container
          .read(notificationCenterProvider.notifier)
          .refreshNotifications(),
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('app-filter-update-error')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop shows error state and retries bootstrap', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/activity/bootstrap',
      statusCode: 500,
      body: <String, dynamic>{'detail': 'boom'},
    );
    await pumpPreviewApp(
      tester,
      home: const NotificationsPage(mobile: false),
      size: const Size(1100, 760),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
      settle: false,
    );
    await _pumpFrames(tester);
    expect(
      find.byKey(const Key('desktop-notifications-error')),
      findsOneWidget,
    );

    _enqueueBootstrap(bundle);
    await tester.tap(
      find.byKey(const Key('desktop-notifications-retry-button')),
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('activity-notification-5')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile renders unread snapshot, segments and mark all read', (
    tester,
  ) async {
    _enqueueBootstrap(
      bundle,
      items: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 5,
          'category': 'reminder',
          'title': '未读通知',
          'content': '内容 A',
          'is_read': false,
          'created_at': '2026-03-26T09:10:00Z',
          'updated_at': '2026-03-26T09:10:00Z',
        },
        <String, dynamic>{
          'id': 6,
          'category': 'info',
          'title': '已读通知',
          'content': '内容 B',
          'is_read': true,
          'created_at': '2026-03-26T08:10:00Z',
          'updated_at': '2026-03-26T08:10:00Z',
        },
      ],
    );
    bundle.adapter.setFallbackJson(
      method: 'PATCH',
      path: '/system/notifications',
      body: <String, dynamic>{'updated_count': 1, 'unread_count': 0},
    );

    await pumpPreviewApp(
      tester,
      home: const NotificationsPage(mobile: true),
      size: const Size(390, 844),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      settle: false,
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('mobile-notifications-page')), findsOneWidget);
    expect(
      find.byKey(const Key('mobile-notifications-segments')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('mobile-activity-notification-5')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('mobile-activity-notification-5-dot')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('mobile-activity-notification-6')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('mobile-activity-notification-6-dot')),
      findsNothing,
    );

    // 切到未读段时，自动已读已经把 id=5 标为已读，重拍快照后未读段展示空态。
    await tester.tap(find.text('未读'));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('mobile-notifications-empty')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile shows error state and retries bootstrap', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/activity/bootstrap',
      statusCode: 500,
      body: <String, dynamic>{'detail': 'boom'},
    );
    await pumpPreviewApp(
      tester,
      home: const NotificationsPage(mobile: true),
      size: const Size(390, 844),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      settle: false,
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('mobile-notifications-error')), findsOneWidget);

    _enqueueBootstrap(bundle);
    await tester.tap(
      find.byKey(const Key('mobile-notifications-retry-button')),
    );
    await _pumpFrames(tester);
    expect(
      find.byKey(const Key('mobile-activity-notification-5')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueueBootstrap(
  TestApiBundle bundle, {
  List<Map<String, dynamic>>? items,
}) {
  final effectiveItems =
      items ??
      <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 5,
          'category': 'reminder',
          'title': '通知',
          'content': '内容',
          'is_read': false,
          'created_at': '2026-03-26T09:10:00Z',
          'updated_at': '2026-03-26T09:10:00Z',
        },
      ];
  final unreadCount = effectiveItems
      .where((item) => item['is_read'] == false)
      .length;
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/activity/bootstrap',
    body: <String, dynamic>{
      'notifications': <String, dynamic>{
        'items': effectiveItems,
        'page': 1,
        'page_size': 20,
        'total': effectiveItems.length,
      },
      'unread_count': unreadCount,
      'active_task_runs': const <dynamic>[],
      'task_runs': <String, dynamic>{
        'items': const <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    },
  );
}
