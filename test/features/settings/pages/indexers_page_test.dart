import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/pages/indexers_page.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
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

  testWidgets('desktop edit saves once and closes the dialog', (tester) async {
    _enqueueIndexers(bundle);
    await _pumpPage(tester, bundle, mobile: false);

    await tester.tap(find.byKey(const Key('indexer-entry-edit-0')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppTextField, '例如: 馒头'), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppTextField, '例如: 馒头'), findsNothing);
    expect(bundle.adapter.hitCount('PATCH', '/indexer-settings'), 1);
    await _drainToast(tester);
  });

  testWidgets('mobile editor stays open when save fails', (tester) async {
    _enqueueIndexers(bundle, saveStatusCode: 500);
    await _pumpPage(tester, bundle, mobile: true);

    await tester.tap(find.widgetWithText(MobileEntityListCard, 'MTeam'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('mobile-indexer-detail-edit-button')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('保存'), findsOneWidget);
    expect(bundle.adapter.hitCount('PATCH', '/indexer-settings'), 1);
    await _drainToast(tester);
  });

  testWidgets('mobile delete keeps confirmation open when save fails', (
    tester,
  ) async {
    _enqueueIndexers(bundle, saveStatusCode: 500);
    await _pumpPage(tester, bundle, mobile: true);

    await _confirmMobileDelete(tester, 'MTeam');

    expect(
      find.descendant(
        of: find.byKey(const Key('mobile-indexer-delete-drawer')),
        matching: find.text('删除'),
      ),
      findsOneWidget,
    );
    expect(bundle.adapter.hitCount('PATCH', '/indexer-settings'), 1);
    await _drainToast(tester);
  });

  testWidgets('mobile delete does not validate unrelated entries', (
    tester,
  ) async {
    final indexers = <Map<String, dynamic>>[
      _indexerJson(id: 1, name: 'MTeam', url: 'https://indexer.example.com'),
      _indexerJson(id: 2, name: 'Broken', url: 'ftp://invalid.example.com'),
    ];
    _enqueueIndexers(
      bundle,
      indexers: indexers,
      savedIndexers: <Map<String, dynamic>>[indexers[1]],
    );
    await _pumpPage(tester, bundle, mobile: true);

    await _confirmMobileDelete(tester, 'MTeam');

    expect(bundle.adapter.hitCount('PATCH', '/indexer-settings'), 1);
    expect(find.widgetWithText(MobileEntityListCard, 'Broken'), findsOneWidget);
    await _drainToast(tester);
  });

  testWidgets('desktop delete closes confirmation before a failed save', (
    tester,
  ) async {
    _enqueueIndexers(bundle, saveStatusCode: 500);
    await _pumpPage(tester, bundle, mobile: false);

    await tester.tap(find.byKey(const Key('indexer-entry-delete-0')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('configuration-indexer-delete-dialog')),
        matching: find.text('删除'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('configuration-indexer-delete-dialog')),
      findsNothing,
    );
    expect(bundle.adapter.hitCount('PATCH', '/indexer-settings'), 1);
    await _drainToast(tester);
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
}) async {
  await pumpWithProviders(
    tester,
    home: IndexersPage(mobile: mobile),
    bundle: bundle,
    mobile: mobile,
  );
  await tester.pumpAndSettle();
}

Future<void> _confirmMobileDelete(WidgetTester tester, String name) async {
  await tester.tap(find.widgetWithText(MobileEntityListCard, name));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const Key('mobile-indexer-detail-delete-button')),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('mobile-indexer-delete-drawer')),
      matching: find.text('删除'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Map<String, dynamic> _indexerJson({
  required int id,
  required String name,
  required String url,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'url': url,
    'kind': 'pt',
    'api_key': null,
    'download_clients': <Map<String, dynamic>>[
      <String, dynamic>{'id': 1, 'name': 'qB'},
    ],
  };
}

void _enqueueIndexers(
  TestApiBundle bundle, {
  int saveStatusCode = 200,
  List<Map<String, dynamic>>? indexers,
  List<Map<String, dynamic>>? savedIndexers,
}) {
  final entries =
      indexers ??
      <Map<String, dynamic>>[
        _indexerJson(id: 1, name: 'MTeam', url: 'https://indexer.example.com'),
      ];
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/indexer-settings',
    body: <String, dynamic>{'indexers': entries},
  );
  bundle.adapter.enqueueJson(
    method: 'PATCH',
    path: '/indexer-settings',
    statusCode: saveStatusCode,
    body: saveStatusCode == 200
        ? <String, dynamic>{'indexers': savedIndexers ?? entries}
        : <String, dynamic>{'detail': 'failed'},
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/download-clients',
    body: <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': 'qB',
        'library_id': 1,
        'provider_config': <String, dynamic>{'endpoint': 'http://qb'},
        'created_at': '2026-03-08T09:30:00Z',
        'updated_at': '2026-03-08T10:30:00Z',
      },
    ],
  );
}
