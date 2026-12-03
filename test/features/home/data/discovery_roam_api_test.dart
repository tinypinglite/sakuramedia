import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/home/data/discovery_api.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late DiscoveryApi api;

  setUp(() async {
    bundle = await createTestApiBundle();
    api = DiscoveryApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test(
    'roamDiscovery posts exact contract payload and parses response DTO',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: <String, dynamic>{
          'seed': 12345,
          'scope': 'playable',
          'exclude_watched': false,
          'prefer_new_faces': true,
          'shelves': <Map<String, dynamic>>[
            <String, dynamic>{
              'shelf_key': 'tag:18',
              'shelf_type': 'tag_deep_dive',
              'title': '标签漫游 · 剧情',
              'subtitle': '从你常看的标签里挑出冷门好片',
              'anchor_type': 'tag',
              'anchor_id': 18,
              'anchor_label': '剧情',
              'items': <Map<String, dynamic>>[
                _movieJson(id: 101, movieNumber: 'ABC-101', title: '影片 A'),
              ],
            },
          ],
        },
      );

      final response = await api.roamDiscovery(
        scope: RoamScope.playable,
        excludeWatched: false,
        preferNewFaces: true,
        shelfCount: 4,
        itemsPerShelf: 8,
        seed: 99,
        excludeMovieIds: const <int>[1, 2],
        excludeShelfKeys: const <String>['tag:10'],
      );

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/discovery/roam');
      expect(request.body, <String, dynamic>{
        'scope': 'playable',
        'exclude_watched': false,
        'prefer_new_faces': true,
        'shelf_count': 4,
        'items_per_shelf': 8,
        'seed': 99,
        'exclude_movie_ids': <int>[1, 2],
        'exclude_shelf_keys': <String>['tag:10'],
      });

      expect(response.seed, 12345);
      expect(response.scope, RoamScope.playable);
      expect(response.excludeWatched, isFalse);
      expect(response.preferNewFaces, isTrue);
      expect(response.shelves, hasLength(1));

      final shelf = response.shelves.single;
      expect(shelf.shelfKey, 'tag:18');
      expect(shelf.shelfType, 'tag_deep_dive');
      expect(shelf.title, '标签漫游 · 剧情');
      expect(shelf.subtitle, '从你常看的标签里挑出冷门好片');
      expect(shelf.anchorType, 'tag');
      expect(shelf.anchorId, 18);
      expect(shelf.anchorLabel, '剧情');
      expect(shelf.items.single.id, 101);
      expect(shelf.items.single.movieNumber, 'ABC-101');
    },
  );

  test(
    'roamDiscovery omits seed when null and defaults unknown scope to all',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: <String, dynamic>{
          'seed': 7,
          'scope': 'unexpected',
          'exclude_watched': true,
          'prefer_new_faces': true,
          'shelves': const <dynamic>[],
        },
      );

      final response = await api.roamDiscovery();

      final body = bundle.adapter.requests.single.body as Map<String, dynamic>;
      expect(body.containsKey('seed'), isFalse);
      expect(body['scope'], 'all');
      expect(body['exclude_watched'], isTrue);
      expect(body['prefer_new_faces'], isTrue);
      expect(body['shelf_count'], 5);
      expect(body['items_per_shelf'], 12);
      expect(response.scope, RoamScope.all);
    },
  );

  test(
    'refreshRoamShelf posts exact payload and parses single shelf',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam/shelf',
        body: <String, dynamic>{
          'shelf_key': 'series:42',
          'shelf_type': 'series_spotlight',
          'title': '系列专题 · 经典系列',
          'subtitle': '系列补全推荐',
          'anchor_type': 'series',
          'anchor_id': 42,
          'anchor_label': '经典系列',
          'items': <Map<String, dynamic>>[
            _movieJson(id: 205, movieNumber: 'XYZ-205', title: '影片 B'),
          ],
        },
      );

      final shelf = await api.refreshRoamShelf(
        shelfType: 'series_spotlight',
        shelfKey: 'series:42',
        changeAnchor: true,
        scope: RoamScope.all,
        excludeWatched: true,
        preferNewFaces: false,
        itemsPerShelf: 10,
        excludeMovieIds: const <int>[101],
      );

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/discovery/roam/shelf');
      expect(request.body, <String, dynamic>{
        'shelf_type': 'series_spotlight',
        'shelf_key': 'series:42',
        'change_anchor': true,
        'scope': 'all',
        'exclude_watched': true,
        'prefer_new_faces': false,
        'items_per_shelf': 10,
        'exclude_movie_ids': <int>[101],
      });
      expect(shelf.shelfKey, 'series:42');
      expect(shelf.anchorType, 'series');
      expect(shelf.anchorId, 42);
      expect(shelf.items.single.movieNumber, 'XYZ-205');
    },
  );

  test(
    'DailyRecommendationMovieDto parses optional reasonTexts and reasonCodes',
    () {
      final withReasons = DailyRecommendationMovieDto.fromJson(
        <String, dynamic>{
          ..._movieJson(id: 1, movieNumber: 'REC-001', title: '推荐影片'),
          'rank': 1,
          'reason_texts': <dynamic>['高分精选', '  新面孔  ', ''],
          'reason_codes': <dynamic>['high_score', 'new_face'],
        },
      );
      expect(withReasons.rank, 1);
      expect(withReasons.reasonTexts, <String>['高分精选', '新面孔']);
      expect(withReasons.reasonCodes, <String>['high_score', 'new_face']);

      final legacy = DailyRecommendationMovieDto.fromJson(<String, dynamic>{
        ..._movieJson(id: 2, movieNumber: 'REC-002', title: '旧版推荐'),
        'rank': 2,
      });
      expect(legacy.reasonTexts, isEmpty);
      expect(legacy.reasonCodes, isEmpty);
    },
  );
}

Map<String, dynamic> _movieJson({
  required int id,
  required String movieNumber,
  required String title,
}) => <String, dynamic>{
  'id': id,
  'movie_number': movieNumber,
  'title': title,
  'cover_image': null,
  'release_date': '2025-02-01',
  'duration_minutes': 120,
  'heat': 10,
  'is_subscribed': false,
  'can_play': true,
};
