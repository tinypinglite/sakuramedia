import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_list_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

class _PresetSubscriptionStatus extends MovieSubscriptionStatusSelection {
  _PresetSubscriptionStatus(this._initial);

  final MovieSubscriptionStatus? _initial;

  @override
  MovieSubscriptionStatus? build() => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/download-clients',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/download-tasks',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    );
  });

  tearDown(() async {
    dismissAllToast();
    bundle.dispose();
  });

  testWidgets(
    'desktop failed tab supports single-row reset and reset-all confirmation',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 2, 'failed': 2},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(11, 'FAIL-001', 'failed', lastError: 'timeout'),
            _subscriptionItem(12, 'FAIL-002', 'failed', lastError: '502'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 2,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          movieSubscriptionStatusSelectionProvider.overrideWith(
            () => _PresetSubscriptionStatus(MovieSubscriptionStatus.failed),
          ),
        ],
        home: const MovieSubscriptionListSection(mobile: false),
      );
      await tester.pumpAndSettle();

      // 单行重置发送对应 movie_ids。
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: const <String, dynamic>{'reset_count': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(12, 'FAIL-002', 'failed', lastError: '502'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 2, 'failed': 1, 'pending': 1},
      );

      final rowResetButtons = find.byKey(
        const Key('movie-subscription-row-reset-search'),
      );
      expect(rowResetButtons, findsNWidgets(2));
      await tester.tap(rowResetButtons.first);
      await tester.pumpAndSettle();

      final singleResetPost = bundle.adapter.requests.lastWhere(
        (r) =>
            r.method == 'POST' && r.path == '/movie-subscriptions/search/reset',
      );
      expect(singleResetPost.body, <String, dynamic>{
        'movie_ids': <int>[11],
      });

      // 顶栏「重置全部」弹确认框后按 status=failed 提交。
      final resetAllButton = find.byKey(
        const Key('movie-subscriptions-reset-all-button'),
      );
      expect(resetAllButton, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(resetAllButton));
      await tester.tap(resetAllButton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-dialog')),
        findsOneWidget,
      );

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: const <String, dynamic>{'reset_count': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 2, 'failed': 0, 'pending': 2},
      );

      await tester.tap(find.text(l10n.subscriptionResetAllConfirmLabel));
      await tester.pumpAndSettle();

      final resetAllPost = bundle.adapter.requests.lastWhere(
        (r) =>
            r.method == 'POST' && r.path == '/movie-subscriptions/search/reset',
      );
      expect(resetAllPost.body, <String, dynamic>{'status': 'failed'});
      dismissAllToast();
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'desktop import_failed tab hides reset-all and single-row reset actions',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 1, 'import_failed': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(21, 'IMP-001', 'import_failed'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          movieSubscriptionStatusSelectionProvider.overrideWith(
            () =>
                _PresetSubscriptionStatus(MovieSubscriptionStatus.importFailed),
          ),
        ],
        home: const MovieSubscriptionListSection(mobile: false),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('movie-subscription-row-reset-search')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'desktop reset-all hides while searching when status counts are unavailable',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        statusCode: 500,
        body: const <String, dynamic>{'message': 'failed'},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(25, 'FAIL-025', 'failed'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          movieSubscriptionStatusSelectionProvider.overrideWith(
            () => _PresetSubscriptionStatus(MovieSubscriptionStatus.failed),
          ),
        ],
        home: const MovieSubscriptionListSection(mobile: false),
      );
      await tester.pumpAndSettle();

      // 无搜索时列表总数等于状态总数，仍可作为 count 的兜底。
      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-button')),
        findsOneWidget,
      );

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(25, 'FAIL-025', 'failed'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );
      await tester.enterText(find.byType(EditableText), 'FAIL-025');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 搜索态下 total 是筛选结果数，不能冒充“重置全部”的全量数量。
      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'mobile exhausted tab puts reset-all in list header and scopes selection bar actions',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 1, 'exhausted': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(31, 'EXH-001', 'exhausted'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        overrides: [
          movieSubscriptionStatusSelectionProvider.overrideWith(
            () => _PresetSubscriptionStatus(MovieSubscriptionStatus.exhausted),
          ),
        ],
        home: const MovieSubscriptionListSection(mobile: true),
      );
      await tester.pumpAndSettle();

      // 移动端全量重置收口在列表头玻璃图标钮，不再放在列表正文中。
      final resetAllButton = find.descendant(
        of: find.byType(AppMobileListHeader),
        matching: find.byKey(const Key('movie-subscriptions-reset-all-button')),
      );
      expect(resetAllButton, findsOneWidget);
      expect(tester.widget(resetAllButton), isA<AppGlassIconButton>());

      final l10n = AppLocalizations.of(tester.element(resetAllButton));
      await tester.tap(resetAllButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('movie-subscriptions-reset-all-dialog')),
        findsNothing,
      );

      // 进入多选后，「已放弃」标签页底栏保留重置查询、删除任务、取消订阅，不展示无意义的重新导入。
      await tester.tap(
        find.byKey(const Key('movie-subscriptions-enter-selection-button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('movie-subscriptions-batch-reset-search-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('movie-subscriptions-batch-delete-downloads-button'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('movie-subscriptions-batch-unsubscribe-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('movie-subscriptions-batch-retrigger-imports-button'),
        ),
        findsNothing,
      );

      // 选中条目并点击批量重置。
      await tester.tap(find.byKey(const Key('movie-subscription-row-EXH-001')));
      await tester.pumpAndSettle();

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: const <String, dynamic>{'reset_count': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 1, 'exhausted': 0, 'pending': 1},
      );

      await tester.tap(
        find.byKey(const Key('movie-subscriptions-batch-reset-search-button')),
      );
      await tester.pumpAndSettle();

      final batchPost = bundle.adapter.requests.lastWhere(
        (r) =>
            r.method == 'POST' && r.path == '/movie-subscriptions/search/reset',
      );
      expect(batchPost.body, <String, dynamic>{
        'movie_ids': <int>[31],
      });
      dismissAllToast();
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets('mobile all tab folds secondary batch actions into more drawer', (
    tester,
  ) async {
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movie-subscriptions/status-counts',
      body: const <String, dynamic>{'total': 1, 'import_failed': 1},
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movie-subscriptions',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          _subscriptionItem(32, 'IMP-032', 'import_failed'),
        ],
        'page': 1,
        'page_size': 20,
        'total': 1,
      },
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: true,
      overrides: [
        movieSubscriptionStatusSelectionProvider.overrideWith(
          () => _PresetSubscriptionStatus(null),
        ),
      ],
      home: const MovieSubscriptionListSection(mobile: true),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('movie-subscriptions-enter-selection-button')),
    );
    await tester.pumpAndSettle();

    // 「全部」标签页底栏保持 3 钮，不把 4 个按钮硬挤在同一行。
    expect(
      find.byKey(const Key('movie-subscriptions-batch-reset-search-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('movie-subscriptions-batch-more-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('movie-subscriptions-batch-unsubscribe-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('movie-subscription-row-IMP-032')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('movie-subscriptions-batch-more-button')),
    );
    await tester.pumpAndSettle();

    final drawer = find.byKey(
      const Key('movie-subscriptions-batch-more-actions'),
    );
    expect(drawer, findsOneWidget);
    expect(
      find.descendant(
        of: drawer,
        matching: find.byKey(
          const Key('movie-subscriptions-batch-retrigger-imports-button'),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: drawer,
        matching: find.byKey(
          const Key('movie-subscriptions-batch-delete-downloads-button'),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'mobile batch reset shows loading and blocks duplicate taps while pending',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 1, 'exhausted': 1},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            _subscriptionItem(41, 'EXH-002', 'exhausted'),
          ],
          'page': 1,
          'page_size': 20,
          'total': 1,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        overrides: [
          movieSubscriptionStatusSelectionProvider.overrideWith(
            () => _PresetSubscriptionStatus(MovieSubscriptionStatus.exhausted),
          ),
        ],
        home: const MovieSubscriptionListSection(mobile: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('movie-subscriptions-enter-selection-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('movie-subscription-row-EXH-002')));
      await tester.pumpAndSettle();

      final postCompleter = Completer<ResponseBody>();
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        responder: (_, _) => postCompleter.future,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-subscriptions',
        body: const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movie-subscriptions/status-counts',
        body: const <String, dynamic>{'total': 1, 'exhausted': 0, 'pending': 1},
      );

      final resetButtonFinder = find.byKey(
        const Key('movie-subscriptions-batch-reset-search-button'),
      );
      await tester.tap(resetButtonFinder);
      await tester.pump(const Duration(milliseconds: 20));

      final pendingButton = tester.widget<AppButton>(resetButtonFinder);
      expect(pendingButton.isLoading, isTrue);
      expect(pendingButton.onPressed, isNull);
      expect(
        bundle.adapter.hitCount('POST', '/movie-subscriptions/search/reset'),
        1,
      );

      await tester.tap(resetButtonFinder);
      await tester.pump();
      expect(
        find.byKey(const Key('movie-subscriptions-selection-header')),
        findsOneWidget,
      );
      expect(
        bundle.adapter.hitCount('POST', '/movie-subscriptions/search/reset'),
        1,
      );

      postCompleter.complete(
        ResponseBody.fromString(
          '{"reset_count":1}',
          200,
          headers: const <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('movie-subscriptions-selection-header')),
        findsNothing,
      );
      dismissAllToast();
      await tester.pump(const Duration(seconds: 4));
    },
  );
}

Map<String, dynamic> _subscriptionItem(
  int id,
  String number,
  String status, {
  String? lastError,
}) => <String, dynamic>{
  'movie_id': id,
  'movie_number': number,
  'title': 'Title $number',
  'status': status,
  'is_fresh': false,
  'attempt_count': status == 'exhausted' ? 3 : 0,
  'attempt_limit': 3,
  'last_error': lastError,
  'dead_download_task_count': 0,
  'media_count': 0,
};
