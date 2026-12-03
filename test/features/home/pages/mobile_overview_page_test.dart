import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/pages/mobile_overview_page.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/home/widgets/mobile_overview_my_tab.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/in_memory_playlist_order_store.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late InMemoryPlaylistOrderStore orderStore;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    orderStore = InMemoryPlaylistOrderStore();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'home tab loads each overview source once, refreshes once, and omits playlists list',
    (tester) async {
      _enqueueMyTabResponses(bundle);
      await pumpWithProviders(
        tester,
        home: const MobileOverviewMyTab(),
        bundle: bundle,
        mobile: true,
        overrides: [playlistOrderStoreProvider.overrideWithValue(orderStore)],
      );
      await _pumpFrames(tester);

      _expectSourceCounts(bundle, 1);
      expect(find.byType(MobileOverviewPlaylistsSliver), findsNothing);

      _enqueueMyTabResponses(bundle);
      final refreshFuture = tester
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await _pumpFrames(tester);
      await refreshFuture;
      await _pumpFrames(tester);

      _expectSourceCounts(bundle, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders 4 personal tabs, reports tab changes, and opens drawer',
    (tester) async {
      _enqueueMyTabResponses(bundle);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/playlists',
        body: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 7,
            'name': '周末片单',
            'kind': 'custom',
            'description': '',
            'movie_count': 2,
            'is_system': false,
            'is_mutable': true,
            'is_deletable': true,
          },
        ],
      );

      final scaffoldKey = GlobalKey<ScaffoldState>();
      await pumpWithProviders(
        tester,
        home: const MobileOverviewPage(),
        bundle: bundle,
        mobile: true,
        overrides: [playlistOrderStoreProvider.overrideWithValue(orderStore)],
        wrap: (child) =>
            Scaffold(key: scaffoldKey, drawer: const Drawer(), body: child),
      );
      await _pumpFrames(tester);

      expect(find.widgetWithText(Tab, '主页'), findsOneWidget);
      expect(find.widgetWithText(Tab, '片单'), findsOneWidget);
      expect(find.widgetWithText(Tab, '时刻'), findsOneWidget);
      expect(find.widgetWithText(Tab, '切片'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MobileOverviewPage)),
      );
      expect(container.read(mobileOverviewTabIndexProvider), 0);

      await tester.fling(
        find.byType(TabBarView),
        const Offset(-320, 0),
        1000,
      );
      await _pumpFrames(tester);
      expect(container.read(mobileOverviewTabIndexProvider), 1);
      expect(find.text('周末片单'), findsOneWidget);

      await tester.tap(find.byType(Tab).first);
      await _pumpFrames(tester);
      expect(container.read(mobileOverviewTabIndexProvider), 0);

      await tester.tap(find.byKey(const Key('mobile-overview-menu-button')));
      await _pumpFrames(tester);
      expect(scaffoldKey.currentState?.isDrawerOpen, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueueMyTabResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/latest',
    body: _page(pageSize: 12),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies',
    body: _page(pageSize: 24),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/playlists',
    body: const <dynamic>[],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/view-history',
    body: const <String, dynamic>{'items': <dynamic>[]},
  );
}

Map<String, dynamic> _page({required int pageSize}) {
  return <String, dynamic>{
    'items': const <dynamic>[],
    'page': 1,
    'page_size': pageSize,
    'total': 0,
  };
}

void _expectSourceCounts(TestApiBundle bundle, int count) {
  expect(bundle.adapter.hitCount('GET', '/movies/latest'), count);
  expect(bundle.adapter.hitCount('GET', '/movies'), count);
  expect(bundle.adapter.hitCount('GET', '/playlists'), count);
  expect(bundle.adapter.hitCount('GET', '/view-history'), count);
}
