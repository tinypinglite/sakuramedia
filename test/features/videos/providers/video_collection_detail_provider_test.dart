import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/videos/providers/video_collection_detail_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  Future<VideoCollectionDetailState> loadDetail() {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3',
      body: const <String, dynamic>{
        'id': 3,
        'name': '连播合集',
        'description': '',
        'item_count': 2,
        'created_at': '2026-01-02T03:04:05',
        'updated_at': '2026-01-02T03:04:05',
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: _itemsBody(),
    );
    container.listen(videoCollectionDetailProvider(3), (_, __) {});
    return container.read(videoCollectionDetailProvider(3).future);
  }

  test('默认手动顺序不带 sort，applySort 在字段排序与手动顺序间切换', () async {
    final initial = await loadDetail();
    expect(initial.sort, VideoCollectionSort.manual);
    expect(initial.sort.apiValue, isNull);
    final firstItemsReq = bundle.adapter.requests.firstWhere(
      (r) => r.path == '/video-collections/3/videos',
    );
    expect(firstItemsReq.uri.queryParameters.containsKey('sort'), isFalse);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: _itemsBody(),
    );
    await container
        .read(videoCollectionDetailProvider(3).notifier)
        .applySort(field: VideoSortField.duration, direction: SortDirection.desc);

    final sorted = container.read(videoCollectionDetailProvider(3)).requireValue;
    expect(sorted.sort.field, VideoSortField.duration);
    expect(sorted.sort.apiValue, 'duration:desc');
    expect(bundle.adapter.requests.last.uri.queryParameters['sort'], 'duration:desc');

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: _itemsBody(),
    );
    await container
        .read(videoCollectionDetailProvider(3).notifier)
        .applySort(field: null);

    final manual = container.read(videoCollectionDetailProvider(3)).requireValue;
    expect(manual.sort.field, isNull);
    expect(manual.sort.apiValue, isNull);
    expect(
      bundle.adapter.requests.last.uri.queryParameters.containsKey('sort'),
      isFalse,
    );
  });

  test('播放页移出/删除事件原位同步详情，加入和其它合集事件不误删', () async {
    await loadDetail();
    final events = container.read(videoMutationEventsProvider.notifier);

    events.reportCollectionMembershipChanged(videoId: 1, collectionId: 3);
    await container.pump();
    expect(
      container.read(videoCollectionDetailProvider(3)).requireValue.items,
      hasLength(2),
    );

    events.reportCollectionMembershipChanged(
      videoId: 1,
      collectionId: 4,
      removedFromCollection: true,
    );
    await container.pump();
    expect(
      container.read(videoCollectionDetailProvider(3)).requireValue.items,
      hasLength(2),
    );

    events.reportCollectionMembershipChanged(
      videoId: 1,
      collectionId: 3,
      removedFromCollection: true,
    );
    await container.pump();
    expect(
      container
          .read(videoCollectionDetailProvider(3))
          .requireValue
          .items
          .single
          .video
          .id,
      2,
    );

    events.reportDeleted(2);
    await container.pump();
    expect(
      container.read(videoCollectionDetailProvider(3)).requireValue.items,
      isEmpty,
    );
    expect(bundle.adapter.requests, hasLength(2));
  });

  test('首屏失败后 refresh 重试成功，再切换排序仍能正常发请求', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3',
      statusCode: 500,
    );
    final provider = videoCollectionDetailProvider(3);
    container.listen(provider, (_, _) {});
    await expectLater(container.read(provider.future), throwsA(anything));

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3',
      body: const <String, dynamic>{
        'id': 3,
        'name': '连播合集',
        'description': '',
        'item_count': 2,
        'created_at': '2026-01-02T03:04:05',
        'updated_at': '2026-01-02T03:04:05',
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: _itemsBody(),
    );
    await container.read(provider.notifier).refresh();
    await container.read(provider.future);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: _itemsBody(),
    );
    await container
        .read(provider.notifier)
        .applySort(field: VideoSortField.duration, direction: SortDirection.desc);

    final sorted = container.read(provider).requireValue;
    expect(sorted.sort.apiValue, 'duration:desc');
    expect(sorted.filterUpdate.isIdle, isTrue);
    expect(
      bundle.adapter.requests.last.uri.queryParameters['sort'],
      'duration:desc',
    );
  });
}

Map<String, dynamic> _itemsBody() => const <String, dynamic>{
  'page': 1,
  'page_size': 100,
  'total': 2,
  'items': <dynamic>[
    <String, dynamic>{
      'position': 0,
      'video': <String, dynamic>{
        'id': 1,
        'title': '第一段',
        'media_count': 1,
        'can_play': true,
        'created_at': '2026-01-02T03:04:05',
        'updated_at': '2026-01-02T03:04:05',
      },
    },
    <String, dynamic>{
      'position': 1,
      'video': <String, dynamic>{
        'id': 2,
        'title': '第二段',
        'media_count': 1,
        'can_play': true,
        'created_at': '2026-01-02T03:04:05',
        'updated_at': '2026-01-02T03:04:05',
      },
    },
  ],
};
