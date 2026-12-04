import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/features/activity/widgets/task_run_history_sheet.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop history sheet renders all scalar, list and map result fields without truncation',
    (tester) async {
      const actorSyncResultText =
          'status=ok mode=incremental total_actors=65 processed_actors=65 '
          'failed_actors=0 unresolved_actors=3 source_calls=130 '
          'source_failures=2 discovered_movies=412 existing_movies=398 '
          'imported_movies=12 failed_movies=2 linked_movies=14';

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _historyPage(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'task_key': 'actor_subscription_sync',
            'task_name': '订阅演员影片同步',
            'trigger_type': 'scheduled',
            'state': 'completed',
            'has_warning': true,
            'result_text': actorSyncResultText,
            'result_summary': <String, dynamic>{
              'status': 'ok',
              'reason': null,
              'mode': 'incremental',
              'sources': <String>['javdb', 'javbus'],
              'total_actors': 65,
              'processed_actors': 65,
              'failed_actors': 0,
              'unresolved_actors': 3,
              'source_calls': 130,
              'source_failures': 2,
              'discovered_movies': 412,
              'existing_movies': 398,
              'imported_movies': 12,
              'failed_movies': 2,
              'linked_movies': 14,
            },
            'started_at': '2026-12-05T02:00:00Z',
            'finished_at': '2026-12-05T02:11:22Z',
            'created_at': '2026-12-05T02:00:00Z',
            'updated_at': '2026-12-05T02:11:22Z',
          },
          <String, dynamic>{
            'id': 2,
            'task_key': 'subscribed_movie_auto_download',
            'task_name': '订阅影片自动下载',
            'trigger_type': 'manual',
            'state': 'failed',
            'error_message':
                '请求索引器接口超时：第 1 次尝试超时后自动重试依然失败，请检查代理连通性与上游服务状态（HTTP 504 Gateway Timeout）',
            'result_summary': <String, dynamic>{
              'candidate_movies': 6,
              'submitted_movies': 5,
              'submitted_movie_numbers': <String>[
                'ABC-001',
                'ABC-002',
                'ABC-003',
                'ABC-004',
                'ABC-005',
              ],
              'failed_items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'movie_number': 'XYZ-999',
                  'reason': 'indexer_timeout',
                },
              ],
            },
            'started_at': '2026-12-04T02:00:00Z',
            'finished_at': '2026-12-04T02:01:30Z',
            'created_at': '2026-12-04T02:00:00Z',
            'updated_at': '2026-12-04T02:01:30Z',
          },
        ]),
      );

      await _openHistorySheet(
        tester,
        bundle: bundle,
        mobile: false,
        taskKey: 'actor_subscription_sync',
        taskName: '订阅演员影片同步',
      );

      expect(find.byKey(const Key('activity-history-sheet')), findsOneWidget);
      // 后端自动拼接的原始 key=value 串不再重复出现，改为全量结构化展示（含 list 字段 sources）。
      expect(find.text(actorSyncResultText), findsNothing);
      expect(
        find.text('sources: javdb, javbus', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('unresolved_actors: 3', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('source_failures: 2', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('imported_movies: 12', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('failed_movies: 2', findRichText: true), findsOneWidget);
      expect(
        find.text('linked_movies: 14', findRichText: true),
        findsOneWidget,
      );

      // 滚动到第二条失败记录，确认超长错误文案和列表/明细块均完整展示。
      await tester.scrollUntilVisible(
        find.byKey(const Key('activity-task-2')),
        240,
        scrollable: find.descendant(
          of: find.byKey(const Key('activity-history-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();

      expect(
        find.text(
          '请求索引器接口超时：第 1 次尝试超时后自动重试依然失败，请检查代理连通性与上游服务状态（HTTP 504 Gateway Timeout）',
        ),
        findsOneWidget,
      );
      expect(find.text('submitted_movie_numbers (5)'), findsOneWidget);
      expect(
        find.text('ABC-001, ABC-002, ABC-003, ABC-004, ABC-005'),
        findsOneWidget,
      );
      expect(find.text('failed_items (1)'), findsOneWidget);
      expect(
        find.text('• movie_number=XYZ-999 · reason=indexer_timeout'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop history sheet preserves non-redundant resultText and skips button-handled blobs',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/task-runs',
        body: _historyPage(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 11,
            'task_key': 'library_import',
            'task_name': '影片目录导入',
            'trigger_type': 'manual',
            'state': 'completed',
            'has_warning': true,
            'result_text': '已导入 39 部影片，1 个文件待手动匹配',
            'result_summary': <String, dynamic>{
              'imported_count': 39,
              'failed_count': 1,
              'failed_files': <Map<String, dynamic>>[
                <String, dynamic>{
                  'kind': 'failed',
                  'state': 'unresolved',
                  'file_name': 'RAW_SECRET_BLOB.mp4',
                },
              ],
            },
            'started_at': '2026-12-03T12:00:00Z',
            'finished_at': '2026-12-03T12:05:00Z',
            'created_at': '2026-12-03T12:00:00Z',
            'updated_at': '2026-12-03T12:05:00Z',
          },
          <String, dynamic>{
            'id': 12,
            'task_key': 'batch_operation',
            'task_name': '批量操作',
            'trigger_type': 'manual',
            'state': 'completed',
            'has_warning': true,
            'result_summary': <String, dynamic>{
              'operation': 'media_delete',
              'total': 3,
              'succeeded_count': 2,
              'failed_count': 1,
              'failed': <Map<String, dynamic>>[
                <String, dynamic>{'id': 7, 'reason': 'in_use'},
              ],
            },
            'started_at': '2026-12-03T11:00:00Z',
            'finished_at': '2026-12-03T11:00:10Z',
            'created_at': '2026-12-03T11:00:00Z',
            'updated_at': '2026-12-03T11:00:10Z',
          },
        ]),
      );

      await _openHistorySheet(
        tester,
        bundle: bundle,
        mobile: false,
        taskKey: 'library_import',
        taskName: '影片目录导入',
      );

      expect(find.text('已导入 39 部影片，1 个文件待手动匹配'), findsOneWidget);
      expect(
        find.text('imported_count: 39', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('RAW_SECRET_BLOB.mp4'), findsNothing);
      expect(
        find.byKey(const Key('activity-task-failed-items-11')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('activity-task-12')),
        240,
        scrollable: find.descendant(
          of: find.byKey(const Key('activity-history-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();

      expect(find.text('成功 2 项 · 失败 1 项'), findsOneWidget);
      expect(
        find.text('operation: media_delete', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('failed (1)'), findsOneWidget);
      expect(find.text('• id=7 · reason=in_use'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile history sheet renders full results without overflow', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/task-runs',
      body: _historyPage(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 21,
          'task_key': 'actor_subscription_sync',
          'task_name': '订阅演员影片同步',
          'trigger_type': 'scheduled',
          'state': 'completed',
          'has_warning': true,
          'result_text': 'status=ok total_actors=65 failed_movies=2',
          'result_summary': <String, dynamic>{
            'status': 'ok',
            'sources': <String>['javdb', 'javbus'],
            'total_actors': 65,
            'failed_movies': 2,
            'linked_movies': 14,
          },
          'started_at': '2026-12-05T02:00:00Z',
          'finished_at': '2026-12-05T02:11:22Z',
          'created_at': '2026-12-05T02:00:00Z',
          'updated_at': '2026-12-05T02:11:22Z',
        },
      ]),
    );

    await _openHistorySheet(
      tester,
      bundle: bundle,
      mobile: true,
      taskKey: 'actor_subscription_sync',
      taskName: '订阅演员影片同步',
    );

    expect(find.byKey(const Key('activity-history-sheet')), findsOneWidget);
    expect(find.text('linked_movies: 14', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ActivityTaskRunCard keeps compact 2-line truncation when showFullResult is false',
    (tester) async {
      final run = TaskRunDto(
        id: 31,
        taskKey: 'actor_subscription_sync',
        taskName: '订阅演员影片同步',
        triggerType: 'scheduled',
        state: 'completed',
        progressCurrent: null,
        progressTotal: null,
        progressText: null,
        resultText:
            'status=ok mode=incremental total_actors=65 linked_movies=14',
        resultSummary: const <String, dynamic>{
          'status': 'ok',
          'mode': 'incremental',
          'total_actors': 65,
          'linked_movies': 14,
        },
        errorMessage: null,
        startedAt: DateTime(2026, 12, 5, 2, 0),
        finishedAt: DateTime(2026, 12, 5, 2, 11),
        createdAt: DateTime(2026, 12, 5, 2, 0),
        updatedAt: DateTime(2026, 12, 5, 2, 11),
      );

      await pumpWithProviders(
        tester,
        mobile: false,
        home: SizedBox(width: 480, child: ActivityTaskRunCard(taskRun: run)),
      );

      final summaryWidget = tester.widget<Text>(
        find.text(
          'status=ok mode=incremental total_actors=65 linked_movies=14',
        ),
      );
      expect(summaryWidget.maxLines, 2);
      expect(summaryWidget.overflow, TextOverflow.ellipsis);
    },
  );
}

Future<void> _openHistorySheet(
  WidgetTester tester, {
  required TestApiBundle bundle,
  required bool mobile,
  required String taskKey,
  required String taskName,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: mobile,
    home: Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => showTaskRunHistorySheet(
          context,
          taskKey: taskKey,
          taskName: taskName,
        ),
        child: const Text('open'),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Map<String, dynamic> _historyPage(List<Map<String, dynamic>> items) =>
    <String, dynamic>{
      'items': items,
      'page': 1,
      'page_size': 20,
      'total': items.length,
    };
