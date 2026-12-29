import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_editor.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/tags',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies/makers',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies/series',
      body: const <dynamic>[],
    );
  });

  tearDown(() => bundle.dispose());

  test('SmartPlaylistDraft serializes every multi-select filter dimension', () {
    final draft = SmartPlaylistDraft.fromFilter(
      const SmartPlaylistFilterDto(
        statuses: <String>['subscribed', 'playable'],
        statusMatch: 'and',
        watchStatuses: <String>['unwatched', 'watching'],
        watchMatch: 'or',
        subtitleStatus: 'has_subtitle',
        collectionType: 'all',
        numberSource: 'fc2',
        sort: 'heat:asc',
        years: <int>[2024, 2023],
        addedRecentDays: 30,
        resolutions: <String>['1080P', '4K'],
        tagIds: <int>[1, 2],
        tagMatch: 'and',
        excludeTagIds: <int>[2, 9],
        mediaTagIds: <int>[3, 5],
        mediaTagMatch: 'and',
        actorIds: <int>[7, 8],
        actorMatch: 'and',
        actorCounts: <String>['2', '4+'],
        actorSubscription: 'subscribed',
        makerNames: <String>['S1', 'MOODYZ'],
        seriesIds: <int>[11, 12],
        actorAgeMin: 20,
        actorAgeMax: 30,
        heatMin: 100,
        heatMax: 900,
      ),
    );

    final json = draft.toFilterJson(
      tagIds: const <int>[1, 2],
      tagMatch: TagMatchMode.and,
    );

    expect(json, <String, dynamic>{
      'statuses': <String>['subscribed', 'playable'],
      'status_match': 'and',
      'watch_statuses': <String>['unwatched', 'watching'],
      'watch_match': 'or',
      'subtitle_status': 'has_subtitle',
      'collection_type': 'all',
      'number_source': 'fc2',
      'sort': 'heat:asc',
      'years': <int>[2023, 2024],
      'added_recent_days': 30,
      'resolutions': <String>['4K', '1080P'],
      'tag_ids': <int>[1, 2],
      'tag_match': 'and',
      'exclude_tag_ids': <int>[9],
      'media_tag_ids': <int>[3, 5],
      'media_tag_match': 'and',
      'actor_ids': <int>[7, 8],
      'actor_match': 'and',
      'actor_counts': <String>['2', '4+'],
      'actor_subscription': 'subscribed',
      'maker_names': <String>['S1', 'MOODYZ'],
      'series_ids': <int>[11, 12],
      'actor_age_min': 20,
      'actor_age_max': 30,
      'heat_min': 100,
      'heat_max': 900,
    });
  });

  test('SmartPlaylistDraft keeps releaseRecentDays exclusive from years', () {
    final draft = SmartPlaylistDraft.fromFilter(
      const SmartPlaylistFilterDto(years: <int>[2024], releaseRecentDays: 90),
    );

    final json = draft.toFilterJson(
      tagIds: const <int>[],
      tagMatch: TagMatchMode.or,
    );

    expect(json['release_recent_days'], 90);
    expect(json['years'], isEmpty);
  });

  test('resolutions are dropped when playable status is not selected', () {
    const draft = SmartPlaylistDraft(
      statuses: <MovieStatusFilter>{MovieStatusFilter.subscribed},
      resolutions: <PlaylistResolutionFilter>{PlaylistResolutionFilter.k4k},
    );

    final json = draft.toFilterJson(
      tagIds: const <int>[],
      tagMatch: TagMatchMode.or,
    );

    expect(json['resolutions'], isEmpty);
  });

  test('smartPlaylistFilterSummary formats new filter dimensions', () {
    final summary = smartPlaylistFilterSummary(
      const SmartPlaylistFilterDto(
        releaseRecentDays: 30,
        addedRecentDays: 7,
        excludeTagIds: <int>[5, 6],
        actorCounts: <String>['1', '2'],
        actorSubscription: 'unsubscribed',
        makerNames: <String>['S1'],
        seriesIds: <int>[9],
      ),
      AppLocalizationsZh(),
    );

    expect(summary, contains('近 30 天发行'));
    expect(summary, contains('近 7 天入库'));
    expect(summary, contains('排除 2 个标签'));
    expect(summary, contains('1人 · 2人'));
    expect(summary, contains('未订阅女优'));
    expect(summary, contains('S1'));
    expect(summary, contains('系列 1 个'));
  });

  testWidgets('creates a smart playlist with multi-select filters', (
    tester,
  ) async {
    bundle.adapter.setFallbackJson(
      method: 'POST',
      path: '/playlists',
      statusCode: 201,
      body: const <String, dynamic>{
        'id': 21,
        'name': '高分未看',
        'kind': 'smart',
        'description': '',
        'is_system': false,
        'is_mutable': true,
        'is_deletable': true,
        'is_smart': true,
        'smart_filter': <String, dynamic>{
          'statuses': <String>['playable'],
          'watch_statuses': <String>['unwatched'],
          'resolutions': <String>['4K'],
          'actor_ids': <int>[],
          'actor_match': 'or',
        },
        'movie_count': 3,
        'created_at': '2026-03-12T10:10:00Z',
        'updated_at': '2026-03-12T10:10:00Z',
      },
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            key: const Key('open-smart-playlist-editor'),
            onPressed: () => showSmartPlaylistEditor(context),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open-smart-playlist-editor')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smart-playlist-editor-form')), findsOneWidget);

    await tester.enterText(find.widgetWithText(AppTextField, '片单名称'), '高分未看');
    for (final key in const <String>[
      'smart-playlist-status-playable',
      'smart-playlist-resolution-k4k',
      'smart-playlist-watch-status-unwatched',
      'smart-playlist-subtitle-status-hasSubtitle',
    ]) {
      final finder = find.byKey(Key(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();

    final request = bundle.adapter.requests.lastWhere(
      (item) => item.method == 'POST' && item.path == '/playlists',
    );
    expect(request.body['name'], '高分未看');
    expect(request.body['kind'], 'smart');
    final filter = request.body['filter'] as Map<String, dynamic>;
    expect(filter['statuses'], <String>['playable']);
    expect(filter['watch_statuses'], <String>['unwatched']);
    expect(filter['subtitle_status'], 'has_subtitle');
    expect(filter['resolutions'], <String>['4K']);
    expect(filter['collection_type'], 'single');
    expect(filter['actor_ids'], isEmpty);
    expect(filter['actor_counts'], isEmpty);
    expect(filter['actor_subscription'], 'all');
    expect(filter['tag_ids'], isEmpty);
    expect(filter['exclude_tag_ids'], isEmpty);
    expect(filter['maker_names'], isEmpty);
    expect(filter['series_ids'], isEmpty);
    expect(filter['sort'], 'release_date:desc');
  });

  testWidgets(
    'selects actor counts, subscription, exclude tags, makers, series, and rolling windows',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/tags',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'tag_id': 1, 'name': '巨乳', 'movie_count': 12},
          <String, dynamic>{'tag_id': 2, 'name': 'NTR', 'movie_count': 4},
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movies/makers',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'name': 'S1', 'movie_count': 30},
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movies/series',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'series_id': 7, 'name': '温泉系列', 'movie_count': 8},
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'POST',
        path: '/playlists',
        statusCode: 201,
        body: const <String, dynamic>{
          'id': 33,
          'name': '双飞避雷近新片',
          'kind': 'smart',
          'description': '',
          'is_system': false,
          'is_mutable': true,
          'is_deletable': true,
          'is_smart': true,
          'smart_filter': <String, dynamic>{},
          'movie_count': 1,
          'created_at': '2026-12-16T10:10:00Z',
          'updated_at': '2026-12-16T10:10:00Z',
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-smart-playlist-editor'),
              onPressed: () => showSmartPlaylistEditor(context),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-smart-playlist-editor')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(AppTextField, '片单名称'),
        '双飞避雷近新片',
      );

      Future<void> tapKey(String key) async {
        final finder = find.byKey(Key(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      // 女优订阅状态 + 出演人数
      await tapKey('smart-playlist-actor-subscription-unsubscribed');
      await tapKey('smart-playlist-actor-count-two');
      await tapKey('smart-playlist-actor-count-three');

      // 发行滚动窗口与年份互斥 + 入库时间
      await tapKey('smart-playlist-year-2024');
      await tapKey('smart-playlist-release-recent-30');
      await tapKey('smart-playlist-added-recent-7');

      // 排除标签弹窗
      final excludeTagBtn = find.text('添加排除标签');
      await tester.ensureVisible(excludeTagBtn);
      await tester.pumpAndSettle();
      await tester.tap(excludeTagBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('NTR').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加已选 (1)'));
      await tester.pumpAndSettle();

      // 厂商弹窗
      final makerBtn = find.text('添加厂商');
      await tester.ensureVisible(makerBtn);
      await tester.pumpAndSettle();
      await tester.tap(makerBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('S1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加已选 (1)'));
      await tester.pumpAndSettle();

      // 系列弹窗
      final seriesBtn = find.text('添加系列');
      await tester.ensureVisible(seriesBtn);
      await tester.pumpAndSettle();
      await tester.tap(seriesBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('温泉系列').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加已选 (1)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();

      final request = bundle.adapter.requests.lastWhere(
        (item) => item.method == 'POST' && item.path == '/playlists',
      );
      final filter = request.body['filter'] as Map<String, dynamic>;
      expect(filter['actor_subscription'], 'unsubscribed');
      expect(filter['actor_counts'], <String>['2', '3']);
      expect(filter['years'], isEmpty);
      expect(filter['release_recent_days'], 30);
      expect(filter['added_recent_days'], 7);
      expect(filter['exclude_tag_ids'], <int>[2]);
      expect(filter['maker_names'], <String>['S1']);
      expect(filter['series_ids'], <int>[7]);
    },
  );

  testWidgets(
    'hydrates saved series names and exclude tag names when editing',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/tags',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'tag_id': 2, 'name': 'NTR', 'movie_count': 4},
        ],
      );
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/movies/series',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'series_id': 7, 'name': '温泉系列', 'movie_count': 8},
        ],
      );

      const existing = PlaylistDto(
        id: 40,
        name: '已保存片单',
        kind: PlaylistKind.smart,
        description: '',
        isSystem: false,
        isMutable: true,
        isDeletable: true,
        isSmart: true,
        smartFilter: SmartPlaylistFilterDto(
          excludeTagIds: <int>[2],
          makerNames: <String>['S1'],
          seriesIds: <int>[7],
        ),
        movieCount: 2,
        createdAt: null,
        updatedAt: null,
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-smart-playlist-editor'),
              onPressed: () =>
                  showSmartPlaylistEditor(context, playlist: existing),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-smart-playlist-editor')));
      await tester.pumpAndSettle();

      expect(find.text('NTR'), findsWidgets);
      expect(find.text('S1'), findsOneWidget);
      expect(find.text('温泉系列'), findsOneWidget);
    },
  );
}
