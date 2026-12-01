import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/duplicate_media_provider.dart';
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

  ({Completer<void> started, Completer<ResponseBody> response}) enqueueBlockedRefresh() {
    final started = Completer<void>();
    final response = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/media/duplicates',
      responder: (_, __) {
        started.complete();
        return response.future;
      },
    );
    return (started: started, response: response);
  }

  test('deleting an item shrinks its group and removes non-duplicate group', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/duplicates',
      body: _duplicatePage(groups: [_duplicateGroup(1, [1, 2, 3])]),
    );
    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/2', statusCode: 204);

    final provider = duplicateMediaProvider(MediaListItemKind.jav);
    await container.read(provider.future);
    final notifier = container.read(provider.notifier);

    final shrinkRefresh = enqueueBlockedRefresh();
    final shrink = notifier.deleteDuplicateMedia(mediaId: 2);
    await shrinkRefresh.started.future;
    var state = container.read(provider).requireValue;
    expect(container.read(provider).isLoading, isFalse);
    expect(state.items.single.mediaCount, 2);
    expect(state.items.single.mediaItems.map((item) => item.id), [1, 3]);
    shrinkRefresh.response.complete(
      _responseBody(_duplicatePage(groups: [_duplicateGroup(1, [1, 3])])),
    );
    await shrink;

    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
    final removeRefresh = enqueueBlockedRefresh();
    final remove = notifier.deleteDuplicateMedia(mediaId: 1);
    await removeRefresh.started.future;
    state = container.read(provider).requireValue;
    expect(state.items, isEmpty);
    expect(state.total, 0);
    removeRefresh.response.complete(_responseBody(_duplicatePage(groups: const [])));
    await remove;
    expect(bundle.adapter.hitCount('DELETE', '/media/2'), 1);
    expect(bundle.adapter.hitCount('DELETE', '/media/1'), 1);
  });

  test('deleting a PornBox duplicate broadcasts deleted video', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/duplicates',
      body: _duplicatePage(groups: [_videoDuplicateGroup([11, 22], [101, 202])]),
    );
    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/11', statusCode: 204);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/duplicates',
      body: _duplicatePage(groups: const []),
    );

    final events = <VideoMutationChange>[];
    container.listen(videoMutationEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) events.add(change);
    });

    final provider = duplicateMediaProvider(MediaListItemKind.video);
    await container.read(provider.future);
    await container.read(provider.notifier).deleteDuplicateMedia(mediaId: 11);

    expect(events.single.kind, VideoMutationKind.deleted);
    expect(events.single.videoId, 101);
  });
}

ResponseBody _responseBody(Map<String, dynamic> body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: const {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

Map<String, dynamic> _duplicatePage({required List<Map<String, dynamic>> groups}) =>
    <String, dynamic>{
      'items': groups,
      'page': 1,
      'page_size': 20,
      'total': groups.length,
    };

Map<String, dynamic> _duplicateGroup(int groupId, List<int> mediaIds) =>
    <String, dynamic>{
      'kind': 'jav',
      'media_count': mediaIds.length,
      'media_items': [for (final id in mediaIds) _mediaItem(id, groupId)],
    };

Map<String, dynamic> _videoDuplicateGroup(List<int> mediaIds, List<int> videoItemIds) =>
    <String, dynamic>{
      'kind': 'video',
      'media_count': mediaIds.length,
      'media_items': [
        for (var i = 0; i < mediaIds.length; i++)
          <String, dynamic>{
            ..._mediaItem(mediaIds[i], 1),
            'kind': 'video',
            'movie_number': null,
            'video_item_id': videoItemIds[i],
          },
      ],
    };

Map<String, dynamic> _mediaItem(int id, int groupId) => <String, dynamic>{
  'id': id,
  'kind': 'jav',
  'movie_number': 'DUP-$groupId',
  'video_item_id': null,
  'title': 'Duplicate $id',
  'cover_image': null,
  'thin_cover_image': null,
  'library_id': 1,
  'library_name': 'Main',
  'file_name': 'duplicate-$id.mp4',
  'file_size_bytes': 100,
  'duration_seconds': 60,
  'resolution': '1920x1080',
  'valid': true,
  'thumbnail_generation_state': 'succeeded',
  'thumbnail_last_error_code': null,
  'heat': 100,
  'created_at': '2026-03-12T10:00:00Z',
  'updated_at': '2026-03-12T10:00:00Z',
};
