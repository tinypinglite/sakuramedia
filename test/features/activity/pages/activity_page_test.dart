import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/features/activity/pages/activity_page.dart';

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
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'javdb_ranking',
          'display_name': 'JavDB 榜单',
          'version': '1.0.0',
          'host_api_version': 18,
          'enabled': true,
          'load_status': 'ok',
        },
      ],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop overview renders telemetry, live queue, bento & grouped jobs, triggers run and switches to history',
    (tester) async {
      _enqueueOverviewData(bundle);

      await pumpWithProviders(
        tester,
        home: const DesktopActivityPage(),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      // 顶部指挥栏遥测与分段切换
      expect(find.byKey(const Key('activity-tabs')), findsOneWidget);
      expect(
        find.byKey(const Key('activity-command-telemetry')),
        findsOneWidget,
      );
      expect(find.text('2 进行中'), findsOneWidget);
      expect(find.text('1 需关注'), findsOneWidget);
      expect(find.text('共 5 个任务'), findsOneWidget);

      // 实时队列面板：进度文案不重复、百分比与计数可见
      expect(
        find.byKey(const Key('activity-live-queue-panel')),
        findsOneWidget,
      );
      expect(find.text('71%'), findsOneWidget);
      expect(find.text('37 / 52'), findsOneWidget);
      expect(find.text('正在抽取 START-498 剧情关键帧'), findsOneWidget);

      // 常用任务 Bento 卡：人性化周期、运行中卡不渲染重复触发按钮、失败卡显示重试
      expect(
        find.byKey(const Key('activity-job-section-common')),
        findsOneWidget,
      );
      expect(find.textContaining('每 6 小时'), findsOneWidget);
      expect(find.text('上次失败'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      expect(
        find.byKey(
          const Key('activity-job-overview-trigger-media_thumbnail_generation'),
        ),
        findsNothing,
      );
      expect(find.text('37/52 · 71%'), findsOneWidget);

      // 系统任务与插件任务分组列表
      expect(
        find.byKey(const Key('activity-job-section-system')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('activity-job-section-plugin-javdb_ranking')),
        findsOneWidget,
      );
      expect(find.text('插件 · JavDB 榜单'), findsOneWidget);

      // 触发常用任务
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/jobs/actor_subscription_sync/runs',
        body: const <String, dynamic>{
          'task_run_id': 99,
          'task_key': 'actor_subscription_sync',
          'state': 'pending',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _taskPage(_historyItems()),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/task-runs/active',
        body: _activeItems(),
      );

      final triggerFinder = find.byKey(
        const Key('activity-job-overview-trigger-actor_subscription_sync'),
      );
      await tester.ensureVisible(triggerFinder);
      await tester.tap(triggerFinder);
      await _pumpFrames(tester);

      expect(
        bundle.adapter.hitCount(
          'POST',
          '/system/jobs/actor_subscription_sync/runs',
        ),
        1,
      );

      // 点击实时队列「查看历史」切到历史 Tab
      final viewHistoryFinder = find.byKey(
        const Key('activity-live-queue-view-history'),
      );
      await tester.ensureVisible(viewHistoryFinder);
      await tester.tap(viewHistoryFinder);
      await _pumpFrames(tester);

      expect(find.byKey(const Key('activity-history-scroll')), findsOneWidget);
      expect(
        find.byKey(const Key('activity-task-failed-items-201')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('activity-task-transfer-result-203')),
        findsOneWidget,
      );
      dismissAllToast();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop history quick status filter sends filtered query and groups runs by day',
    (tester) async {
      _enqueueOverviewData(bundle);

      await pumpWithProviders(
        tester,
        home: const DesktopActivityPage(),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      await tester.tap(find.byKey(const Key('activity-tab-history')));
      await _pumpFrames(tester);

      // 两条同日（含 1 失败 1 警告）+ 一条次日，按日分组展示统计
      expect(find.text('共 2 条 · 1 失败 · 1 警告'), findsOneWidget);
      expect(find.text('共 1 条'), findsOneWidget);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _taskPage(<Map<String, dynamic>>[_historyItems()[1]]),
      );

      await tester.tap(find.byKey(const Key('activity-filter-state-failed')));
      await _pumpFrames(tester);

      final failedRequests = bundle.adapter.requests.where(
        (r) =>
            r.path == '/system/task-runs' &&
            r.uri.queryParameters['state'] == 'failed',
      );
      expect(failedRequests, isNotEmpty);
      expect(find.byKey(const Key('activity-task-202')), findsOneWidget);
      expect(find.byKey(const Key('activity-task-201')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile layout renders overview and history without overflow', (
    tester,
  ) async {
    _enqueueOverviewData(bundle);

    await pumpWithProviders(
      tester,
      home: const DesktopActivityPage(),
      bundle: bundle,
      mobile: true,
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('activity-live-queue-panel')), findsOneWidget);
    expect(
      find.byKey(const Key('activity-job-section-common')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('activity-tab-history')));
    await _pumpFrames(tester);

    expect(
      find.byKey(const Key('mobile-activity-task-filter-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('activity-filter-state-failed')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('activity-task-201')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueueOverviewData(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/jobs',
    body: _jobItems(),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/activity/bootstrap',
    body: <String, dynamic>{
      'notifications': _taskPage(const <Map<String, dynamic>>[]),
      'unread_count': 0,
      'active_task_runs': _activeItems(),
      'task_runs': _taskPage(_historyItems()),
    },
  );
}

Map<String, dynamic> _taskPage(List<Map<String, dynamic>> items) =>
    <String, dynamic>{
      'items': items,
      'page': 1,
      'page_size': 20,
      'total': items.length,
    };

List<Map<String, dynamic>> _activeItems() => const <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 101,
    'task_key': 'media_thumbnail_generation',
    'task_name': '媒体缩略图生成',
    'trigger_type': 'scheduled',
    'state': 'running',
    'progress_current': 37,
    'progress_total': 52,
    'progress_text': '正在抽取 START-498 剧情关键帧 (37/52)',
    'started_at': '2026-12-03T13:38:00Z',
    'created_at': '2026-12-03T13:38:00Z',
    'updated_at': '2026-12-03T13:42:00Z',
  },
  <String, dynamic>{
    'id': 102,
    'task_key': 'image_search_index',
    'task_name': '以图搜片向量索引',
    'trigger_type': 'manual',
    'state': 'pending',
    'progress_text': '等待当前缩略图生成任务释放推理队列',
    'created_at': '2026-12-03T13:44:00Z',
    'updated_at': '2026-12-03T13:44:00Z',
  },
];

List<Map<String, dynamic>> _jobItems() => <Map<String, dynamic>>[
  <String, dynamic>{
    'task_key': 'actor_subscription_sync',
    'cli_help': '同步已订阅女优的最新作品目录',
    'cron_expr': '0 */6 * * *',
    'manual_trigger_allowed': true,
    'last_task_run': <String, dynamic>{
      'id': 11,
      'task_key': 'actor_subscription_sync',
      'task_name': '订阅女优作品同步',
      'trigger_type': 'scheduled',
      'state': 'completed',
      'started_at': '2026-12-03T08:00:00Z',
      'finished_at': '2026-12-03T08:03:00Z',
      'created_at': '2026-12-03T08:00:00Z',
      'updated_at': '2026-12-03T08:03:00Z',
    },
  },
  <String, dynamic>{
    'task_key': 'subscribed_movie_auto_download',
    'cli_help': '为追片订阅影片自动检索并提交下载',
    'cron_expr': '0 */2 * * *',
    'manual_trigger_allowed': true,
    'last_task_run': <String, dynamic>{
      'id': 12,
      'task_key': 'subscribed_movie_auto_download',
      'task_name': '订阅影片自动下载',
      'trigger_type': 'scheduled',
      'state': 'failed',
      'error_message': '索引器请求超时（HTTP 504）',
      'started_at': '2026-12-03T11:00:00Z',
      'finished_at': '2026-12-03T11:01:48Z',
      'created_at': '2026-12-03T11:00:00Z',
      'updated_at': '2026-12-03T11:01:48Z',
    },
  },
  <String, dynamic>{
    'task_key': 'media_thumbnail_generation',
    'cli_help': '为本地媒体文件生成视频剧情缩略图',
    'cron_expr': '15 * * * *',
    'manual_trigger_allowed': true,
    'last_task_run': _activeItems().first,
  },
  <String, dynamic>{
    'task_key': 'daily_recommendations',
    'cli_help': '生成每日个性化观影推荐',
    'cron_expr': '0 6 * * *',
    'manual_trigger_allowed': true,
    'params_schema': const <String, dynamic>{
      'type': 'object',
      'properties': {},
    },
    'last_task_run': null,
  },
  <String, dynamic>{
    'task_key': 'javdb_ranking_sync',
    'plugin_id': 'javdb_ranking',
    'cli_help': '同步 JavDB 榜单',
    'cron_expr': '0 3 * * *',
    'manual_trigger_allowed': true,
    'last_task_run': null,
  },
];

List<Map<String, dynamic>> _historyItems() => const <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 201,
    'task_key': 'library_import',
    'task_name': '影片目录导入',
    'trigger_type': 'manual',
    'state': 'completed',
    'has_warning': true,
    'result_text': '已导入 39 部影片，3 个文件待手动匹配',
    'result_summary': <String, dynamic>{
      'failed_files': <Map<String, dynamic>>[
        <String, dynamic>{'kind': 'failed', 'state': 'unresolved'},
        <String, dynamic>{'kind': 'failed', 'state': 'unresolved'},
        <String, dynamic>{'kind': 'failed', 'state': 'unresolved'},
      ],
    },
    'started_at': '2026-12-03T12:30:00Z',
    'finished_at': '2026-12-03T12:44:12Z',
    'created_at': '2026-12-03T12:30:00Z',
    'updated_at': '2026-12-03T12:44:12Z',
  },
  <String, dynamic>{
    'id': 202,
    'task_key': 'subscribed_movie_auto_download',
    'task_name': '订阅影片自动下载',
    'trigger_type': 'scheduled',
    'state': 'failed',
    'error_message': '索引器请求超时（HTTP 504）',
    'started_at': '2026-12-03T11:00:00Z',
    'finished_at': '2026-12-03T11:01:48Z',
    'created_at': '2026-12-03T11:00:00Z',
    'updated_at': '2026-12-03T11:01:48Z',
  },
  <String, dynamic>{
    'id': 203,
    'task_key': 'media_storage_transfer',
    'task_name': '媒体库文件迁移',
    'trigger_type': 'manual',
    'state': 'completed',
    'result_summary': <String, dynamic>{
      'transferred_count': 14,
      'skipped_count': 2,
      'file_details': <String, dynamic>{'count': 16},
    },
    'started_at': '2026-12-02T09:15:00Z',
    'finished_at': '2026-12-02T09:28:04Z',
    'created_at': '2026-12-02T09:15:00Z',
    'updated_at': '2026-12-02T09:28:04Z',
  },
];
