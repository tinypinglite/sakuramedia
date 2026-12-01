import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/moments/providers/moment_collection_detail_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<MomentCollectionDetailState> loadDetail() {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/moment-collections/7',
      body: const <String, dynamic>{
        'id': 7,
        'name': '周末回看',
        'description': '',
        'point_count': 3,
        'cover_image': null,
        'created_at': '2026-09-10T10:00:00Z',
        'updated_at': '2026-09-10T11:00:00Z',
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/moment-collections/7/points',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          _pointJson(10, 0),
          _pointJson(11, 1),
          _pointJson(12, 2),
        ],
        'page': 1,
        'page_size': 50,
        'total': 3,
      },
    );
    container.listen(momentCollectionDetailProvider(7), (_, _) {});
    return container.read(momentCollectionDetailProvider(7).future);
  }

  test('读取合集元数据和有序的时刻成员', () async {
    final state = await loadDetail();
    expect(state.collection.name, '周末回看');
    expect(state.points.map((point) => point.pointId), <int>[10, 11, 12]);
  });

  test('移出成员走合集接口并更新本地计数', () async {
    await loadDetail();
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/moment-collections/7/points/11',
      statusCode: 204,
    );

    await container
        .read(momentCollectionDetailProvider(7).notifier)
        .removePoint(11);

    final state = container
        .read(momentCollectionDetailProvider(7))
        .requireValue;
    expect(state.points.map((point) => point.pointId), <int>[10, 12]);
    expect(state.collection.pointCount, 2);
    expect(bundle.adapter.hitCount('DELETE', '/moment-collections/7/points/11'), 1);
  });

  test('删除时刻本体走媒体时刻接口并更新本地计数', () async {
    await loadDetail();
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media-points/11',
      statusCode: 204,
    );

    await container
        .read(momentCollectionDetailProvider(7).notifier)
        .deletePoint(11);

    final state = container
        .read(momentCollectionDetailProvider(7))
        .requireValue;
    expect(state.points.map((point) => point.pointId), <int>[10, 12]);
    expect(state.collection.pointCount, 2);
    expect(bundle.adapter.hitCount('DELETE', '/media-points/11'), 1);
  });
}

Map<String, dynamic> _pointJson(int pointId, int position) => <String, dynamic>{
  'point_id': pointId,
  'media_id': pointId + 100,
  'movie_number': 'ABC-$pointId',
  'video_item_id': null,
  'thumbnail_id': pointId + 200,
  'offset_seconds': pointId * 10,
  'image': null,
  'position': position,
};
