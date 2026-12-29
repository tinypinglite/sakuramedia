import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/data/movie_translation_api.dart';
import 'package:sakuramedia/features/settings/pages/metadata_sources_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets('loads metadata sources and saves their order', (tester) async {
    _enqueueSources(bundle, <Map<String, dynamic>>[
      <String, dynamic>{
        'plugin_id': 'source_a',
        'display_name': 'Source A',
        'supports_actor_movies': true,
      },
      <String, dynamic>{
        'plugin_id': 'source_b',
        'display_name': 'Source B',
        'supports_actor_movies': false,
      },
    ]);
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/metadata-sources/order',
      body: <String, dynamic>{'ok': true},
    );

    await _pumpPage(tester, bundle);

    expect(
      find.byKey(const Key('metadata-actor-movie-source-source_a')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('metadata-actor-movie-source-source_b')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('metadata-source-down-source_a')));
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);
    await tester.tap(find.byKey(const Key('metadata-sources-save-button')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    final request = bundle.adapter.requests.singleWhere(
      (item) =>
          item.method == 'PUT' && item.path == '/system/metadata-sources/order',
    );
    expect(request.body, <String, dynamic>{
      'plugin_ids': <String>['source_b', 'source_a'],
    });
    expect(find.text('未保存'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an empty state when no metadata plugin is loaded', (
    tester,
  ) async {
    _enqueueSources(bundle, const <Map<String, dynamic>>[]);

    await _pumpPage(tester, bundle);

    expect(
      find.byKey(const Key('metadata-sources-empty-state')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('binds one stats source and one review source with dirty state', (
    tester,
  ) async {
    bool? bindingsDirty;
    _enqueueSources(bundle, <Map<String, dynamic>>[
      <String, dynamic>{'plugin_id': 'source_a', 'display_name': 'Source A'},
    ]);
    _enqueueBindings(
      bundle,
      statsSource: 'stats_a',
      reviewSource: 'review_a',
      statsAvailable: true,
      availableStats: const <Map<String, dynamic>>[
        <String, dynamic>{'plugin_id': 'stats_a', 'display_name': 'Stats A'},
        <String, dynamic>{'plugin_id': 'stats_b', 'display_name': 'Stats B'},
      ],
      putBody: const <String, dynamic>{
        'stats_source': 'stats_b',
        'review_source': 'review_b',
        'stats_source_available': true,
        'review_source_available': true,
        'pending_restart': <String>['api', 'aps'],
      },
    );

    await _pumpPage(
      tester,
      bundle,
      onDirtyChanged: (dirty) => bindingsDirty = dirty,
    );

    expect(
      find.byKey(const Key('metadata-actor-movie-sources-card')),
      findsNothing,
    );

    await _selectOption(tester, label: '互动数来源', option: 'Stats B');
    await _selectOption(tester, label: '评论来源', option: 'Review B');
    expect(bindingsDirty, isTrue);

    final saveBindingsButton = find.byKey(
      const Key('plugin-bindings-save-button'),
    );
    await tester.ensureVisible(saveBindingsButton);
    await tester.tap(saveBindingsButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    final request = bundle.adapter.requests.singleWhere(
      (item) => item.method == 'PUT' && item.path == '/system/plugins/bindings',
    );
    expect(request.body, <String, dynamic>{
      'stats_source': 'stats_b',
      'review_source': 'review_b',
    });
    expect(bindingsDirty, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clears unavailable bindings when another source changes', (
    tester,
  ) async {
    _enqueueSources(bundle, <Map<String, dynamic>>[
      <String, dynamic>{'plugin_id': 'source_a', 'display_name': 'Source A'},
    ]);
    _enqueueBindings(
      bundle,
      statsSource: 'removed_stats_plugin',
      reviewSource: 'review_a',
      statsAvailable: false,
      availableStats: const <Map<String, dynamic>>[
        <String, dynamic>{'plugin_id': 'stats_b', 'display_name': 'Stats B'},
      ],
      putBody: const <String, dynamic>{
        'stats_source': null,
        'review_source': 'review_b',
        'pending_restart': <String>['api', 'aps'],
      },
    );

    await _pumpPage(tester, bundle);

    await _selectOption(tester, label: '评论来源', option: 'Review B');
    final saveBindingsButton = find.byKey(
      const Key('plugin-bindings-save-button'),
    );
    await tester.ensureVisible(saveBindingsButton);
    await tester.tap(saveBindingsButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    final request = bundle.adapter.requests.singleWhere(
      (item) => item.method == 'PUT' && item.path == '/system/plugins/bindings',
    );
    expect(request.body, <String, dynamic>{
      'stats_source': null,
      'review_source': 'review_b',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'displays source capabilities and filters 6-slot field priorities by capability',
    (tester) async {
      bool? dirtyState;
      _enqueueSources(bundle, <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'source_dmm',
          'display_name': 'DMM',
          'supports_actor_movies': true,
          'supported_number_kinds': <String>['standard'],
          'supported_prefixes': <String>[],
          'excluded_prefixes': <String>['FC2-'],
          'provided_fields': <String>[
            'title',
            'summary',
            'cover_image',
            'plot_images',
          ],
        },
        <String, dynamic>{
          'plugin_id': 'source_fc2',
          'display_name': 'FC2 Hub',
          'supports_actor_movies': false,
          'supported_number_kinds': <String>['fc2'],
          'supported_prefixes': <String>[],
          'excluded_prefixes': <String>[],
          'provided_fields': <String>['title', 'actors', 'tags'],
        },
      ]);
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/metadata-sources/field-priorities',
        body: const <String, dynamic>{
          'field_priorities': <String, List<String>>{
            'base': <String>[],
            'title': <String>[],
            'summary': <String>['source_dmm'],
            'images': <String>[],
            'actors': <String>['source_fc2'],
            'tags': <String>[],
          },
        },
      );

      await _pumpPage(
        tester,
        bundle,
        onDirtyChanged: (dirty) => dirtyState = dirty,
      );

      expect(find.text('仅 常规有码 · 排除 FC2-'), findsOneWidget);
      expect(find.text('仅 FC2'), findsOneWidget);

      final summaryField = find.widgetWithText(AppSelectField<String?>, '简介');
      await tester.ensureVisible(summaryField);
      await tester.tap(summaryField);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppGlassMenuRow, 'DMM'), findsOneWidget);
      expect(find.widgetWithText(AppGlassMenuRow, 'FC2 Hub'), findsNothing);
      await tester.tap(find.widgetWithText(AppGlassMenuRow, 'DMM'));
      await tester.pumpAndSettle();

      await _selectOption(tester, label: '演员', option: 'FC2 Hub');
      expect(dirtyState, isTrue);

      final saveButton = find.widgetWithText(AppButton, '保存优先源');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final putReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'PUT' &&
            item.path == '/system/metadata-sources/field-priorities',
      );
      expect(putReq.body, const <String, dynamic>{
        'field_priorities': <String, List<String>>{
          'base': <String>[],
          'title': <String>[],
          'summary': <String>['source_dmm'],
          'images': <String>[],
          'actors': <String>['source_fc2'],
          'tags': <String>[],
        },
      });
      expect(dirtyState, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'edits, tests, and saves built-in movie translation settings with api key semantics',
    (tester) async {
      bool? dirtyState;
      _enqueueSources(bundle, <Map<String, dynamic>>[
        <String, dynamic>{'plugin_id': 'source_a', 'display_name': 'Source A'},
      ]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': false,
          'has_api_key': true,
          'base_url': 'https://api.deepseek.com',
          'model': 'deepseek-flash',
          'api_type': 'chat_completions',
          'reasoning_effort': 'none',
          'timeout_seconds': 60.0,
          'min_release_year': 2015,
          'updated_at': '2026-12-13T05:00:00Z',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/test',
        body: const <String, dynamic>{
          'ok': true,
          'duration_ms': 245,
          'sample_output': '你好',
          'error_code': null,
          'error_message': null,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': true,
          'has_api_key': false,
          'base_url': 'https://api.deepseek.com',
          'model': 'deepseek-chat',
          'api_type': 'responses',
          'reasoning_effort': 'low',
          'timeout_seconds': 45.0,
          'min_release_year': null,
          'updated_at': '2026-12-13T05:10:00Z',
        },
      );

      await _pumpPage(
        tester,
        bundle,
        onDirtyChanged: (dirty) => dirtyState = dirty,
      );

      final card = find.byKey(const Key('movie-translation-settings-card'));
      await tester.ensureVisible(card);

      expect(
        find.descendant(of: card, matching: find.text('清空密钥')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(AppPasswordField)),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: card, matching: find.byType(AppSwitch)),
      );
      await tester.pump();
      expect(dirtyState, isTrue);

      final modelField = find.descendant(
        of: card,
        matching: find.widgetWithText(AppTextField, '模型'),
      );
      await tester.ensureVisible(modelField);
      await tester.enterText(modelField, 'deepseek-chat');
      await tester.pump();

      final timeoutField = find.descendant(
        of: card,
        matching: find.widgetWithText(AppTextField, '超时时间'),
      );
      await tester.ensureVisible(timeoutField);
      await tester.enterText(timeoutField, '45');
      await tester.pump();

      final yearField = find.descendant(
        of: card,
        matching: find.widgetWithText(AppTextField, '批处理最早发行年份'),
      );
      await tester.ensureVisible(yearField);
      await tester.enterText(yearField, '');
      await tester.pump();

      final apiTypeField = find.descendant(
        of: card,
        matching: find.widgetWithText(
          AppSelectField<MovieTranslationApiType>,
          'API 类型',
        ),
      );
      await tester.ensureVisible(apiTypeField);
      await tester.tap(apiTypeField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Responses (responses)').last);
      await tester.pumpAndSettle();

      final effortField = find.descendant(
        of: card,
        matching: find.widgetWithText(
          AppSelectField<MovieTranslationReasoningEffort>,
          '思考强度',
        ),
      );
      await tester.ensureVisible(effortField);
      await tester.tap(effortField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('低 (low)').last);
      await tester.pumpAndSettle();

      final testButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '测试连接'),
      );
      await tester.ensureVisible(testButton);
      await tester.tap(testButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final testReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'POST' &&
            item.path == '/system/movie-translation/test',
      );
      expect(
        (testReq.body as Map<String, dynamic>).containsKey('api_key'),
        isFalse,
      );
      expect(testReq.body['model'], 'deepseek-chat');
      expect(testReq.body['api_type'], 'responses');
      expect(testReq.body['target_language'], 'zh-CN');
      expect(find.text('返回示例：你好'), findsOneWidget);

      final clearKeyButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '清空密钥'),
      );
      await tester.ensureVisible(clearKeyButton);
      await tester.tap(clearKeyButton);
      await tester.pump();

      final saveButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '保存翻译配置'),
      );
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final putReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'PUT' &&
            item.path == '/system/movie-translation/settings',
      );
      expect(putReq.body, const <String, dynamic>{
        'enabled': true,
        'api_key': '',
        'base_url': 'https://api.deepseek.com',
        'model': 'deepseek-chat',
        'api_type': 'responses',
        'reasoning_effort': 'low',
        'timeout_seconds': 45.0,
        'target_language': 'zh-CN',
        'min_release_year': null,
      });
      expect(dirtyState, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switches target language cleanly, disables reset while dirty, and handles reset results and conflicts',
    (tester) async {
      _enqueueSources(bundle, <Map<String, dynamic>>[
        <String, dynamic>{'plugin_id': 'source_a', 'display_name': 'Source A'},
      ]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': true,
          'has_api_key': true,
          'base_url': 'https://api.deepseek.com',
          'model': 'deepseek-flash',
          'api_type': 'chat_completions',
          'reasoning_effort': 'none',
          'timeout_seconds': 60.0,
          'min_release_year': 2015,
          'target_language': 'zh-CN',
          'updated_at': '2026-12-13T05:00:00Z',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/test',
        body: const <String, dynamic>{
          'ok': true,
          'duration_ms': 180,
          'sample_output': 'Hello',
          'error_code': null,
          'error_message': null,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/movie-translation/settings',
        body: const <String, dynamic>{
          'enabled': true,
          'has_api_key': true,
          'base_url': 'https://api.deepseek.com',
          'model': 'deepseek-flash',
          'api_type': 'chat_completions',
          'reasoning_effort': 'none',
          'timeout_seconds': 60.0,
          'min_release_year': 2015,
          'target_language': 'en',
          'updated_at': '2026-12-13T05:05:00Z',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/reset',
        body: const <String, dynamic>{'reset_count': 5},
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/reset',
        body: const <String, dynamic>{'reset_count': 0},
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/movie-translation/reset',
        statusCode: 409,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'movie_translation_sync_running',
            'message': '影片翻译任务正在运行，请先等待或取消后再重置翻译状态',
          },
        },
      );

      await _pumpPage(tester, bundle);

      final card = find.byKey(const Key('movie-translation-settings-card'));
      await tester.ensureVisible(card);

      final langField = find.descendant(
        of: card,
        matching: find.widgetWithText(
          AppSelectField<MovieTranslationTargetLanguage>,
          '目标语言',
        ),
      );
      await tester.ensureVisible(langField);
      await tester.tap(langField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();

      // 脏态下独立「重置翻译状态」按钮禁用。
      final resetButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '重置翻译状态'),
      );
      expect(tester.widget<AppButton>(resetButton).onPressed, isNull);

      // 测试连接携带草稿中的 target_language。
      final testButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '测试连接'),
      );
      await tester.ensureVisible(testButton);
      await tester.tap(testButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final testReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'POST' &&
            item.path == '/system/movie-translation/test',
      );
      expect(testReq.body['target_language'], 'en');

      // 直接保存：无拦截弹窗、仅发 PUT 且不自动调用 reset，并展示引导提示。
      final saveButton = find.descendant(
        of: card,
        matching: find.widgetWithText(AppButton, '保存翻译配置'),
      );
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('翻译配置已保存，如需重翻已翻译影片请点击「重置翻译状态」'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));

      final putReq = bundle.adapter.requests.singleWhere(
        (item) =>
            item.method == 'PUT' &&
            item.path == '/system/movie-translation/settings',
      );
      expect(putReq.body['target_language'], 'en');
      expect(
        bundle.adapter.requests.where(
          (item) =>
              item.method == 'POST' &&
              item.path == '/system/movie-translation/reset',
        ),
        isEmpty,
      );
      expect(tester.widget<AppButton>(resetButton).onPressed, isNotNull);

      // 独立重置成功（reset_count > 0）。
      await tester.ensureVisible(resetButton);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, '重置翻译状态').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('已重置 5 部影片的翻译状态'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));

      // 独立重置空结果（reset_count == 0）。
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, '重置翻译状态').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('没有需要重置的翻译记录'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));

      // 翻译任务进行中返回 409：弹窗保持打开并提示服务端错误文案。
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, '重置翻译状态').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('影片翻译任务正在运行，请先等待或取消后再重置翻译状态'), findsOneWidget);
      expect(find.widgetWithText(AppButton, '重置翻译状态'), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.widgetWithText(AppButton, '取消'));
      await tester.pumpAndSettle();

      final resetRequests = bundle.adapter.requests
          .where(
            (item) =>
                item.method == 'POST' &&
                item.path == '/system/movie-translation/reset',
          )
          .toList();
      expect(resetRequests, hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile intercepts unsaved back navigation when order is dirty', (
    tester,
  ) async {
    _enqueueSources(bundle, const <Map<String, dynamic>>[
      <String, dynamic>{'plugin_id': 'source_a', 'display_name': 'Source A'},
      <String, dynamic>{'plugin_id': 'source_b', 'display_name': 'Source B'},
    ]);

    final router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (context, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push('/metadata-sources'),
                child: const Text('open-metadata-sources'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/metadata-sources',
          builder: (_, _) => const AppMobileSubpageShell(
            title: '元数据来源',
            defaultLocation: '/home',
            child: MetadataSourcesPage(active: true, mobile: true),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpMobileRouter(tester, bundle, router);

    await tester.tap(find.text('open-metadata-sources'));
    await tester.pumpAndSettle();

    expect(find.text('未保存'), findsNothing);
    await tester.tap(find.byKey(const Key('metadata-source-down-source_a')));
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('有未保存的改动'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, '取消'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('metadata-source-down-source_a')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, '确认离开'));
    await tester.pumpAndSettle();

    expect(find.text('open-metadata-sources'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'refresh confirms when plugin bindings are dirty, reloads bindings, and clears dirty state',
    (tester) async {
      bool? dirtyState;
      AppPageRefreshCallback? onRefresh;
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/metadata-sources',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'plugin_id': 'source_a',
            'display_name': 'Source A',
          },
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/system/plugins/bindings',
        body: const <String, dynamic>{
          'stats_source': 'stats_a',
          'review_source': 'review_a',
          'stats_source_available': true,
          'review_source_available': true,
          'stats_fields': <Map<String, dynamic>>[],
          'available_stats_sources': <Map<String, dynamic>>[
            <String, dynamic>{
              'plugin_id': 'stats_a',
              'display_name': 'Stats A',
            },
            <String, dynamic>{
              'plugin_id': 'stats_b',
              'display_name': 'Stats B',
            },
          ],
          'available_review_sources': <Map<String, dynamic>>[
            <String, dynamic>{
              'plugin_id': 'review_a',
              'display_name': 'Review A',
            },
          ],
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        physicalSize: const Size(1000, 1000),
        wrap: (child) => AppPageRefreshRegistrarScope(
          registrar: AppPageRefreshRegistrar(
            register: (callback) => onRefresh = callback,
            unregister: (_) {},
          ),
          child: Scaffold(body: SingleChildScrollView(child: child)),
        ),
        home: MetadataSourcesPage(
          active: true,
          onDirtyChanged: (dirty) => dirtyState = dirty,
        ),
      );
      await tester.pumpAndSettle();

      await _selectOption(tester, label: '互动数来源', option: 'Stats B');
      expect(dirtyState, isTrue);
      expect(find.text('未保存'), findsOneWidget);

      final initialBindingsHits = bundle.adapter.requests
          .where(
            (item) =>
                item.method == 'GET' && item.path == '/system/plugins/bindings',
          )
          .length;
      expect(onRefresh, isNotNull);

      final cancelledRefresh = onRefresh!();
      await tester.pumpAndSettle();
      expect(find.text('有未保存的改动'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, '取消'));
      await tester.pumpAndSettle();
      await cancelledRefresh;

      expect(dirtyState, isTrue);
      expect(find.text('未保存'), findsOneWidget);
      expect(
        bundle.adapter.requests
            .where(
              (item) =>
                  item.method == 'GET' &&
                  item.path == '/system/plugins/bindings',
            )
            .length,
        initialBindingsHits,
      );

      final confirmedRefresh = onRefresh!();
      await tester.pumpAndSettle();
      expect(find.text('有未保存的改动'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, '确认离开'));
      await tester.pumpAndSettle();
      await confirmedRefresh;

      expect(
        bundle.adapter.requests
            .where(
              (item) =>
                  item.method == 'GET' &&
                  item.path == '/system/plugins/bindings',
            )
            .length,
        initialBindingsHits + 1,
      );
      expect(dirtyState, isFalse);
      expect(find.text('未保存'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpMobileRouter(
  WidgetTester tester,
  TestApiBundle bundle,
  GoRouter router,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: AppPlatformScope(
          platform: AppPlatform.mobile,
          child: MaterialApp.router(
            theme: sakuraMobileThemeData.copyWith(platform: TargetPlatform.iOS),
            locale: const Locale('zh'),
            localizationsDelegates: <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            builder: (context, child) =>
                OKToast(child: child ?? const SizedBox.shrink()),
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  ValueChanged<bool>? onDirtyChanged,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: false,
    physicalSize: const Size(1000, 1000),
    wrap: (child) => Scaffold(body: SingleChildScrollView(child: child)),
    home: MetadataSourcesPage(active: true, onDirtyChanged: onDirtyChanged),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectOption(
  WidgetTester tester, {
  required String label,
  required String option,
}) async {
  final field = find.widgetWithText(AppSelectField<String?>, label);
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void _enqueueSources(TestApiBundle bundle, List<Map<String, dynamic>> sources) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/metadata-sources',
    body: sources,
  );
}

void _enqueueBindings(
  TestApiBundle bundle, {
  required String? statsSource,
  required String? reviewSource,
  required bool statsAvailable,
  required List<Map<String, dynamic>> availableStats,
  required Map<String, dynamic> putBody,
}) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/plugins/bindings',
    body: <String, dynamic>{
      'stats_source': statsSource,
      'review_source': reviewSource,
      'stats_source_available': statsAvailable,
      'review_source_available': true,
      'stats_fields': const <Map<String, dynamic>>[],
      'available_stats_sources': availableStats,
      'available_review_sources': const <Map<String, dynamic>>[
        <String, dynamic>{'plugin_id': 'review_a', 'display_name': 'Review A'},
        <String, dynamic>{'plugin_id': 'review_b', 'display_name': 'Review B'},
      ],
    },
  );
  bundle.adapter.enqueueJson(
    method: 'PUT',
    path: '/system/plugins/bindings',
    body: putBody,
  );
}
