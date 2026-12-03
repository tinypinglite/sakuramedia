import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/movies/pages/rankings_page.dart';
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
    'desktop discovery hub renders 3 tabs, orders featured sections with daily first & taste last, and supports roam + rankings',
    (tester) async {
      _enqueueFeaturedResponses(bundle);
      _enqueueRoamResponse(
        bundle,
        shelves: <Map<String, dynamic>>[
          _shelfJson(
            key: 'tag:9',
            type: 'tag_deep_dive',
            title: '隐藏佳作 · 剧情',
            subtitle: '按你偏好的标签挖出的未看影片',
            anchorType: 'tag',
            anchorId: 9,
            anchorLabel: '剧情',
            movieNumber: 'ROAM-001',
          ),
        ],
      );
      _enqueueRankingsResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const DiscoveryHubPage(mobile: false),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      // 3 tabs visible
      expect(find.widgetWithText(Tab, '精选'), findsOneWidget);
      expect(find.widgetWithText(Tab, '漫游'), findsOneWidget);
      expect(find.widgetWithText(Tab, '榜单'), findsOneWidget);

      // Tab 1 (精选) section order: 今日推荐 -> 女优上新 -> 热门新片 -> 推荐时刻 -> 观影偏好
      final dailyDy = tester.getTopLeft(find.text('今日推荐')).dy;
      final followDy = tester.getTopLeft(find.text('女优上新')).dy;
      final hotDy = tester.getTopLeft(find.text('热门新片')).dy;
      final momentDy = tester.getTopLeft(find.text('推荐时刻')).dy;
      final tasteDy = tester.getTopLeft(find.text('观影偏好')).dy;
      expect(dailyDy, lessThan(followDy));
      expect(followDy, lessThan(hotDy));
      expect(hotDy, lessThan(momentDy));
      expect(momentDy, lessThan(tasteDy));

      // Switch to Tab 2 (漫游)
      await tester.tap(find.widgetWithText(Tab, '漫游'));
      await _pumpFrames(tester);

      expect(find.text('全部影片'), findsOneWidget);
      expect(find.text('仅可播放'), findsOneWidget);
      expect(find.text('避开已看过'), findsOneWidget);
      expect(find.text('优先新面孔'), findsOneWidget);
      expect(find.text('隐藏佳作 · 剧情'), findsOneWidget);
      expect(find.text('按你偏好的标签挖出的未看影片'), findsOneWidget);
      expect(find.text('查看全部'), findsOneWidget);
      expect(find.text('ROAM-001'), findsOneWidget);

      // Reroll all -> empty state with relax filter action
      _enqueueRoamResponse(bundle, shelves: const <Map<String, dynamic>>[]);
      await tester.tap(find.text('换一批').first);
      await _pumpFrames(tester);

      expect(find.text('暂无可漫游的影片'), findsOneWidget);
      expect(find.text('放宽筛选条件'), findsOneWidget);

      _enqueueRoamResponse(
        bundle,
        scope: 'all',
        excludeWatched: false,
        preferNewFaces: false,
        shelves: <Map<String, dynamic>>[
          _shelfJson(
            key: 'fresh:1',
            type: 'fresh_mix',
            title: '放宽后的漫游货架',
            subtitle: '全库随机探索',
            movieNumber: 'ROAM-002',
          ),
        ],
      );
      await tester.tap(find.text('放宽筛选条件'));
      await _pumpFrames(tester);
      expect(find.text('放宽后的漫游货架'), findsOneWidget);

      // Switch to Tab 3 (榜单)
      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);
      expect(find.byType(RankingsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile discovery hub renders 3 tabs and embeds rankings without duplicate title',
    (tester) async {
      _enqueueFeaturedResponses(bundle);
      _enqueueRankingsResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const DiscoveryHubPage(mobile: true),
        bundle: bundle,
        mobile: true,
      );
      await _pumpFrames(tester);

      expect(find.widgetWithText(Tab, '精选'), findsOneWidget);
      expect(find.widgetWithText(Tab, '漫游'), findsOneWidget);
      expect(find.widgetWithText(Tab, '榜单'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);

      final rankings = tester.widget<RankingsPage>(find.byType(RankingsPage));
      expect(rankings.mobile, isTrue);
      expect(rankings.embedded, isTrue);
      expect(
        find.text('榜单'),
        findsOneWidget,
      ); // Only the Tab label, no duplicate page title
      expect(
        TickerMode.valuesOf(tester.element(find.byType(RankingsPage))).enabled,
        isTrue,
      );

      // Switching away disables TickerMode on the kept-alive RankingsPage
      await tester.tap(find.widgetWithText(Tab, '精选'));
      await _pumpFrames(tester);
      expect(
        TickerMode.valuesOf(
          tester.element(find.byType(RankingsPage, skipOffstage: false)),
        ).enabled,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueueFeaturedResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/daily-recommendations',
    body: _emptyPage(),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/movies/subscribed-actors/latest',
    body: _emptyPage(),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/hot-actress-releases',
    body: _emptyPage(),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/moment-recommendations',
    body: _emptyPage(),
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/taste-profile',
    body: <String, dynamic>{
      'sample_movie_count': 6,
      'actresses': const <dynamic>[],
      'unsubscribed_actresses': const <dynamic>[],
      'tags': <Map<String, dynamic>>[
        <String, dynamic>{'tag_id': 1, 'name': '剧情', 'matched_movie_count': 5},
      ],
    },
  );
}

void _enqueueRoamResponse(
  TestApiBundle bundle, {
  String scope = 'all',
  bool excludeWatched = true,
  bool preferNewFaces = true,
  required List<Map<String, dynamic>> shelves,
}) {
  bundle.adapter.enqueueJson(
    method: 'POST',
    path: '/discovery/roam',
    body: <String, dynamic>{
      'seed': 100,
      'scope': scope,
      'exclude_watched': excludeWatched,
      'prefer_new_faces': preferNewFaces,
      'shelves': shelves,
    },
  );
}

void _enqueueRankingsResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/ranking-sources',
    body: const <dynamic>[],
  );
}

Map<String, dynamic> _emptyPage() => const <String, dynamic>{
  'items': <dynamic>[],
  'page': 1,
  'page_size': 12,
  'total': 0,
};

Map<String, dynamic> _shelfJson({
  required String key,
  required String type,
  required String title,
  required String subtitle,
  String? anchorType,
  int? anchorId,
  String? anchorLabel,
  required String movieNumber,
}) => <String, dynamic>{
  'shelf_key': key,
  'shelf_type': type,
  'title': title,
  'subtitle': subtitle,
  'anchor_type': anchorType,
  'anchor_id': anchorId,
  'anchor_label': anchorLabel,
  'items': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 1,
      'movie_number': movieNumber,
      'title': '测试影片 $movieNumber',
      'cover_image': null,
      'release_date': '2025-01-01',
      'duration_minutes': 120,
      'heat': 10,
      'is_subscribed': false,
      'can_play': true,
    },
  ],
};
