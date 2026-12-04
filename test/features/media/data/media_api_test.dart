import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late MediaApi mediaApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    mediaApi = MediaApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  for (final video in [false, true]) {
    test(
      'orphan point keeps its ${video ? 'video' : 'JAV'} classification',
      () async {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/media-points',
          body: <String, dynamic>{
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'point_id': 20,
                'media_id': null,
                'thumbnail_id': null,
                'movie_number': video ? null : 'ABC-001',
                'video_item_id': video ? 7 : null,
                'offset_seconds': 90,
                'image': <String, dynamic>{'id': 5, 'origin': '/saved.webp'},
              },
            ],
            'page': 1,
            'page_size': 20,
            'total': 1,
          },
        );

        final point = (await mediaApi.getGlobalMediaPoints(
          kind: video ? 'video' : 'jav',
        )).items.single;

        expect(point.mediaId, 0);
        expect(point.thumbnailId, 0);
        expect(point.isVideo, video);
        expect(point.image?.origin, '/saved.webp');

        bundle.adapter.enqueueJson(
          method: 'DELETE',
          path: '/media-points/20',
          statusCode: 204,
        );
        await mediaApi.deleteMediaPoint(pointId: point.pointId);
        expect(bundle.adapter.hitCount('DELETE', '/media-points/20'), 1);
      },
    );
  }

  test(
    'getGlobalMediaPoints trims keyword and passes optional filters',
    () async {
      for (var i = 0; i < 3; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/media-points',
          body: _emptyPage(),
        );
      }

      await mediaApi.getGlobalMediaPoints(
        page: 1,
        pageSize: 24,
        kind: 'all',
        keyword: '  日落  ',
        excludeCollectionId: 7,
        inCollection: true,
      );
      await mediaApi.getGlobalMediaPoints(inCollection: false);
      await mediaApi.getGlobalMediaPoints(keyword: '   ');

      expect(bundle.adapter.requests[0].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '24',
        'sort': 'created_at:desc',
        'kind': 'all',
        'keyword': '日落',
        'exclude_collection_id': '7',
        'in_collection': 'true',
      });
      expect(bundle.adapter.requests[1].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
        'sort': 'created_at:desc',
        'in_collection': 'false',
      });
      expect(bundle.adapter.requests[2].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
        'sort': 'created_at:desc',
      });
    },
  );

  test(
    'getMediaList trims search, joins actor_ids CSV, and omits unset filters',
    () async {
      for (var i = 0; i < 2; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/media',
          body: _emptyPage(),
        );
      }

      await mediaApi.getMediaList(
        page: 2,
        pageSize: 30,
        kind: 'jav',
        libraryId: 5,
        actorIds: const <int>[12, 34],
        search: '  mixed.case  ',
        thumbnailGenerationState: 'terminal',
        sort: 'heat:desc',
      );
      await mediaApi.getMediaList();

      expect(
        bundle.adapter.requests.first.uri.queryParameters,
        <String, String>{
          'page': '2',
          'page_size': '30',
          'kind': 'jav',
          'library_id': '5',
          'actor_ids': '12,34',
          'search': 'mixed.case',
          'thumbnail_generation_state': 'terminal',
          'sort': 'heat:desc',
        },
      );
      expect(bundle.adapter.requests.last.uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
      });
    },
  );

  test(
    'resetMediaThumbnails defaults force to false and passes force when true',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'POST',
          path: '/media/thumbnails/reset',
          body: <String, dynamic>{'reset_count': 2},
        )
        ..enqueueJson(
          method: 'POST',
          path: '/media/thumbnails/reset',
          body: <String, dynamic>{'reset_count': 1},
        );

      final defaultCount = await mediaApi.resetMediaThumbnails(
        mediaIds: const <int>[12, 34],
      );
      final forcedCount = await mediaApi.resetMediaThumbnails(
        mediaIds: const <int>[12],
        force: true,
      );

      expect(defaultCount, 2);
      expect(forcedCount, 1);
      expect(bundle.adapter.requests.first.body, <String, dynamic>{
        'media_ids': <int>[12, 34],
        'force': false,
      });
      expect(bundle.adapter.requests.last.body, <String, dynamic>{
        'media_ids': <int>[12],
        'force': true,
      });
    },
  );
}

Map<String, dynamic> _emptyPage() => <String, dynamic>{
  'items': const <Map<String, dynamic>>[],
  'page': 1,
  'page_size': 20,
  'total': 0,
};
