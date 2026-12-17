import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/pages/discovery_overview_page.dart';
import 'package:sakuramedia/features/movies/pages/rankings_page.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_progress_bar.dart';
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
    'desktop discovery hub renders 3 tabs, orders featured sections, and shows minimal roam grid + rankings',
    (tester) async {
      _enqueueFeaturedResponses(bundle);
      _enqueueRoamResponse(
        bundle,
        hasMore: false,
        items: <Map<String, dynamic>>[
          _roamMovieJson(id: 1, movieNumber: 'ROAM-001'),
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
      expect(find.text('避开已看过'), findsNothing);
      expect(find.text('优先新面孔'), findsNothing);
      expect(find.byIcon(Icons.shuffle_rounded), findsNothing);
      expect(find.text('ROAM-001'), findsOneWidget);

      // Switching to playable with empty response shows empty state and shortcut back to all
      _enqueueRoamResponse(
        bundle,
        scope: 'playable',
        hasMore: false,
        items: const <Map<String, dynamic>>[],
      );
      await tester.tap(find.text('仅可播放'));
      await _pumpFrames(tester);

      expect(find.text('暂无可漫游的影片'), findsOneWidget);
      expect(find.text('当前没有可播放的影片，切换到全部影片逛逛吧'), findsOneWidget);

      _enqueueRoamResponse(
        bundle,
        scope: 'all',
        hasMore: false,
        items: <Map<String, dynamic>>[
          _roamMovieJson(id: 2, movieNumber: 'ROAM-002'),
        ],
      );
      await tester.tap(find.text('全部影片').last);
      await _pumpFrames(tester);
      expect(find.text('ROAM-002'), findsOneWidget);

      // Switch to Tab 3 (榜单)
      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);
      expect(find.byType(RankingsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile discovery hub renders 3 tabs and disables TickerMode on offscreen rankings',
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
      expect(find.byIcon(Icons.search_rounded), findsNothing);

      final pageRect = tester.getRect(find.byType(DiscoveryHubPage));
      final firstTabRect = tester.getRect(find.widgetWithText(Tab, '精选'));
      final lastTabRect = tester.getRect(find.widgetWithText(Tab, '榜单'));
      final tabsCenterX = (firstTabRect.left + lastTabRect.right) / 2;
      expect(tabsCenterX, moreOrLessEquals(pageRect.center.dx, epsilon: 1));

      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);

      final rankings = tester.widget<RankingsPage>(find.byType(RankingsPage));
      expect(rankings.mobile, isTrue);
      expect(rankings.embedded, isTrue);
      expect(find.text('榜单'), findsOneWidget);
      expect(
        TickerMode.valuesOf(tester.element(find.byType(RankingsPage))).enabled,
        isTrue,
      );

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

  testWidgets('roam grid appends more items when scrolled to the bottom', (
    tester,
  ) async {
    _enqueueFeaturedResponses(bundle);
    _enqueueRoamResponse(
      bundle,
      hasMore: true,
      items: <Map<String, dynamic>>[
        for (var i = 1; i <= 24; i++)
          _roamMovieJson(
            id: i,
            movieNumber: 'INIT-${i.toString().padLeft(3, '0')}',
          ),
      ],
    );
    _enqueueRoamResponse(
      bundle,
      hasMore: false,
      items: <Map<String, dynamic>>[
        _roamMovieJson(id: 25, movieNumber: 'MORE-025'),
      ],
    );

    await pumpWithProviders(
      tester,
      home: const DiscoveryHubPage(mobile: false),
      bundle: bundle,
      mobile: false,
    );
    await _pumpFrames(tester);

    await tester.tap(find.widgetWithText(Tab, '漫游'));
    await _pumpFrames(tester);
    expect(find.text('INIT-001'), findsOneWidget);
    expect(bundle.adapter.hitCount('POST', '/discovery/roam'), 1);

    final scrollFinder = find.byType(CustomScrollView).last;
    await tester.drag(scrollFinder, const Offset(0, -2400));
    await _pumpFrames(tester);
    await tester.drag(scrollFinder, const Offset(0, -2400));
    await _pumpFrames(tester);

    expect(bundle.adapter.hitCount('POST', '/discovery/roam'), 2);
    expect(find.text('MORE-025'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desktop discovery rankings tab renders watch progress on movie cards',
    (tester) async {
      _enqueueFeaturedResponses(bundle);
      _enqueueRoamResponse(
        bundle,
        hasMore: false,
        items: const <Map<String, dynamic>>[],
      );
      _enqueueRankingListResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const DiscoveryHubPage(mobile: false),
        bundle: bundle,
        mobile: false,
      );
      await _pumpFrames(tester);

      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);

      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('RANK-001'), findsOneWidget);
      expect(find.text('RANK-002'), findsOneWidget);

      final cardOne = find.widgetWithText(MovieSummaryCard, 'RANK-001');
      final cardTwo = find.widgetWithText(MovieSummaryCard, 'RANK-002');
      expect(
        find.descendant(
          of: cardOne,
          matching: find.byType(AppCoverProgressBar),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cardTwo,
          matching: find.byType(AppCoverProgressBar),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.descendant(
            of: cardTwo,
            matching: find.byType(MovieStatusPill),
          ),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(cardOne));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: cardOne,
          matching: find.byType(AppCoverProgressBar),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile discovery rankings tab renders watch progress on movie cards',
    (tester) async {
      _enqueueFeaturedResponses(bundle);
      _enqueueRankingListResponses(bundle);

      await pumpWithProviders(
        tester,
        home: const DiscoveryHubPage(mobile: true),
        bundle: bundle,
        mobile: true,
      );
      await _pumpFrames(tester);

      await tester.tap(find.widgetWithText(Tab, '榜单'));
      await _pumpFrames(tester);

      expect(find.text('#1'), findsOneWidget);

      final cardOne = find.widgetWithText(MovieSummaryCard, 'RANK-001');
      final cardTwo = find.widgetWithText(MovieSummaryCard, 'RANK-002');
      expect(
        find.descendant(
          of: cardOne,
          matching: find.byType(AppCoverProgressBar),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.descendant(
            of: cardTwo,
            matching: find.byType(MovieStatusPill),
          ),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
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
  required bool hasMore,
  required List<Map<String, dynamic>> items,
}) {
  bundle.adapter.enqueueJson(
    method: 'POST',
    path: '/discovery/roam',
    body: <String, dynamic>{
      'seed': 100,
      'scope': scope,
      'has_more': hasMore,
      'items': items,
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

void _enqueueRankingListResponses(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/ranking-sources',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{'source_key': 'javdb', 'name': 'JavDB'},
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/ranking-sources/javdb/boards',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'source_key': 'javdb',
        'board_key': 'censored',
        'name': '有码',
        'supported_periods': <String>['daily'],
        'default_period': 'daily',
      },
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/ranking-sources/javdb/boards/censored/items',
    body: <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'rank': 1,
          'id': 1,
          'movie_number': 'RANK-001',
          'title': '榜单观看中影片',
          'cover_image': null,
          'release_date': '2025-01-01',
          'duration_minutes': 120,
          'heat': 100,
          'is_subscribed': false,
          'can_play': true,
          'watch_progress': <String, dynamic>{
            'media_id': 11,
            'position_seconds': 1800,
            'duration_seconds': 3600,
            'last_watched_at': '2026-12-01T10:00:00Z',
            'finished': false,
          },
        },
        <String, dynamic>{
          'rank': 2,
          'id': 2,
          'movie_number': 'RANK-002',
          'title': '榜单已看完影片',
          'cover_image': null,
          'release_date': '2025-01-02',
          'duration_minutes': 90,
          'heat': 80,
          'is_subscribed': false,
          'can_play': true,
          'watch_progress': <String, dynamic>{
            'media_id': 12,
            'position_seconds': 3600,
            'duration_seconds': 3600,
            'last_watched_at': '2026-12-02T10:00:00Z',
            'finished': true,
          },
        },
      ],
      'page': 1,
      'page_size': 24,
      'total': 2,
    },
  );
}

Map<String, dynamic> _emptyPage() => const <String, dynamic>{
  'items': <dynamic>[],
  'page': 1,
  'page_size': 12,
  'total': 0,
};

Map<String, dynamic> _roamMovieJson({
  required int id,
  required String movieNumber,
}) => <String, dynamic>{
  'id': id,
  'movie_number': movieNumber,
  'title': '测试影片 $movieNumber',
  'cover_image': null,
  'release_date': '2025-01-01',
  'duration_minutes': 120,
  'heat': 10,
  'is_subscribed': false,
  'can_play': true,
  'source_type': 'era_gems',
};
