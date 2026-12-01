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

  test('deleteInvalidMedia removes item immediately before refresh completes', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page([_media(1)]),
    );
    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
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
  });

  test('deleting an invalid PornBox media broadcasts deleted video', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/invalid',
      body: _page([_media(1, videoItemId: 101)]),
    );
    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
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
}

Map<String, dynamic> _page(List<Map<String, dynamic>> items) => <String, dynamic>{
  'items': items,
  'page': 1,
  'page_size': 20,
  'total': items.length,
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
