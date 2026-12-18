import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/pages/activity_page.dart';
import 'package:sakuramedia/features/activity/widgets/job_schedule_dialog.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/system/plugins/bindings',
      body: const <String, dynamic>{
        'stats_source': null,
        'review_source': null,
        'stats_source_available': false,
        'review_source_available': false,
        'available_stats_sources': <dynamic>[],
        'available_review_sources': <dynamic>[],
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/system/plugins',
      body: const <Map<String, dynamic>>[],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets('job schedule dialog parses preset and returns updated draft', (
    tester,
  ) async {
    JobScheduleDraft? result;
    final job = JobMetadataDto(
      taskKey: 'media_thumbnail_generation',
      cliHelp: '媒体缩略图生成',
      cronExpr: '*/30 * * * *',
      manualTriggerAllowed: true,
      isSchedulable: true,
      scheduleEnabled: true,
      paramsSchema: null,
      lastTaskRun: null,
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Scaffold(
          body: AppButton(
            label: '打开',
            onPressed: () async {
              result = await showJobScheduleDialog(context, job: job);
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('调度设置'), findsOneWidget);
    final intervalField = find.widgetWithText(AppTextField, '间隔');
    expect(intervalField, findsOneWidget);
    await tester.enterText(intervalField, '15');
    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(AppButton, '保存'));
    await tester.pumpAndSettle();

    expect(result, (scheduleEnabled: false, cronExpr: '*/15 * * * *'));
  });

  testWidgets('disabling a core job prompts confirmation dialog', (
    tester,
  ) async {
    JobScheduleDraft? result;
    final job = JobMetadataDto(
      taskKey: 'external_library_auto_scan_tick',
      cliHelp: '检查并入队到期的外部扫描媒体库',
      cronExpr: '*/5 * * * *',
      manualTriggerAllowed: true,
      isSchedulable: true,
      scheduleEnabled: true,
      paramsSchema: null,
      lastTaskRun: null,
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Scaffold(
          body: AppButton(
            label: '打开',
            onPressed: () async {
              result = await showJobScheduleDialog(context, job: job);
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('关闭核心任务提醒'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, '确定关闭'));
    await tester.pumpAndSettle();

    expect(result, (scheduleEnabled: false, cronExpr: '*/5 * * * *'));
  });

  testWidgets(
    'pending task cancels directly on mobile narrow layout without overflow',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/activity/bootstrap',
        body: <String, dynamic>{
          'notifications': _emptyPage(),
          'unread_count': 0,
          'active_task_runs': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 20,
              'task_key': 'media_thumbnail_generation',
              'task_name': '媒体缩略图生成任务名称较长用于测试窄屏换行',
              'trigger_type': 'manual',
              'state': 'pending',
              'cancellable': true,
              'cancel_requested': false,
              'created_at': '2026-12-19T01:00:00Z',
              'updated_at': '2026-12-19T01:00:01Z',
            },
          ],
          'task_runs': _emptyPage(),
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/jobs',
        body: const <Map<String, dynamic>>[],
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/task-runs/20/cancel',
        body: <String, dynamic>{
          'id': 20,
          'task_key': 'media_thumbnail_generation',
          'task_name': '媒体缩略图生成任务名称较长用于测试窄屏换行',
          'trigger_type': 'manual',
          'state': 'cancelled',
          'cancellable': false,
          'cancel_requested': false,
          'created_at': '2026-12-19T01:00:00Z',
          'updated_at': '2026-12-19T01:00:02Z',
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _emptyPage(),
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/task-runs/active',
        body: const <Map<String, dynamic>>[],
      );

      await pumpWithProviders(
        tester,
        home: const DesktopActivityPage(),
        bundle: bundle,
        mobile: true,
        physicalSize: const Size(390, 844),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('取消'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      // pending 直接取消，不弹出二次确认框。
      expect(find.text('取消运行中任务'), findsNothing);
      expect(bundle.adapter.hitCount('POST', '/system/task-runs/20/cancel'), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'live queue shows cancel only for cancellable tasks and updates cancel state',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/activity/bootstrap',
        body: <String, dynamic>{
          'notifications': _emptyPage(),
          'unread_count': 0,
          'active_task_runs': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 10,
              'task_key': 'media_thumbnail_generation',
              'task_name': '媒体缩略图生成',
              'trigger_type': 'manual',
              'state': 'running',
              'progress_current': 3,
              'progress_total': 10,
              'cancellable': true,
              'cancel_requested': false,
              'created_at': '2026-12-19T01:00:00Z',
              'updated_at': '2026-12-19T01:00:01Z',
            },
            <String, dynamic>{
              'id': 11,
              'task_key': 'download_task_sync',
              'task_name': '下载任务状态同步',
              'trigger_type': 'scheduled',
              'state': 'running',
              'cancellable': false,
              'cancel_requested': false,
              'created_at': '2026-12-19T01:00:00Z',
              'updated_at': '2026-12-19T01:00:01Z',
            },
          ],
          'task_runs': _emptyPage(),
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/jobs',
        body: const <Map<String, dynamic>>[],
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/task-runs/10/cancel',
        body: <String, dynamic>{
          'id': 10,
          'task_key': 'media_thumbnail_generation',
          'task_name': '媒体缩略图生成',
          'trigger_type': 'manual',
          'state': 'running',
          'progress_current': 3,
          'progress_total': 10,
          'cancellable': true,
          'cancel_requested': true,
          'created_at': '2026-12-19T01:00:00Z',
          'updated_at': '2026-12-19T01:00:02Z',
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _emptyPage(),
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/task-runs/active',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 10,
            'task_key': 'media_thumbnail_generation',
            'task_name': '媒体缩略图生成',
            'trigger_type': 'manual',
            'state': 'running',
            'progress_current': 3,
            'progress_total': 10,
            'cancellable': true,
            'cancel_requested': true,
            'created_at': '2026-12-19T01:00:00Z',
            'updated_at': '2026-12-19T01:00:02Z',
          },
        ],
      );

      await pumpWithProviders(
        tester,
        home: const DesktopActivityPage(),
        bundle: bundle,
        mobile: false,
      );
      await tester.pumpAndSettle();

      // 只有 cancellable == true 的任务显示「取消」
      expect(find.text('取消'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('取消运行中任务'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, '确认取消'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(bundle.adapter.hitCount('POST', '/system/task-runs/10/cancel'), 1);
      expect(find.text('取消中…'), findsOneWidget);
    },
  );
}

Map<String, dynamic> _emptyPage() => const <String, dynamic>{
  'items': <dynamic>[],
  'page': 1,
  'page_size': 20,
  'total': 0,
};
