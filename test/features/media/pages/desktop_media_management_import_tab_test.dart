import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/pages/media_management_page.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  testWidgets(
    'desktop shows 5 tabs, lazily loads imports on visit, and pauses polling when leaving tab',
    (tester) async {
      final bundle = await createTestApiBundle();
      addTearDown(bundle.dispose);

      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/media',
        body: const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 30,
          'total': 0,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/media/invalid',
        body: const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/media-libraries',
        body: const <dynamic>[],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/imports',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            {
              'id': 101,
              'task_name': 'JAV媒体库导入',
              'media_kind': 'jav',
              'library_id': 1,
              'library_name': '主媒体库',
              'source_label': '收件箱',
              'source_disposition': 'keep',
              'state': 'running',
              'progress_current': 1,
              'progress_total': 4,
              'progress_text': '正在处理 (1/4)',
              'result_text': null,
              'imported_count': 0,
              'skipped_count': 0,
              'failed_count': 0,
              'unresolved_failed_file_count': 0,
              'skipped_file_count': 0,
              'has_warning': false,
              'error_message': null,
              'started_at': '2026-12-06T10:00:00+08:00',
              'finished_at': null,
              'created_at': '2026-12-06T10:00:00+08:00',
              'updated_at': '2026-12-06T10:01:00+08:00',
            },
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );

      await pumpWithProviders(
        tester,
        mobile: false,
        bundle: bundle,
        home: const MediaManagementContent(mobile: false),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('media-management-tab-import')),
        findsOneWidget,
      );
      expect(bundle.adapter.hitCount('GET', '/imports'), 0);

      await tester.tap(find.byKey(const Key('media-management-tab-import')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      expect(bundle.adapter.hitCount('GET', '/imports'), 1);
      expect(
        find.byKey(const Key('media-management-import-active-dot')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('media-import-create-jav-button')),
        findsOneWidget,
      );

      // 切回媒体列表后应暂停导入轮询
      await tester.tap(find.text('媒体列表'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      final hitsAfterLeave = bundle.adapter.hitCount('GET', '/imports');
      await tester.pump(const Duration(seconds: 6));
      expect(bundle.adapter.hitCount('GET', '/imports'), hitsAfterLeave);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('desktop supports initialTab import directly', (tester) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);

    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 30,
        'total': 0,
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media/invalid',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/imports',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    );

    await pumpWithProviders(
      tester,
      mobile: false,
      bundle: bundle,
      home: const MediaManagementContent(mobile: false, initialTab: 'import'),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('media-import-create-jav-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('media-import-philosophy-notice')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
