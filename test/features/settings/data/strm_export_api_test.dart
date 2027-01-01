import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/data/strm_export_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late StrmExportApi api;

  setUp(() async {
    bundle = await createTestApiBundle();
    api = StrmExportApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  group('StrmExportApi & StrmExportSettingsDto', () {
    test(
      'parses GET /strm-export with last_task_run and rotated timestamp',
      () async {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/strm-export',
          body: <String, dynamic>{
            'enabled': true,
            'export_root_path': '/data/strm',
            'base_url': 'https://media.example.com',
            'library_ids': <dynamic>[1, '2', 'invalid'],
            'export_extrafanart': true,
            'nfo_naming': 'same_as_strm',
            'secret_rotated_at': '2026-12-04T02:30:00Z',
            'cron_expr': '*/30 * * * *',
            'last_task_run': <String, dynamic>{
              'id': 128,
              'task_key': 'strm_export_sync',
              'task_name': 'STRM 导出同步',
              'trigger_type': 'manual',
              'state': 'completed',
              'progress_current': 320,
              'progress_total': 320,
              'progress_text': '完成',
              'result_text': '同步完成',
              'result_summary': <String, dynamic>{
                'total': 320,
                'created': 12,
                'updated': 3,
                'unchanged': 305,
                'removed': 1,
                'failed': 0,
              },
              'error_message': null,
              'started_at': '2026-12-04T02:31:00Z',
              'finished_at': '2026-12-04T02:31:02Z',
              'created_at': '2026-12-04T02:31:00Z',
              'updated_at': '2026-12-04T02:31:02Z',
              'has_warning': false,
            },
          },
        );

        final dto = await api.getSettings();

        expect(dto.enabled, isTrue);
        expect(dto.exportRootPath, '/data/strm');
        expect(dto.baseUrl, 'https://media.example.com');
        expect(dto.libraryIds, <int>[1, 2]);
        expect(dto.exportExtrafanart, isTrue);
        expect(dto.nfoNaming, StrmExportNfoNaming.sameAsStrm);
        expect(dto.secretRotatedAt, DateTime.utc(2026, 12, 4, 2, 30));
        expect(dto.cronExpr, '*/30 * * * *');
        expect(dto.lastTaskRun, isNotNull);
        expect(dto.lastTaskRun!.id, 128);
        expect(dto.lastTaskRun!.taskKey, 'strm_export_sync');
        expect(dto.lastTaskRun!.resultSummary?['created'], 12);
      },
    );

    test('handles null last_task_run and secret_rotated_at', () {
      final dto = StrmExportSettingsDto.fromJson(const <String, dynamic>{
        'enabled': false,
        'export_root_path': '',
        'base_url': '',
        'library_ids': <dynamic>[],
        'export_extrafanart': false,
        'secret_rotated_at': null,
        'cron_expr': '*/30 * * * *',
        'last_task_run': null,
      });

      expect(dto.enabled, isFalse);
      expect(dto.exportRootPath, '');
      expect(dto.baseUrl, '');
      expect(dto.libraryIds, isEmpty);
      expect(dto.nfoNaming, isNull);
      expect(dto.secretRotatedAt, isNull);
      expect(dto.lastTaskRun, isNull);
    });

    test('parses both and falls back to movie_nfo on unknown nfo_naming', () {
      final both = StrmExportSettingsDto.fromJson(const <String, dynamic>{
        'enabled': true,
        'export_root_path': '/data/strm',
        'base_url': 'https://media.example.com',
        'library_ids': <dynamic>[],
        'export_extrafanart': false,
        'nfo_naming': 'both',
        'secret_rotated_at': null,
        'cron_expr': '0 6 * * *',
        'last_task_run': null,
      });
      expect(both.nfoNaming, StrmExportNfoNaming.both);

      final unknown = StrmExportSettingsDto.fromJson(const <String, dynamic>{
        'enabled': true,
        'export_root_path': '/data/strm',
        'base_url': 'https://media.example.com',
        'library_ids': <dynamic>[],
        'export_extrafanart': false,
        'nfo_naming': 'future_mode',
        'secret_rotated_at': null,
        'cron_expr': '0 6 * * *',
        'last_task_run': null,
      });
      expect(unknown.nfoNaming, StrmExportNfoNaming.movieNfo);
    });

    test(
      'updateSettings sends PATCH /strm-export and parses response',
      () async {
        bundle.adapter.enqueueJson(
          method: 'PATCH',
          path: '/strm-export',
          body: const <String, dynamic>{
            'enabled': true,
            'export_root_path': '/data/strm',
            'base_url': 'https://media.example.com',
            'library_ids': <int>[3],
            'export_extrafanart': false,
            'nfo_naming': 'both',
            'secret_rotated_at': null,
            'cron_expr': '*/30 * * * *',
            'last_task_run': null,
          },
        );

        final updated = await api.updateSettings(const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[3],
          'export_extrafanart': false,
          'nfo_naming': 'both',
        });

        final request = bundle.adapter.requests.single;
        expect(request.method, 'PATCH');
        expect(request.path, '/strm-export');
        expect(request.body, const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[3],
          'export_extrafanart': false,
          'nfo_naming': 'both',
        });
        expect(updated.enabled, isTrue);
        expect(updated.libraryIds, <int>[3]);
        expect(updated.nfoNaming, StrmExportNfoNaming.both);
      },
    );

    test('resetSecret sends POST /strm-export/secret/reset', () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/strm-export/secret/reset',
        body: const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[],
          'export_extrafanart': false,
          'secret_rotated_at': '2026-12-04T08:15:00Z',
          'cron_expr': '*/30 * * * *',
          'last_task_run': null,
        },
      );

      final rotated = await api.resetSecret();

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/strm-export/secret/reset');
      expect(rotated.secretRotatedAt, DateTime.utc(2026, 12, 4, 8, 15));
    });
  });

  group('AdvancedSchedulerConfigDto strm_export_sync_cron compatibility', () {
    Map<String, dynamic> baseSchedulerJson({String? strmExportCron}) {
      return <String, dynamic>{
        'worker_default_concurrency': 4,
        'actor_subscription_sync_cron': '0 2 * * *',
        'subscribed_movie_auto_download_cron': '0 3 * * *',
        'download_task_sync_cron': '*/5 * * * *',
        'download_task_auto_import_cron': '*/10 * * * *',
        'movie_stats_sync_cron': '0 4 * * *',
        'media_file_hash_backfill_cron': '0 5 * * *',
        'media_file_scan_cron': '0 6 * * *',
        'media_thumbnail_cron': '0 7 * * *',
        'image_search_index_cron': '0 8 * * *',
        'movie_similarity_recompute_cron': '0 9 * * *',
        'moment_recommendation_generate_cron': '0 10 * * *',
        'daily_recommendation_generate_cron': '0 11 * * *',
        'activity_cleanup_cron': '0 12 * * *',
        'gfriends_filetree_refresh_cron': '0 13 * * *',
        'strm_export_sync_cron': ?strmExportCron,
      };
    }

    test('parses strm_export_sync_cron when present on new backend', () {
      final dto = AdvancedSchedulerConfigDto.fromJson(
        baseSchedulerJson(strmExportCron: '*/30 * * * *'),
      );

      expect(dto.crons['strm_export_sync'], '*/30 * * * *');
      expect(AdvancedSchedulerConfigDto.cronKeys, contains('strm_export_sync'));
    });

    test(
      'falls back to empty string when legacy backend omits strm_export_sync_cron',
      () {
        final dto = AdvancedSchedulerConfigDto.fromJson(baseSchedulerJson());

        expect(dto.crons['strm_export_sync'], '');
        expect(dto.crons['activity_cleanup'], '0 12 * * *');
      },
    );
  });
}
