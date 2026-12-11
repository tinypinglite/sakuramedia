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
    'renders strm_export_sync cron and includes it in scheduler PATCH',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/config',
        body: _configPayload(strmExportCron: '*/30 * * * *'),
      );
      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/config',
        body: _configPayload(
          strmExportCron: '0 */2 * * *',
          restartRequired: const <String>['aps'],
        ),
      );

      await _pumpSection(tester, bundle);

      final field = find.widgetWithText(AppTextField, 'STRM 导出同步');
      await tester.ensureVisible(field);
      expect(field, findsOneWidget);

      await tester.enterText(field, '0 */2 * * *');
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
      expect(scheduler['strm_export_sync_cron'], '0 */2 * * *');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'allows saving scheduler when legacy backend omits strm_export_sync_cron',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/config',
        body: _configPayload(),
      );
      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/config',
        body: _configPayload(mediaFileScanCron: '0 4 * * *'),
      );

      await _pumpSection(tester, bundle);

      final scanField = find.widgetWithText(AppTextField, '媒体文件巡检');
      await tester.ensureVisible(scanField);
      await tester.enterText(scanField, '0 4 * * *');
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
      expect(scheduler['media_file_scan_cron'], '0 4 * * *');
      expect(scheduler.containsKey('strm_export_sync_cron'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'rejects clearing strm_export_sync_cron when backend provided it',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/config',
        body: _configPayload(strmExportCron: '*/30 * * * *'),
      );

      await _pumpSection(tester, bundle);

      final field = find.widgetWithText(AppTextField, 'STRM 导出同步');
      await tester.ensureVisible(field);
      await tester.enterText(field, '');
      await tester.pump();

      final saveButton = find.widgetWithText(AppButton, '保存').at(1);
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();

      expect(bundle.adapter.hitCount('PATCH', '/config'), 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders movie_summary_backfill and movie_translation crons and includes them in PATCH',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/config',
        body: _configPayload(
          movieSummaryBackfillCron: '0 4 * * *',
          movieTranslationCron: '30 4 * * *',
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/config',
        body: _configPayload(
          movieSummaryBackfillCron: '15 3 * * *',
          movieTranslationCron: '45 3 * * *',
          restartRequired: const <String>['aps'],
        ),
      );

      await _pumpSection(tester, bundle);

      final summaryField = find.widgetWithText(AppTextField, '影片存量简介补全');
      await tester.ensureVisible(summaryField);
      expect(summaryField, findsOneWidget);
      await tester.enterText(summaryField, '15 3 * * *');
      await tester.pump();

      final translationField = find.widgetWithText(AppTextField, '影片标题与简介翻译');
      await tester.ensureVisible(translationField);
      expect(translationField, findsOneWidget);
      await tester.enterText(translationField, '45 3 * * *');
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
      expect(scheduler['movie_summary_backfill_cron'], '15 3 * * *');
      expect(scheduler['movie_translation_cron'], '45 3 * * *');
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
  String? strmExportCron,
  String? movieSummaryBackfillCron,
  String? movieTranslationCron,
  String mediaFileScanCron = '0 6 * * *',
  List<String> restartRequired = const <String>[],
}) {
  return <String, dynamic>{
    'values': <String, dynamic>{
      'media': const <String, dynamic>{
        'allowed_min_video_file_size': 100 * 1024 * 1024,
      },
      'scheduler': <String, dynamic>{
        'worker_default_concurrency': 4,
        'actor_subscription_sync_cron': '0 2 * * *',
        'subscribed_movie_auto_download_cron': '0 3 * * *',
        'download_task_sync_cron': '*/5 * * * *',
        'download_task_auto_import_cron': '*/10 * * * *',
        'movie_stats_sync_cron': '0 4 * * *',
        'media_file_hash_backfill_cron': '0 5 * * *',
        'media_file_scan_cron': mediaFileScanCron,
        'media_thumbnail_cron': '0 7 * * *',
        'image_search_index_cron': '0 8 * * *',
        'movie_similarity_recompute_cron': '0 9 * * *',
        'moment_recommendation_generate_cron': '0 10 * * *',
        'daily_recommendation_generate_cron': '0 11 * * *',
        'activity_cleanup_cron': '0 12 * * *',
        'gfriends_filetree_refresh_cron': '0 13 * * *',
        'strm_export_sync_cron': ?strmExportCron,
        'movie_summary_backfill_cron': ?movieSummaryBackfillCron,
        'movie_translation_cron': ?movieTranslationCron,
      },
      'logging': const <String, dynamic>{'level': 'INFO'},
    },
    'restart_required': restartRequired,
  };
}
