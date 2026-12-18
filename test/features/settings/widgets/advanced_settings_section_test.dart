import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_section.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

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
    'scheduler card keeps worker concurrency and directs cron editing to Task Center',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/config',
        body: _configPayload(workerConcurrency: 4),
      );
      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/config',
        body: _configPayload(
          workerConcurrency: 6,
          restartRequired: const <String>['app'],
        ),
      );

      await _pumpSection(tester, bundle);

      expect(find.widgetWithText(AppTextField, 'STRM 导出同步'), findsNothing);
      expect(find.widgetWithText(AppTextField, '媒体文件巡检'), findsNothing);
      expect(find.textContaining('任务中心'), findsWidgets);

      final concurrencyField = find.widgetWithText(AppTextField, '普通任务并发数');
      await tester.ensureVisible(concurrencyField);
      await tester.enterText(concurrencyField, '6');
      await tester.pump();

      final saveButton = find.widgetWithText(AppButton, '保存').at(1);
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final patch = bundle.adapter.requests.singleWhere(
        (req) => req.method == 'PATCH' && req.path == '/config',
      );
      final scheduler = patch.body['scheduler'] as Map<String, dynamic>;
      expect(scheduler, const <String, dynamic>{
        'worker_default_concurrency': 6,
      });
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpSection(WidgetTester tester, TestApiBundle bundle) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: false,
    physicalSize: const Size(1200, 1800),
    wrap: (child) => Scaffold(body: SingleChildScrollView(child: child)),
    home: const DesktopAdvancedSettingsSection(active: true),
  );
  await tester.pumpAndSettle();
}

Map<String, dynamic> _configPayload({
  int workerConcurrency = 4,
  List<String> restartRequired = const <String>[],
}) {
  return <String, dynamic>{
    'values': <String, dynamic>{
      'media': const <String, dynamic>{
        'allowed_min_video_file_size': 100 * 1024 * 1024,
      },
      'scheduler': <String, dynamic>{
        'worker_default_concurrency': workerConcurrency,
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
      },
      'logging': const <String, dynamic>{'level': 'INFO'},
    },
    'restart_required': restartRequired,
  };
}
