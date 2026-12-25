import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/pages/clips_overview_page.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/providers/clips_overview_provider.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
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

  testWidgets('loads the first page and collections once', (tester) async {
    _enqueueInitial(bundle);

    await _pumpPage(tester, bundle, mobile: false);

    expect(find.byType(AppAdaptiveCardSliver<MediaClipDto>), findsOneWidget);
    expect(
      find.widgetWithText(CollectionCard, 'Collection 10'),
      findsOneWidget,
    );
    expect(bundle.adapter.hitCount('GET', '/media-clips'), 1);
    expect(bundle.adapter.hitCount('GET', '/clip-collections'), 1);
    final query = bundle.adapter.requests
        .lastWhere((request) => request.path == '/media-clips')
        .uri
        .queryParameters;
    expect(query['sort'], 'created_at:desc');
    expect(query['page_size'], '24');
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop single delete uses dialog and removes the clip', (
    tester,
  ) async {
    await _verifySingleDelete(tester, bundle, mobile: false);
  });

  testWidgets('mobile single delete uses sheet and removes the clip', (
    tester,
  ) async {
    await _verifySingleDelete(tester, bundle, mobile: true);
  });

  testWidgets(
    'desktop collection membership filter updates query, preserves sort, and resets',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: false);

      // 直接在桌面分段条切换到「未加入合集」
      _enqueueClipsPage(bundle, <int>[2]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);

      var queries = _clipQueries(bundle);
      expect(queries.last['in_collection'], 'false');
      expect(queries.last['sort'], 'created_at:desc');

      // 切换到「已加入合集」
      _enqueueClipsPage(bundle, <int>[1]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('已加入合集'),
        ),
      );
      await _pumpFrames(tester);

      queries = _clipQueries(bundle);
      expect(queries.last['in_collection'], 'true');
      expect(queries.last['sort'], 'created_at:desc');

      // 切换排序，应保留当前合集归属筛选、自动关闭浮层，且不包裹「选择」按钮
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ClipsOverviewContent)),
      );
      expect(
        find.descendant(
          of: find.byType(AppGlassPopover),
          matching: find.text(l10n.baseSelect),
        ),
        findsNothing,
      );
      expect(find.text(l10n.baseSelect), findsOneWidget);

      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
      await _pumpFrames(tester);
      _enqueueClipsPage(bundle, <int>[1]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppFilterChoiceSection<String>),
          matching: find.text('最早'),
        ),
      );
      await _pumpFrames(tester);

      expect(find.byType(AppFilterChoiceSection<String>), findsNothing);
      queries = _clipQueries(bundle);
      expect(queries.last['in_collection'], 'true');
      expect(queries.last['sort'], 'created_at:asc');

      // 浮层已自动关闭，直接点击行内「重置」，应清除 in_collection 且保留当前排序
      _enqueueClipsPage(bundle, <int>[1, 2]);
      await tester.tap(find.text('重置'));
      await _pumpFrames(tester);

      queries = _clipQueries(bundle);
      expect(queries.last.containsKey('in_collection'), isFalse);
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

      _enqueueClipsPage(bundle, const <int>[]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppFilterOptionSection<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);

      expect(_clipQueries(bundle).last['in_collection'], 'false');
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('当前筛选条件下暂无切片'), findsOneWidget);
      expect(find.byType(FeatureEmptyGuide), findsNothing);

      _enqueueClipsPage(bundle, <int>[1, 2]);
      await tester.tap(find.byType(AppGlassResetButton));
      await _pumpFrames(tester);

      expect(_clipQueries(bundle).last.containsKey('in_collection'), isFalse);
      expect(find.byType(ClipGridCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile sort drawer updates sort query and preserves filter', (
    tester,
  ) async {
    _enqueueInitial(bundle);
    await _pumpPage(tester, bundle, mobile: true);

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await _pumpFrames(tester);

    expect(find.byType(AppFilterChoiceSection<String>), findsOneWidget);
    _enqueueClipsPage(bundle, <int>[1, 2]);
    await tester.tap(
      find.descendant(
        of: find.byType(AppFilterChoiceSection<String>),
        matching: find.text('最早'),
      ),
    );
    await _pumpFrames(tester);

    expect(find.byType(AppFilterChoiceSection<String>), findsNothing);
    expect(_clipQueries(bundle).last['sort'], 'created_at:asc');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'collection membership mutation refreshes clips only when collection filter is active',
    (tester) async {
      _enqueueInitial(bundle);
      await _pumpPage(tester, bundle, mobile: false);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ClipsOverviewContent)),
      );
      final broadcaster = container.read(clipMutationEventsProvider.notifier);

      // 「全部」模式下收到合集归属变更，仅刷新合集概览，不重拉切片列表
      _enqueueCollections(bundle);
      broadcaster.reportCollectionMembershipChanged(clipId: 1);
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('GET', '/media-clips'), 1);
      expect(bundle.adapter.hitCount('GET', '/clip-collections'), 2);

      // 切到「未加入合集」后再收到合集归属变更，应同步刷新切片列表
      _enqueueClipsPage(bundle, <int>[2]);
      await tester.tap(
        find.descendant(
          of: find.byType(AppGlassSegmentedStrip<CollectionMembershipFilter>),
          matching: find.text('未加入合集'),
        ),
      );
      await _pumpFrames(tester);
      expect(bundle.adapter.hitCount('GET', '/media-clips'), 2);

      _enqueueClipsPage(bundle, const <int>[]);
      _enqueueCollections(bundle);
      broadcaster.reportCollectionMembershipChanged(clipId: 2);
      await _pumpFrames(tester);

      expect(bundle.adapter.hitCount('GET', '/media-clips'), 3);
      expect(_clipQueries(bundle).last['in_collection'], 'false');
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _verifySingleDelete(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
}) async {
  _enqueueInitial(bundle);
  bundle.adapter.enqueueJson(
    method: 'DELETE',
    path: '/media-clips/1',
    statusCode: 204,
  );

  await _pumpPage(tester, bundle, mobile: mobile);

  final l10n = AppLocalizations.of(
    tester.element(find.byType(ClipsOverviewContent)),
  );
  if (mobile) {
    await tester.longPress(find.byType(ClipGridCard).first);
    await _pumpFrames(tester);
    expect(find.byKey(const Key('mobile-clip-actions-sheet')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(ClipActionsPanel),
        matching: find.text(l10n.commonDelete),
      ),
    );
  } else {
    await tester.tap(
      find.byType(ClipGridCard).first,
      buttons: kSecondaryMouseButton,
    );
    await _pumpFrames(tester);
    expect(find.text(l10n.widgetClipActionPlay), findsOneWidget);
    await tester.tap(find.text(l10n.commonDelete));
  }
  await _pumpFrames(tester);
  await tester.tap(
    find.descendant(
      of: mobile
          ? find.byKey(const Key('mobile-clip-delete-drawer'))
          : find.byType(Dialog),
      matching: find.text('删除'),
    ),
  );
  await _pumpFrames(tester);

  expect(bundle.adapter.hitCount('DELETE', '/media-clips/1'), 1);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ClipsOverviewContent)),
  );
  expect(
    container
        .read(clipsOverviewProvider)
        .requireValue
        .paged
        .items
        .map((clip) => clip.clipId),
    <int>[2],
  );
  await tester.pump(const Duration(seconds: 4));
  expect(tester.takeException(), isNull);
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
}) async {
  await pumpWithProviders(
    tester,
    home: ClipsOverviewContent(mobile: mobile),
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
  _enqueueClipsPage(bundle, const <int>[1, 2]);
  _enqueueCollections(bundle);
}

void _enqueueClipsPage(TestApiBundle bundle, List<int> clipIds) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-clips',
    body: <String, dynamic>{
      'items': <Map<String, dynamic>>[
        for (final clipId in clipIds)
          <String, dynamic>{
            'clip_id': clipId,
            'media_id': 100 + clipId,
            'movie_number': 'ABC-${clipId.toString().padLeft(3, '0')}',
            'start_offset_seconds': 0,
            'end_offset_seconds': 10,
            'title': 'Clip $clipId',
            'duration_seconds': 10,
            'file_size_bytes': 0,
            'cover_image': null,
            'stream_url': '/media-clips/$clipId/stream',
            'created_at': null,
          },
      ],
      'page': 1,
      'page_size': 24,
      'total': clipIds.length,
    },
  );
}

void _enqueueCollections(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/clip-collections',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 10,
        'name': 'Collection 10',
        'description': '',
        'clip_count': 0,
        'cover_image': null,
        'created_at': null,
        'updated_at': null,
      },
    ],
  );
}

List<Map<String, String>> _clipQueries(TestApiBundle bundle) => bundle
    .adapter
    .requests
    .where((request) => request.path == '/media-clips')
    .map((request) => request.uri.queryParameters)
    .toList();
