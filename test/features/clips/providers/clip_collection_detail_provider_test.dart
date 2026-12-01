import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collection_detail_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, __) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<ClipCollectionDetailState> loadDetail({int clipCount = 3}) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/clip-collections/7',
      body: _collectionJson(clipCount: clipCount),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/clip-collections/7/clips',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          _itemJson(10, 0),
          _itemJson(11, 1),
          _itemJson(12, 2),
        ],
        'page': 1,
        'page_size': 50,
        'total': 3,
      },
    );
    container.listen(clipCollectionDetailProvider(7), (_, __) {});
    return container.read(clipCollectionDetailProvider(7).future);
  }

  test('loads collection meta and clips, and refresh reloads them', () async {
    final state = await loadDetail();
    expect(state.collection.name, '精选合集');
    expect(state.clips.map((clip) => clip.clipId), <int>[10, 11, 12]);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/clip-collections/7',
      body: _collectionJson(clipCount: 1),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/clip-collections/7/clips',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[_itemJson(20, 0)],
        'page': 1,
        'page_size': 50,
        'total': 1,
      },
    );
    await container.read(clipCollectionDetailProvider(7).notifier).refresh();
    final refreshed = container.read(clipCollectionDetailProvider(7)).requireValue;
    expect(refreshed.clips.map((c) => c.clipId), <int>[20]);
    expect(refreshed.collection.clipCount, 1);
  });

  test('removeClip and deleteClip hit their respective endpoints and update count', () async {
    await loadDetail();
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/clip-collections/7/clips/11',
      statusCode: 204,
    );
    expect(
      await container.read(clipCollectionDetailProvider(7).notifier).removeClip(11),
      isNull,
    );
    var state = container.read(clipCollectionDetailProvider(7)).requireValue;
    expect(state.clips.map((clip) => clip.clipId), <int>[10, 12]);
    expect(state.collection.clipCount, 2);

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media-clips/12',
      statusCode: 204,
    );
    await container.read(clipCollectionDetailProvider(7).notifier).deleteClip(12);
    state = container.read(clipCollectionDetailProvider(7)).requireValue;
    expect(state.clips.map((clip) => clip.clipId), <int>[10]);
    expect(state.collection.clipCount, 1);
    expect(bundle.adapter.hitCount('DELETE', '/media-clips/12'), 1);
  });

  test('applyCollectionMeta updates name while preserving local count', () async {
    await loadDetail(clipCount: 3);

    container
        .read(clipCollectionDetailProvider(7).notifier)
        .applyCollectionMeta(
          ClipCollectionDto.fromJson(
            _collectionJson(clipCount: 999)..['name'] = '改名后',
          ),
        );

    final state = container.read(clipCollectionDetailProvider(7)).requireValue;
    expect(state.collection.name, '改名后');
    expect(state.collection.clipCount, 3);
  });
}

Map<String, dynamic> _collectionJson({int clipCount = 3}) => <String, dynamic>{
  'id': 7,
  'name': '精选合集',
  'description': '',
  'clip_count': clipCount,
  'cover_image': null,
  'created_at': '2026-06-13T10:00:00Z',
  'updated_at': '2026-06-13T11:00:00Z',
};

Map<String, dynamic> _itemJson(int clipId, int position) => <String, dynamic>{
  'clip_id': clipId,
  'media_id': 1,
  'movie_number': 'ABC-001',
  'start_offset_seconds': 0,
  'end_offset_seconds': 10,
  'title': '片段$clipId',
  'duration_seconds': 10,
  'file_size_bytes': 1024,
  'cover_image': null,
  'stream_url': '/media-clips/$clipId/stream',
  'created_at': '2026-06-13T10:00:00Z',
  'position': position,
};
