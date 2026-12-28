import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/pages/overview_page.dart';
import 'package:sakuramedia/features/home/pages/system_overview_page.dart';
import 'package:sakuramedia/features/home/widgets/asset_summary_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/home/widgets/overview_work_queue_card.dart';
import 'package:sakuramedia/features/home/widgets/storage_usage_card.dart';
import 'package:sakuramedia/features/home/widgets/watch_trend_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop personal home renders quick pills, puts continue watching first when non-empty, and omits ops cards',
    (tester) async {
      _enqueuePersonalHomeResponses(
        bundle,
        continueWatchingItems: <Map<String, dynamic>>[
          _movieJson(movieNumber: 'CW-001', title: '继续观看影片'),
        ],
      );

      await pumpWithProviders(
        tester,
        home: const DesktopOverviewPage(),
        bundle: bundle,
        mobile: false,
      );
      // 首帧片单未返回时已预留继续观看占位；加载完成后最近添加位置不跳动。
      expect(find.text('继续观看'), findsOneWidget);
      final latestTopBefore = tester.getTopLeft(find.text('最近添加')).dy;
      await _pumpFrames(tester);

      // Quick-access pills visible
      expect(find.text('收藏'), findsOneWidget);
      expect(find.text('最近播放'), findsOneWidget);
      expect(find.text('我的评分'), findsOneWidget);

      // Ops dashboard cards moved out to SystemOverviewPage
      expect(find.byType(OverviewPageHeader), findsNothing);
      expect(find.byType(AssetSummaryCard), findsNothing);
      expect(find.byType(OverviewWorkQueueCard), findsNothing);
      expect(find.byType(WatchTrendCard), findsNothing);
      expect(find.byType(StorageUsageCard), findsNothing);
      expect(bundle.adapter.hitCount('GET', '/status'), 0);

      // Rail order: 继续观看 -> 最近添加 -> 最近订阅
      final continueDy = tester.getTopLeft(find.text('继续观看')).dy;
      final addedDy = tester.getTopLeft(find.text('最近添加')).dy;
      final subscribedDy = tester.getTopLeft(find.text('最近订阅')).dy;
      expect(continueDy, lessThan(addedDy));
      expect(addedDy, lessThan(subscribedDy));
      expect(find.text('CW-001'), findsOneWidget);
      expect(tester.getTopLeft(find.text('最近添加')).dy, latestTopBefore);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop personal home auto-hides continue watching rail when loaded and empty',
    (tester) async {
      _enqueuePersonalHomeResponses(
        bundle,
        continueWatchingItems: const <Map<String, dynamic>>[],
      );

      await pumpWithProviders(
        tester,
        home: const DesktopOverviewPage(),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      expect(find.text('继续观看'), findsNothing);
      expect(find.text('最近添加'), findsOneWidget);
      expect(find.text('最近订阅'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop system overview renders ops dashboard cards', (
    tester,
  ) async {
    _enqueueSystemOverviewResponses(bundle);

    await pumpWithProviders(
      tester,
      home: const SystemOverviewPage(mobile: false),
      bundle: bundle,
      mobile: false,
    );
    await _pumpFrames(tester);

    expect(find.byType(OverviewPageHeader), findsOneWidget);
    expect(find.byType(AssetSummaryCard), findsOneWidget);
    expect(find.byType(OverviewWorkQueueCard), findsOneWidget);
    expect(find.byType(WatchTrendCard), findsOneWidget);
    expect(find.byType(StorageUsageCard), findsOneWidget);
    expect(find.byType(ServiceHealthCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mobile system overview renders shared cards plus service health without desktop header',
    (tester) async {
      _enqueueSystemOverviewResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const SystemOverviewPage(mobile: true),
        bundle: bundle,
        mobile: true,
      );
      await _pumpFrames(tester);

      expect(find.byType(OverviewPageHeader), findsNothing);
      expect(find.byType(OverviewWorkQueueCard), findsNothing);
      expect(find.byType(AssetSummaryCard), findsOneWidget);
      expect(find.byType(WatchTrendCard), findsOneWidget);
      expect(find.byType(StorageUsageCard), findsOneWidget);
      expect(find.byType(ServiceHealthCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop personal home renders onboarding quickstart when latest and subscribed rails are both empty and dismisses on close',
    (tester) async {
      _enqueuePersonalHomeEmptyResponses(bundle);
      _enqueueSystemOverviewResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const DesktopOverviewPage(),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      expect(
        find.byKey(const Key('onboarding-quickstart-card')),
        findsOneWidget,
      );
      expect(bundle.adapter.hitCount('GET', '/status'), 1);

      await tester.tap(
        find.byKey(const Key('onboarding-quickstart-dismiss-button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding-quickstart-card')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

void _enqueueSystemOverviewResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/status',
    body: const <String, dynamic>{
      'actors': <String, dynamic>{'female_total': 10, 'female_subscribed': 3},
      'movies': <String, dynamic>{
        'total': 50,
        'subscribed': 12,
        'playable': 30,
      },
      'media_files': <String, dynamic>{'total': 40, 'total_size_bytes': 1024},
      'media_libraries': <String, dynamic>{'total': 1},
      'thumbnails': <String, dynamic>{'pending': 0},
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/status/image-search',
    body: const <String, dynamic>{
      'enabled': false,
      'healthy': false,
      'index_space': <String, dynamic>{'state': 'uninitialized'},
      'indexing': <String, dynamic>{'pending_thumbnails': 0},
      'embedding_service': <String, dynamic>{'healthy': false},
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/status/insights',
    body: const <String, dynamic>{
      'download_tasks': <String, dynamic>{
        'downloading': 0,
        'importing': 0,
        'imported': 0,
      },
      'media_libraries': <dynamic>[],
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/status/watch-trend',
    body: const <String, dynamic>{
      'range': '30d',
      'total_watched': 0,
      'points': <dynamic>[],
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueuePersonalHomeResponses(
  TestApiBundle bundle, {
  required List<Map<String, dynamic>> continueWatchingItems,
}) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/playlists',
    body: <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 99,
        'name': '最近播放',
        'kind': 'recently_played',
        'description': '',
        'movie_count': continueWatchingItems.length,
        'is_system': true,
        'is_mutable': false,
        'is_deletable': false,
      },
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/playlists/99/movies',
    body: <String, dynamic>{
      'items': continueWatchingItems,
      'page': 1,
      'page_size': 24,
      'total': continueWatchingItems.length,
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/latest',
    body: <String, dynamic>{
      'items': <Map<String, dynamic>>[
        _movieJson(movieNumber: 'NEW-001', title: '最新影片'),
      ],
      'page': 1,
      'page_size': 24,
      'total': 1,
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies',
    body: <String, dynamic>{
      'items': <Map<String, dynamic>>[
        _movieJson(movieNumber: 'SUB-001', title: '订阅影片'),
      ],
      'page': 1,
      'page_size': 24,
      'total': 1,
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/view-history',
    body: const <String, dynamic>{'items': <dynamic>[]},
  );
}

void _enqueuePersonalHomeEmptyResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/playlists',
    body: const <dynamic>[],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/latest',
    body: const <String, dynamic>{
      'items': <dynamic>[],
      'page': 1,
      'page_size': 24,
      'total': 0,
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies',
    body: const <String, dynamic>{
      'items': <dynamic>[],
      'page': 1,
      'page_size': 24,
      'total': 0,
    },
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/view-history',
    body: const <String, dynamic>{'items': <dynamic>[]},
  );
}

Map<String, dynamic> _movieJson({
  required String movieNumber,
  required String title,
}) => <String, dynamic>{
  'id': 1,
  'movie_number': movieNumber,
  'title': title,
  'cover_image': null,
  'release_date': '2025-02-01',
  'duration_minutes': 120,
  'heat': 10,
  'is_subscribed': false,
  'can_play': true,
};
