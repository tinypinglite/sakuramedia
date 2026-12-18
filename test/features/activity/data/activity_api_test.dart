import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  test('getJobs filters hidden task keys and exposes schedule flag', () async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    final activityApi = ActivityApi(apiClient: bundle.apiClient);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/jobs',
      body: <Map<String, dynamic>>[
        <String, dynamic>{
          'task_key': 'media_import',
          'cli_help': '执行一次媒体库导入',
          'cron_expr': '0 3 * * *',
          'manual_trigger_allowed': true,
        },
        <String, dynamic>{
          'task_key': 'manual_only',
          'cli_help': '手动任务',
          'manual_trigger_allowed': true,
        },
        <String, dynamic>{
          'task_key': 'media_playback_health_backfill',
          'cli_help': '媒体播放结构补检',
          'manual_trigger_allowed': true,
        },
      ],
    );

    final jobs = await activityApi.getJobs();

    expect(jobs.map((job) => job.taskKey), <String>[
      'media_import',
      'manual_only',
    ]);
    expect(jobs.first.isScheduled, isTrue);
    expect(jobs.last.isScheduled, isFalse);
  });

  group('TaskRunDto rules', () {
    final zh = AppLocalizationsZh();

    test(
      'needsAttention flags failed runs and completed runs with warnings',
      () {
        final warned = _taskRun(id: 51, state: 'completed', hasWarning: true);
        final clean = _taskRun(id: 52, state: 'completed');
        final failed = _taskRun(id: 53, state: 'failed');

        expect(warned.hasWarning, isTrue);
        expect(warned.needsAttention, isTrue);
        expect(clean.hasWarning, isFalse);
        expect(clean.needsAttention, isFalse);
        expect(failed.needsAttention, isTrue);
      },
    );

    test(
      'displaySummary formats transfer and batch summaries instead of wire keys',
      () {
        final plain = _taskRun(id: 42, state: 'completed', resultText: '导入完成');
        final transfer = _taskRun(
          id: 43,
          state: 'completed',
          taskKey: 'media_storage_transfer',
          resultText: 'transferred_count=2 skipped_count=1',
          resultSummary: <String, dynamic>{
            'transferred_count': 2,
            'skipped_count': 1,
            'cleanup_incomplete_count': 1,
            'unexecuted_media_ids': <int>[99],
          },
        );
        final batchWithFailures = _taskRun(
          id: 44,
          state: 'completed',
          taskKey: 'batch_operation',
          resultText:
              'operation=media_delete total=3 succeeded_count=2 failed_count=1',
          resultSummary: <String, dynamic>{
            'operation': 'media_delete',
            'total': 3,
            'succeeded_count': 2,
            'failed_count': 1,
          },
        );
        final batchSucceededOnly = _taskRun(
          id: 45,
          state: 'completed',
          taskKey: 'batch_operation',
          resultSummary: <String, dynamic>{
            'operation': 'media_delete',
            'total': 2,
            'succeeded_count': 2,
            'failed_count': 0,
          },
        );

        expect(plain.displaySummary(zh), '导入完成');
        expect(
          transfer.displaySummary(zh),
          '已迁移 2 项 · 已跳过 1 项 · 源文件待确认 1 项 · 未执行 1 项',
        );
        expect(batchWithFailures.displaySummary(zh), '成功 2 项 · 失败 1 项');
        expect(batchSucceededOnly.displaySummary(zh), '成功 2 项');
      },
    );

    test(
      'canViewMediaTransferFiles requires terminal state and file_details marker',
      () {
        final completed = _taskRun(
          id: 46,
          state: 'completed',
          taskKey: 'media_storage_transfer',
          resultSummary: <String, dynamic>{
            'file_details': <String, dynamic>{'count': 3},
          },
        );
        final running = _taskRun(
          id: 47,
          state: 'running',
          taskKey: 'media_storage_transfer',
          resultSummary: <String, dynamic>{
            'file_details': <String, dynamic>{'count': 3},
          },
        );
        final historical = _taskRun(
          id: 48,
          state: 'completed',
          taskKey: 'media_storage_transfer',
          resultSummary: <String, dynamic>{'transferred_count': 3},
        );

        expect(completed.mediaTransferFileCount, 3);
        expect(completed.canViewMediaTransferFiles, isTrue);
        expect(running.mediaTransferFileCount, 3);
        expect(running.canViewMediaTransferFiles, isFalse);
        expect(historical.mediaTransferFileCount, 0);
        expect(historical.canViewMediaTransferFiles, isFalse);
      },
    );

    test('equality includes cancellable and cancelRequested flags', () {
      final a = TaskRunDto.fromJson(<String, dynamic>{
        'id': 99,
        'task_key': 'media_thumbnail_generation',
        'task_name': '媒体缩略图生成',
        'trigger_type': 'manual',
        'state': 'running',
        'cancellable': true,
        'cancel_requested': false,
      });
      final b = TaskRunDto.fromJson(<String, dynamic>{
        'id': 99,
        'task_key': 'media_thumbnail_generation',
        'task_name': '媒体缩略图生成',
        'trigger_type': 'manual',
        'state': 'running',
        'cancellable': true,
        'cancel_requested': true,
      });
      expect(a == b, isFalse);
      expect(a.cancellable, isTrue);
      expect(b.cancelRequested, isTrue);
    });
  });

  test('updateJobSchedule and cancelTaskRun hit expected endpoints', () async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    final activityApi = ActivityApi(apiClient: bundle.apiClient);

    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/system/jobs/media_thumbnail_generation/schedule',
      body: <String, dynamic>{
        'task_key': 'media_thumbnail_generation',
        'cli_help': '媒体缩略图生成',
        'cron_expr': '0 */2 * * *',
        'is_schedulable': true,
        'schedule_enabled': false,
        'next_run_at': null,
        'manual_trigger_allowed': true,
      },
    );
    final updated = await activityApi.updateJobSchedule(
      taskKey: 'media_thumbnail_generation',
      scheduleEnabled: false,
      cronExpr: '0 */2 * * *',
    );
    expect(updated.scheduleEnabled, isFalse);
    expect(updated.cronExpr, '0 */2 * * *');
    final patchReq = bundle.adapter.requests.singleWhere(
      (r) => r.method == 'PATCH',
    );
    expect(patchReq.body, <String, dynamic>{
      'schedule_enabled': false,
      'cron_expr': '0 */2 * * *',
    });

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/task-runs/7/cancel',
      body: <String, dynamic>{
        'id': 7,
        'task_key': 'media_thumbnail_generation',
        'task_name': '媒体缩略图生成',
        'trigger_type': 'manual',
        'state': 'cancelled',
        'cancellable': false,
        'cancel_requested': false,
      },
    );
    final cancelled = await activityApi.cancelTaskRun(7);
    expect(cancelled.state, 'cancelled');
    expect(cancelled.cancellable, isFalse);
  });
}

TaskRunDto _taskRun({
  required int id,
  required String state,
  String taskKey = 'media_import',
  bool? hasWarning,
  String? resultText,
  Map<String, dynamic>? resultSummary,
}) {
  return TaskRunDto.fromJson(<String, dynamic>{
    'id': id,
    'task_key': taskKey,
    'task_name': '媒体导入',
    'trigger_type': 'manual',
    'state': state,
    'progress_current': state == 'completed' ? 2 : 1,
    'progress_total': 2,
    'progress_text': '处理中',
    'has_warning': ?hasWarning,
    'result_text': ?resultText,
    'result_summary': ?resultSummary,
    'created_at': '2026-03-26T09:10:00Z',
    'updated_at': '2026-03-26T09:11:00Z',
  });
}
