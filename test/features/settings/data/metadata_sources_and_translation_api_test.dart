import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/data/movie_translation_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late MetadataSourcesApi metadataApi;
  late MovieTranslationApi translationApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    metadataApi = MetadataSourcesApi(apiClient: bundle.apiClient);
    translationApi = MovieTranslationApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  group('MetadataSourceDto & field priorities API', () {
    test('parses number scope and provided_fields capabilities', () {
      final dto = MetadataSourceDto.fromJson(const <String, dynamic>{
        'plugin_id': 'dmm',
        'display_name': 'DMM',
        'supports_actor_movies': true,
        'supported_number_kinds': <String>['standard'],
        'supported_prefixes': <String>[],
        'excluded_prefixes': <String>['FC2-'],
        'provided_fields': <String>['title', 'summary', 'cover_image'],
      });

      expect(dto.supportedNumberKinds, <String>['standard']);
      expect(dto.supportedPrefixes, isEmpty);
      expect(dto.excludedPrefixes, <String>['FC2-']);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.title), isTrue);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.summary), isTrue);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.images), isTrue);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.base), isFalse);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.actors), isFalse);
      expect(dto.supportsFieldGroup(MetadataFieldGroup.tags), isFalse);
    });

    test(
      'falls back to all fields when legacy backend omits provided_fields',
      () {
        final dto = MetadataSourceDto.fromJson(const <String, dynamic>{
          'plugin_id': 'legacy',
          'display_name': 'Legacy',
        });

        expect(dto.supportedNumberKinds, isNull);
        for (final group in MetadataFieldGroup.values) {
          expect(dto.supportsFieldGroup(group), isTrue);
        }
      },
    );

    test('gets and updates 6-slot field priorities', () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/metadata-sources/field-priorities',
        body: const <String, dynamic>{
          'field_priorities': <String, List<String>>{
            'base': <String>['javdb'],
            'title': <String>[],
            'summary': <String>['dmm'],
            'images': <String>[],
            'actors': <String>['javbus'],
            'tags': <String>[],
          },
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/metadata-sources/field-priorities',
        body: const <String, dynamic>{
          'field_priorities': <String, List<String>>{
            'base': <String>[],
            'title': <String>['dmm'],
            'summary': <String>['dmm'],
            'images': <String>[],
            'actors': <String>[],
            'tags': <String>[],
          },
        },
      );

      final loaded = await metadataApi.getFieldPriorities();
      expect(loaded.preferredPluginIdFor(MetadataFieldGroup.base), 'javdb');
      expect(loaded.preferredPluginIdFor(MetadataFieldGroup.title), isNull);
      expect(loaded.preferredPluginIdFor(MetadataFieldGroup.summary), 'dmm');

      final updated = await metadataApi.updateFieldPriorities(
        const MetadataFieldPrioritiesDto(
          priorities: <MetadataFieldGroup, List<String>>{
            MetadataFieldGroup.base: <String>[],
            MetadataFieldGroup.title: <String>['dmm'],
            MetadataFieldGroup.summary: <String>['dmm'],
            MetadataFieldGroup.images: <String>[],
            MetadataFieldGroup.actors: <String>[],
            MetadataFieldGroup.tags: <String>[],
          },
        ),
      );
      final putReq = bundle.adapter.requests.singleWhere(
        (req) =>
            req.method == 'PUT' &&
            req.path == '/system/metadata-sources/field-priorities',
      );
      expect(putReq.body, const <String, dynamic>{
        'field_priorities': <String, List<String>>{
          'base': <String>[],
          'title': <String>['dmm'],
          'summary': <String>['dmm'],
          'images': <String>[],
          'actors': <String>[],
          'tags': <String>[],
        },
      });
      expect(updated.preferredPluginIdFor(MetadataFieldGroup.title), 'dmm');
    });
  });

  group('MovieTranslationApi', () {
    test('gets, updates, and tests movie translation settings', () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': true,
          'has_api_key': true,
          'base_url': 'https://api.deepseek.com',
          'model': 'deepseek-flash',
          'api_type': 'responses',
          'reasoning_effort': 'medium',
          'timeout_seconds': 45.5,
          'min_release_year': 2018,
          'target_language': 'en',
          'updated_at': '2026-12-13T05:00:00Z',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': true,
          'has_api_key': false,
          'base_url': 'http://127.0.0.1:11434',
          'model': 'qwen3',
          'api_type': 'chat_completions',
          'reasoning_effort': 'auto',
          'timeout_seconds': 60.0,
          'min_release_year': null,
          'target_language': 'zh-CN',
          'updated_at': '2026-12-13T05:05:00Z',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/test',
        body: const <String, dynamic>{
          'ok': true,
          'duration_ms': 312,
          'sample_output': '你好',
          'error_code': null,
          'error_message': null,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/reset',
        body: const <String, dynamic>{'reset_count': 7},
      );

      final loaded = await translationApi.getSettings();
      expect(loaded.enabled, isTrue);
      expect(loaded.hasApiKey, isTrue);
      expect(loaded.apiType, MovieTranslationApiType.responses);
      expect(loaded.reasoningEffort, MovieTranslationReasoningEffort.medium);
      expect(loaded.timeoutSeconds, 45.5);
      expect(loaded.minReleaseYear, 2018);
      expect(loaded.targetLanguage, MovieTranslationTargetLanguage.en);
      expect(loaded.updatedAt, DateTime.utc(2026, 12, 13, 5));

      final updated = await translationApi
          .updateSettings(const <String, dynamic>{
            'enabled': true,
            'api_key': '',
            'base_url': 'http://127.0.0.1:11434',
            'model': 'qwen3',
            'api_type': 'chat_completions',
            'reasoning_effort': 'auto',
            'timeout_seconds': 60.0,
            'min_release_year': null,
            'target_language': 'zh-CN',
          });
      expect(updated.hasApiKey, isFalse);
      expect(updated.minReleaseYear, isNull);
      expect(updated.targetLanguage, MovieTranslationTargetLanguage.zhCN);

      final testResult = await translationApi
          .testConnection(const <String, dynamic>{
            'base_url': 'http://127.0.0.1:11434',
            'model': 'qwen3',
            'target_language': 'en',
          });
      expect(testResult.ok, isTrue);
      expect(testResult.durationMs, 312);
      expect(testResult.sampleOutput, '你好');
      final testReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'POST' &&
            item.path == '/system/movie-translation/test',
      );
      expect(testReq.body['target_language'], 'en');

      expect(await translationApi.resetTranslations(), 7);
    });

    test(
      'defaults target_language to zh-CN when omitted by legacy backend',
      () {
        final dto =
            MovieTranslationSettingsDto.fromJson(const <String, dynamic>{
              'enabled': false,
              'has_api_key': false,
              'base_url': 'https://api.deepseek.com',
              'model': 'deepseek-flash',
              'api_type': 'chat_completions',
              'reasoning_effort': 'none',
              'timeout_seconds': 60.0,
            });
        expect(dto.targetLanguage, MovieTranslationTargetLanguage.zhCN);
      },
    );
  });

  group('AdvancedSchedulerConfigDto movie translation crons', () {
    Map<String, dynamic> baseSchedulerJson({
      String? summaryBackfillCron,
      String? translationCron,
    }) {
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
        'movie_summary_backfill_cron': ?summaryBackfillCron,
        'movie_translation_cron': ?translationCron,
      };
    }

    test('parses new cron fields when present', () {
      final dto = AdvancedSchedulerConfigDto.fromJson(
        baseSchedulerJson(
          summaryBackfillCron: '0 4 * * *',
          translationCron: '30 4 * * *',
        ),
      );
      expect(dto.crons['movie_summary_backfill'], '0 4 * * *');
      expect(dto.crons['movie_translation'], '30 4 * * *');
    });

    test('falls back to empty string when omitted on legacy backend', () {
      final dto = AdvancedSchedulerConfigDto.fromJson(baseSchedulerJson());
      expect(dto.crons['movie_summary_backfill'], '');
      expect(dto.crons['movie_translation'], '');
    });
  });
}
