import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/providers/invalid_media_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';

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

  test(
    'deleteInvalidMedia removes item immediately before refresh completes',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/invalid',
        body: _page([_media(1)]),
      );
      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/media/1',
        statusCode: 204,
      );
      final pendingRefresh = Completer<ResponseBody>();
      final refreshStarted = Completer<void>();
      bundle.adapter.enqueueResponder(
        method: 'GET',
        path: '/media/invalid',
        responder: (_, __) {
          refreshStarted.complete();
          return pendingRefresh.future;
        },
      );

      await container.read(invalidMediaProvider.future);
      final deletion = container
          .read(invalidMediaProvider.notifier)
          .deleteInvalidMedia(mediaId: 1);
      await refreshStarted.future;

      final state = container.read(invalidMediaProvider).requireValue;
      expect(container.read(invalidMediaProvider).isLoading, isFalse);
      expect(state.paged.items, isEmpty);
      expect(state.paged.total, 0);
      expect(state.deletingMediaId, isNull);
      pendingRefresh.complete(
        ResponseBody.fromString(
          jsonEncode(_page(const [])),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      await deletion;
      expect(bundle.adapter.hitCount('DELETE', '/media/1'), 1);
    },
  );

  test('deleting an invalid PornBox media broadcasts deleted video', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page([_media(1, videoItemId: 101)]),
    );
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media/1',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page(const []),
    );

    final events = <VideoMutationChange>[];
    container.listen(videoMutationEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) events.add(change);
    });

    await container.read(invalidMediaProvider.future);
    await container
        .read(invalidMediaProvider.notifier)
        .deleteInvalidMedia(mediaId: 1);

    expect(events.single.kind, VideoMutationKind.deleted);
    expect(events.single.videoId, 101);
  });

  test('loadMore deduplicates items by id across pages', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page([_media(1)], total: 2),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page([_media(1), _media(2)], page: 2, total: 2),
    );

    await container.read(invalidMediaProvider.future);
    await container.read(invalidMediaProvider.notifier).loadMore();

    final paged = container.read(invalidMediaProvider).requireValue.paged;
    expect(paged.items.map((item) => item.id), [1, 2]);
    expect(paged.hasMore, isFalse);
  });

  test(
    'loadAllPages uses page_size=100 when faster and loads all items',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/invalid',
        body: _page(
          [for (var id = 1; id <= 20; id++) _media(id)],
          page: 1,
          pageSize: 20,
          total: 250,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/invalid',
        body: _page(
          [for (var id = 1; id <= 100; id++) _media(id)],
          page: 1,
          pageSize: 100,
          total: 250,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/invalid',
        body: _page(
          [for (var id = 101; id <= 200; id++) _media(id)],
          page: 2,
          pageSize: 100,
          total: 250,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media/invalid',
        body: _page(
          [for (var id = 201; id <= 250; id++) _media(id)],
          page: 3,
          pageSize: 100,
          total: 250,
        ),
      );

      await container.read(invalidMediaProvider.future);
      final result = await container
          .read(invalidMediaProvider.notifier)
          .loadAllPages();

      expect(result.loadedCount, 250);
      final paged = container.read(invalidMediaProvider).requireValue.paged;
      expect(paged.items, hasLength(250));
      expect(paged.hasMore, isFalse);
      expect(paged.currentPage, 15);
      expect(
        bundle.adapter.requests
            .skip(1)
            .map((r) => r.uri.queryParameters['page_size']),
        ['100', '100', '100'],
      );
    },
  );
}

Map<String, dynamic> _page(
  List<Map<String, dynamic>> items, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) => <String, dynamic>{
  'items': items,
  'page': page,
  'page_size': pageSize,
  'total': total ?? items.length,
};

Map<String, dynamic> _media(int id, {int? videoItemId}) => <String, dynamic>{
  'id': id,
  'movie_number': videoItemId == null ? 'ABC-$id' : null,
  'video_item_id': videoItemId,
  'movie_title': 'Movie $id',
  'cover_image': null,
  'thin_cover_image': null,
  'file_name': 'ABC-$id.mp4',
  'library_id': 1,
  'library_name': 'Main Library',
  'file_size_bytes': 1024,
  'updated_at': '2026-05-13T12:00:00Z',
};
