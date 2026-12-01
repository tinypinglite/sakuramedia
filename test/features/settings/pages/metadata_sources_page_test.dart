import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/pages/metadata_sources_page.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';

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

    await tester.tap(find.byKey(const Key('plugin-bindings-save-button')));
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
    await tester.tap(find.byKey(const Key('plugin-bindings-save-button')));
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
  await tester.tap(find.widgetWithText(AppSelectField<String?>, label));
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
