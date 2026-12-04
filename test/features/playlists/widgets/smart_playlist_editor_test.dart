import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_editor.dart';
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
  });

  tearDown(() => bundle.dispose());

  test('SmartPlaylistDraft serializes every multi-select filter dimension', () {
    final draft = SmartPlaylistDraft.fromFilter(
      const SmartPlaylistFilterDto(
        statuses: <String>['subscribed', 'playable'],
        statusMatch: 'and',
        watchStatuses: <String>['unwatched', 'watching'],
        watchMatch: 'or',
        collectionType: 'all',
        numberSource: 'fc2',
        sort: 'heat:asc',
        years: <int>[2024, 2023],
        resolutions: <String>['1080P', '4K'],
        tagIds: <int>[1, 2],
        tagMatch: 'and',
        mediaTagIds: <int>[3, 5],
        mediaTagMatch: 'and',
        actorIds: <int>[7, 8],
        actorMatch: 'and',
        actorAgeMin: 20,
        actorAgeMax: 30,
        heatMin: 100,
        heatMax: 900,
        coverAppealMin: 75,
        coverAppealMax: 95,
        mediaAppealMin: 80,
        mediaAppealMax: 99,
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
      'collection_type': 'all',
      'number_source': 'fc2',
      'sort': 'heat:asc',
      'years': <int>[2023, 2024],
      'resolutions': <String>['4K', '1080P'],
      'tag_ids': <int>[1, 2],
      'tag_match': 'and',
      'media_tag_ids': <int>[3, 5],
      'media_tag_match': 'and',
      'actor_ids': <int>[7, 8],
      'actor_match': 'and',
      'actor_age_min': 20,
      'actor_age_max': 30,
      'cover_appeal_min': 75.0,
      'cover_appeal_max': 95.0,
      'media_appeal_min': 80.0,
      'media_appeal_max': 99.0,
      'heat_min': 100,
      'heat_max': 900,
    });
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
    expect(filter['resolutions'], <String>['4K']);
    expect(filter['collection_type'], 'single');
    expect(filter['actor_ids'], isEmpty);
    expect(filter['tag_ids'], isEmpty);
    expect(filter['sort'], 'release_date:desc');
  });
}
