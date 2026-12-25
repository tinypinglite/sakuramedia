import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/auth/widgets/account_security_content.dart';
import 'package:sakuramedia/features/settings/data/agent_connect_api.dart';
import 'package:sakuramedia/features/settings/pages/configuration_page.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/agent_connect_card.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_guard.dart';

import '../../../support/logged_in_session_store.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore sessionStore;
  late TestApiBundle bundle;

  setUp(() async {
    sessionStore = await buildLoggedInSessionStore();
    bundle = await createTestApiBundle(sessionStore);
  });

  tearDown(() {
    bundle.dispose();
    sessionStore.dispose();
  });

  testWidgets('dirty configuration confirms before back guard allows leaving', (
    tester,
  ) async {
    _enqueueInitialConfig(bundle);
    final guard = AppBackGuardController();

    await pumpWithProviders(
      tester,
      home: AppBackGuardScope(
        controller: guard,
        child: const Scaffold(body: DesktopConfigurationPage()),
      ),
      bundle: bundle,
      theme: sakuraDesktopThemeData,
      physicalSize: const Size(1200, 900),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('configuration-tab-download-selection')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(AppTextField, '最低做种数'), '5');
    await tester.pump();

    final firstAttempt = guard.canLeave();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
      findsOneWidget,
    );

    expect(await guard.canLeave(), isFalse);
    expect(
      find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('configuration-advanced-leave-confirm-dialog'),
        ),
        matching: find.text('取消'),
      ),
    );
    await tester.pumpAndSettle();
    expect(await firstAttempt, isFalse);

    final secondAttempt = guard.canLeave();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('configuration-advanced-leave-confirm-dialog'),
        ),
        matching: find.text('确认离开'),
      ),
    );
    await tester.pumpAndSettle();

    expect(await secondAttempt, isTrue);
    expect(
      find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('strm export tab opens and confirms before leaving when dirty', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <dynamic>[],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/strm-export',
      body: const <String, dynamic>{
        'enabled': false,
        'export_root_path': '',
        'base_url': '',
        'library_ids': <int>[],
        'export_extrafanart': false,
        'secret_rotated_at': null,
        'cron_expr': '*/30 * * * *',
        'last_task_run': null,
      },
    );
    final guard = AppBackGuardController();

    await pumpWithProviders(
      tester,
      home: AppBackGuardScope(
        controller: guard,
        child: const Scaffold(body: DesktopConfigurationPage()),
      ),
      bundle: bundle,
      theme: sakuraDesktopThemeData,
      physicalSize: const Size(1200, 900),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('configuration-tab-strm-export')));
    await tester.pumpAndSettle();

    expect(find.text('基础配置'), findsOneWidget);
    await tester.tap(find.byType(AppSwitch).first);
    await tester.pump();

    final leaveAttempt = guard.canLeave();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('configuration-advanced-leave-confirm-dialog'),
        ),
        matching: find.text('确认离开'),
      ),
    );
    await tester.pumpAndSettle();

    expect(await leaveAttempt, isTrue);
    // 确认离开后草稿应被丢弃，再次修改表单仍应重新激活未保存离开拦截（兼容 DesktopBranchCache 保活场景）。
    expect(find.text('未保存'), findsNothing);
    await tester.tap(find.byType(AppSwitch).first);
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);

    final secondLeaveAttempt = guard.canLeave();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('configuration-advanced-leave-confirm-dialog'),
        ),
        matching: find.text('确认离开'),
      ),
    );
    await tester.pumpAndSettle();
    expect(await secondLeaveAttempt, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'renders grouped rail sections and opens agent connect in place',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries',
        body: const <dynamic>[],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/account/api-keys',
        body: const <dynamic>[],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/account/profile',
        body: const <String, dynamic>{'username': 'admin'},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/account/api-keys',
        body: const <dynamic>[],
      );

      await pumpWithProviders(
        tester,
        home: const Scaffold(body: DesktopConfigurationPage()),
        bundle: bundle,
        theme: sakuraDesktopThemeData,
        physicalSize: const Size(1200, 900),
        overrides: [
          agentSkillsCatalogProvider.overrideWith(
            (ref) => const AgentSkillsCatalogDto(
              skills: <AgentSkillDto>[
                AgentSkillDto(
                  name: 'sakuramedia-acquire',
                  author: 'SakuraMedia',
                  displayName: '补片',
                  displayNameEn: 'Acquire',
                  version: '0.1.0',
                  description: '查片、下载并导入影片',
                  descriptionEn: 'Find, download and import a movie',
                  downloadUrl: 'https://example.com/acquire.zip',
                ),
              ],
            ),
          ),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('通用与账号'), findsOneWidget);
      expect(find.text('媒体与元数据'), findsOneWidget);
      expect(find.text('下载与追片'), findsOneWidget);
      expect(find.text('扩展与运维'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('configuration-tab-agent-connect')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AgentConnectCard), findsOneWidget);
      expect(find.byKey(const Key('agent-connect-create-key')), findsOneWidget);

      await tester.tap(find.byKey(const Key('agent-connect-create-key')));
      await tester.pumpAndSettle();

      expect(find.byType(AccountSecurityContent), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'updating initialTab while dirty prompts via microtask without build-phase crash or duplicate dialog',
    (tester) async {
      _enqueueInitialConfig(bundle);
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/account/api-keys',
        body: const <dynamic>[],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/account/profile',
        body: const <String, dynamic>{'username': 'admin'},
      );

      final targetTab = ValueNotifier<String?>(
        'configuration-tab-download-selection',
      );
      addTearDown(targetTab.dispose);

      await pumpWithProviders(
        tester,
        home: ValueListenableBuilder<String?>(
          valueListenable: targetTab,
          builder: (_, tab, _) =>
              Scaffold(body: DesktopConfigurationPage(initialTab: tab)),
        ),
        bundle: bundle,
        theme: sakuraDesktopThemeData,
        physicalSize: const Size(1200, 900),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(AppTextField, '最低做种数'), '5');
      await tester.pump();

      targetTab.value = 'configuration-tab-agent-connect';
      await tester.pump();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.descendant(
          of: find.byKey(
            const Key('configuration-advanced-leave-confirm-dialog'),
          ),
          matching: find.text('确认离开'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AgentConnectCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'confirming tab switch discards dirty advanced and metadata sources drafts',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/media-libraries',
        body: const <dynamic>[],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/config',
        body: <String, dynamic>{
          'values': <String, dynamic>{
            'media': const <String, dynamic>{
              'allowed_min_video_file_size': 100 * 1024 * 1024,
            },
            'scheduler': const <String, dynamic>{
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
            },
            'logging': const <String, dynamic>{'level': 'INFO'},
          },
          'restart_required': const <String>[],
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/metadata-sources',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'plugin_id': 'source_a',
            'display_name': 'Source A',
          },
          <String, dynamic>{
            'plugin_id': 'source_b',
            'display_name': 'Source B',
          },
        ],
      );

      await pumpWithProviders(
        tester,
        home: const Scaffold(body: DesktopConfigurationPage()),
        bundle: bundle,
        theme: sakuraDesktopThemeData,
        physicalSize: const Size(1200, 1200),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('configuration-tab-advanced')));
      await tester.pumpAndSettle();
      final concurrencyField = find.widgetWithText(AppTextField, '普通任务并发数');
      await tester.ensureVisible(concurrencyField);
      await tester.enterText(concurrencyField, '6');
      await tester.pump();

      await tester.tap(
        find.byKey(const Key('configuration-tab-metadata-sources')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const Key('configuration-advanced-leave-confirm-dialog'),
          ),
          matching: find.text('确认离开'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('metadata-source-down-source_a')));
      await tester.pump();
      expect(find.text('未保存'), findsOneWidget);

      await tester.tap(find.byKey(const Key('configuration-tab-advanced')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const Key('configuration-advanced-leave-confirm-dialog'),
          ),
          matching: find.text('确认离开'),
        ),
      );
      await tester.pumpAndSettle();

      final resetConcurrencyField = tester.widget<AppTextField>(
        find.widgetWithText(AppTextField, '普通任务并发数'),
      );
      expect(resetConcurrencyField.controller?.text, '4');
      expect(find.text('未保存'), findsNothing);

      await tester.tap(
        find.byKey(const Key('configuration-tab-metadata-sources')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('configuration-advanced-leave-confirm-dialog')),
        findsNothing,
      );
      expect(find.text('未保存'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

void _enqueueInitialConfig(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-libraries',
    body: const <dynamic>[],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/indexer-settings',
    body: const <String, dynamic>{'indexers': <dynamic>[]},
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/download-selection-policy',
    body: <String, dynamic>{
      'version': 1,
      'created_at': '2026-10-29T12:00:00Z',
      'updated_at': '2026-10-29T12:00:00Z',
      'rules': <String, dynamic>{
        'schema_version': 1,
        'indexer_kinds': <String>[],
        'indexer_names': <String>[],
        'min_size_bytes': 1024 * 1024 * 1024,
        'max_size_bytes': 40 * 1024 * 1024 * 1024,
        'min_seeders': 1,
        'max_age_days': null,
        'match_title': true,
        'match_description': true,
        'required_groups': <dynamic>[],
        'excluded_terms': <String>[],
        'preferred_groups': <dynamic>[],
        'ranking': <String>['size_desc'],
        'indexer_priority_names': <String>[],
      },
    },
  );
}
