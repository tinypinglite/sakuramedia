import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/pages/notifications_page.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets('desktop shows error state and retries bootstrap', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/activity/bootstrap',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'boom'},
    );

    await _pumpPage(tester, bundle, mobile: false);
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

  testWidgets('mobile renders unread snapshot, segments and auto mark read', (
    tester,
  ) async {
    _enqueueBootstrap(
      bundle,
      items: const <Map<String, dynamic>>[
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
      body: const <String, dynamic>{'updated_count': 1, 'unread_count': 0},
    );

    await _pumpPage(tester, bundle, mobile: true);

    expect(
      find.byKey(const Key('mobile-activity-notification-5-dot')),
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
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
}) async {
  await pumpWithProviders(
    tester,
    home: NotificationsPage(mobile: mobile),
    bundle: bundle,
    mobile: mobile,
  );
  await _pumpFrames(tester);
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
      const <Map<String, dynamic>>[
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
      'task_runs': const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    },
  );
}
