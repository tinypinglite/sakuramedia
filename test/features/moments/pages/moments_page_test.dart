import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/pages/moments_page.dart';
import 'package:sakuramedia/features/moments/providers/moment_collections_overview_provider.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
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
    'desktop collection membership filter updates query, preserves sort, and resets',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: false);

      expect(
        _pointQueries(bundle).single.containsKey('in_collection'),
        isFalse,
      );

      // 直接在桌面分段条切换到「未加入合集」
      _enqueuePointsPage(bundle, <int>[2]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);

      var queries = _pointQueries(bundle);
      expect(queries.last['in_collection'], 'false');
      expect(queries.last['kind'], 'jav');
      expect(queries.last['sort'], 'created_at:desc');

      // 切换到「已加入合集」
      _enqueuePointsPage(bundle, <int>[1]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('已加入合集'),
        ),
      );
      await _pumpFrames(tester);

      queries = _pointQueries(bundle);
      expect(queries.last['in_collection'], 'true');
      expect(queries.last['sort'], 'created_at:desc');

      // 切换排序，应保留当前合集归属筛选、自动关闭浮层，且不包裹「多选」按钮
      final l10n = AppLocalizations.of(
        tester.element(find.byType(MomentsContent)),
      );
      expect(
        find.descendant(
          of: find.byType(AppGlassPopover),
          matching: find.text(l10n.momentSelectAction),
        ),
        findsNothing,
      );
      expect(find.text(l10n.momentSelectAction), findsOneWidget);

      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
      await _pumpFrames(tester);
      _enqueuePointsPage(bundle, <int>[1]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppFilterChoiceSection<MomentSortOrder>),
          matching: find.text('最早'),
        ),
      );
      await _pumpFrames(tester);

      expect(
        find.byType(AppFilterChoiceSection<MomentSortOrder>),
        findsNothing,
      );
      queries = _pointQueries(bundle);
      expect(queries.last['in_collection'], 'true');
      expect(queries.last['sort'], 'created_at:asc');

      // 浮层已自动关闭，直接点击行内「重置」，应清除 in_collection 且保留当前排序
      _enqueuePointsPage(bundle, <int>[1, 2]);
      await tester.tap(find.text('重置'));
      await _pumpFrames(tester);

      queries = _pointQueries(bundle);
      expect(queries.last.containsKey('in_collection'), isFalse);
      expect(queries.last['kind'], 'jav');
      expect(queries.last['sort'], 'created_at:asc');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile collection filter drawer updates query, shows filtered empty state, and resets',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: true);

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await _pumpFrames(tester);

      _enqueuePointsPage(bundle, const <int>[]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppFilterOptionSection<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);

      expect(_pointQueries(bundle).last['in_collection'], 'false');
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('当前筛选条件下暂无时刻'), findsOneWidget);
      expect(find.byType(FeatureEmptyGuide), findsNothing);

      _enqueuePointsPage(bundle, <int>[1, 2]);
      await tester.tap(find.byType(AppGlassResetButton));
      await _pumpFrames(tester);

      expect(_pointQueries(bundle).last.containsKey('in_collection'), isFalse);
      expect(find.byType(MomentCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'collection membership mutation refreshes moments only when collection filter is active',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: false);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MomentsContent)),
      );
      final broadcaster = container.read(
        momentCollectionMutationEventsProvider.notifier,
      );

      // 「全部」模式下收到合集归属变更，仅刷新合集概览，不重拉时刻列表
      _enqueueCollections(bundle);
      broadcaster.reportChanged(10);
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('GET', '/media-points'), 1);
      expect(bundle.adapter.hitCount('GET', '/moment-collections'), 2);

      // 切到「未加入合集」后再收到合集归属变更，应同步刷新时刻列表
      _enqueuePointsPage(bundle, <int>[2]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);
      expect(bundle.adapter.hitCount('GET', '/media-points'), 2);

      _enqueuePointsPage(bundle, const <int>[]);
      _enqueueCollections(bundle);
      broadcaster.reportChanged(10);
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('GET', '/media-points'), 3);
      expect(_pointQueries(bundle).last['in_collection'], 'false');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile filter drawer reset preserves newly chosen sort order and ignores sort-only highlight',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: true);

      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
      await _pumpFrames(tester);

      _enqueuePointsPage(bundle, <int>[1, 2]);
      final oldestOption = find.descendant(
        of: find.byType(AppFilterChoiceSection<MomentSortOrder>),
        matching: find.text('最早'),
      );
      await tester.tap(oldestOption);
      await _pumpFrames(tester);

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await _pumpFrames(tester);
      expect(
        find.byType(AppFilterOptionSection<MomentSortOrder>),
        findsNothing,
      );

      _enqueuePointsPage(bundle, <int>[2]);
      final uncollectedOption = find.descendant(
        of: find.byType(AppFilterOptionSection<CollectionMembershipFilter>),
        matching: find.text('未加入合集'),
      );
      await tester.ensureVisible(uncollectedOption);
      await tester.pumpAndSettle();
      await tester.tap(uncollectedOption);
      await _pumpFrames(tester);

      _enqueuePointsPage(bundle, <int>[1, 2]);
      await tester.tap(find.byType(AppGlassResetButton));
      await _pumpFrames(tester);

      final lastQuery = _pointQueries(bundle).last;
      expect(lastQuery.containsKey('in_collection'), isFalse);
      expect(lastQuery['sort'], 'created_at:asc');

      await tester.tapAt(const Offset(10, 10));
      await _pumpFrames(tester);

      final filterButton = tester.widget<AppGlassFilterIconButton>(
        find.byType(AppGlassFilterIconButton),
      );
      expect(filterButton.isActive, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile sort drawer updates sort query and closes', (
    tester,
  ) async {
    _enqueueInitial(bundle);
    await _pumpPage(tester, bundle, mobile: true);

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await _pumpFrames(tester);

    expect(
      find.byType(AppFilterChoiceSection<MomentSortOrder>),
      findsOneWidget,
    );
    _enqueuePointsPage(bundle, <int>[1, 2]);
    await tester.tap(
      find.descendant(
        of: find.byType(AppFilterChoiceSection<MomentSortOrder>),
        matching: find.text('最早'),
      ),
    );
    await _pumpFrames(tester);

    expect(find.byType(AppFilterChoiceSection<MomentSortOrder>), findsNothing);
    expect(_pointQueries(bundle).last['sort'], 'created_at:asc');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mobile long-press opens action drawer and enters selection mode',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: true);

      final l10n = AppLocalizations.of(
        tester.element(find.byType(MomentsContent)),
      );
      await tester.longPress(find.byType(MomentCard).first);
      await _pumpFrames(tester);

      expect(find.text(l10n.widgetMomentActionPlay), findsOneWidget);
      expect(find.text(l10n.widgetMomentActionAddToCollection), findsOneWidget);
      expect(find.text(l10n.baseSelect), findsOneWidget);
      expect(find.text(l10n.commonDelete), findsOneWidget);

      await tester.tap(find.text(l10n.baseSelect));
      await _pumpFrames(tester);

      expect(find.text(l10n.momentSelectedCount(1)), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop right-click opens moment context menu', (tester) async {
    _enqueueInitial(bundle);
    await _pumpPage(tester, bundle, mobile: false);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(MomentsContent)),
    );
    await tester.tap(
      find.byType(MomentCard).first,
      buttons: kSecondaryMouseButton,
    );
    await _pumpFrames(tester);

    expect(find.text(l10n.widgetMomentActionPlay), findsOneWidget);
    expect(find.text(l10n.widgetMomentActionMovie), findsOneWidget);
    expect(find.text(l10n.widgetMomentActionAddToCollection), findsOneWidget);
    expect(find.text(l10n.widgetMomentActionDelete), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
}) async {
  await pumpWithProviders(
    tester,
    home: MomentsContent(mobile: mobile),
    bundle: bundle,
    mobile: mobile,
  );
  await _pumpFrames(tester);
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _enqueueInitial(TestApiBundle bundle) {
  _enqueuePointsPage(bundle, const <int>[1, 2]);
  _enqueueCollections(bundle);
}

void _enqueuePointsPage(TestApiBundle bundle, List<int> pointIds) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-points',
    body: <String, dynamic>{
      'items': <Map<String, dynamic>>[
        for (final pointId in pointIds)
          <String, dynamic>{
            'point_id': pointId,
            'media_id': 100 + pointId,
            'movie_number': 'ABC-${pointId.toString().padLeft(3, '0')}',
            'video_item_id': null,
            'thumbnail_id': 200 + pointId,
            'offset_seconds': pointId * 15,
            'image': null,
            'created_at': null,
          },
      ],
      'page': 1,
      'page_size': 20,
      'total': pointIds.length,
    },
  );
}

void _enqueueCollections(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/moment-collections',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 10,
        'name': 'Moment Collection 10',
        'description': '',
        'point_count': 0,
        'cover_image': null,
        'created_at': null,
        'updated_at': null,
      },
    ],
  );
}

List<Map<String, String>> _pointQueries(TestApiBundle bundle) => bundle
    .adapter
    .requests
    .where((request) => request.path == '/media-points')
    .map((request) => request.uri.queryParameters)
    .toList();
