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
    'roamDiscovery posts exact flat feed payload and parses response DTO',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: <String, dynamic>{
          'seed': 12345,
          'scope': 'playable',
          'has_more': true,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              ..._movieJson(id: 101, movieNumber: 'ABC-101', title: '影片 A'),
              'source_type': 'dusty_library',
            },
          ],
        },
      );

      final response = await api.roamDiscovery(
        scope: RoamScope.playable,
        limit: 18,
        seed: 99,
        excludeMovieIds: const <int>[1, 2],
      );

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/discovery/roam');
      expect(request.body, <String, dynamic>{
        'scope': 'playable',
        'limit': 18,
        'seed': 99,
        'exclude_movie_ids': <int>[1, 2],
      });

      expect(response.seed, 12345);
      expect(response.scope, RoamScope.playable);
      expect(response.hasMore, isTrue);
      expect(response.items, hasLength(1));

      final movie = response.items.single;
      expect(movie.id, 101);
      expect(movie.movieNumber, 'ABC-101');
    },
  );

  test(
    'roamDiscovery omits seed when null and defaults unknown scope to all',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: const <String, dynamic>{
          'seed': 7,
          'scope': 'unexpected',
          'has_more': false,
          'items': <dynamic>[],
        },
      );

      final response = await api.roamDiscovery();

      final body = bundle.adapter.requests.single.body as Map<String, dynamic>;
      expect(body.containsKey('seed'), isFalse);
      expect(body['scope'], 'all');
      expect(body['limit'], 24);
      expect(body['exclude_movie_ids'], isEmpty);
      expect(response.scope, RoamScope.all);
      expect(response.hasMore, isFalse);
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
