import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scope = 'desktop:image-search:test';
  late TestApiBundle bundle;
  late ProviderContainer container;
  late ImageSearch notifier;

  ImageSearchState readState() => container.read(imageSearchProvider(scope));

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(overrides: bundle.riverpodOverrides());
    container.listen(
      imageSearchProvider(scope),
      (_, __) {},
      fireImmediately: true,
    );
    notifier = container.read(imageSearchProvider(scope).notifier);
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test(
    'image and text sources search dedicated endpoints and switch cleanly',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/image-search/sessions',
        body: _sessionBody(nextCursor: 'cursor-1', thumbnailId: 123),
      );
      _setSource(notifier);
      await notifier.search();
      expect(readState().items.single.thumbnailId, 123);
      expect(readState().nextCursor, 'cursor-1');

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/image-search/text-sessions',
        body: _sessionBody(thumbnailId: 124),
      );
      notifier.initialize(
        ImageSearchCurrentMovieScope.all,
        initialInputKind: ImageSearchInputKind.text,
      );
      expect(readState().hasSource, isFalse);

      notifier.setTextSource('白色连衣裙');
      await notifier.search();
      expect(readState().inputKind, ImageSearchInputKind.text);
      expect(readState().items.single.thumbnailId, 124);
      final formData = bundle.adapter.requests.last.body as FormData;
      expect(Map<String, String>.fromEntries(formData.fields)['text'], '白色连衣裙');

      notifier.selectInputKind(ImageSearchInputKind.image);
      expect(readState().textQuery, isNull);
      expect(readState().hasSource, isFalse);
    },
  );

  test('plot target uses dedicated paths for search and pagination', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/plot-sessions',
      body: _plotSessionBody(nextCursor: 'plot-cursor-1', plotImageId: 101),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/image-search/plot-sessions/plot-session-1/results',
      body: _plotSessionBody(plotImageId: 102),
    );

    _setSource(notifier);
    await notifier.search(
      filter: const ImageSearchFilterState(
        searchTarget: ImageSearchTarget.plot,
      ),
    );
    notifier.updateFilter(const ImageSearchFilterState());
    await notifier.loadMore();

    expect(bundle.adapter.requests.map((r) => r.path), <String>[
      '/image-search/plot-sessions',
      '/image-search/plot-sessions/plot-session-1/results',
    ]);
    expect(readState().items.map((item) => item.plotImageId), <int?>[101, 102]);
  });

  test('cover target uses dedicated paths for search and pagination', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/cover-sessions',
      body: _coverSessionBody(nextCursor: 'cover-cursor-1', movieId: 501),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/image-search/cover-sessions/cover-session-1/results',
      body: _coverSessionBody(movieId: 502),
    );

    _setSource(notifier);
    await notifier.search(
      filter: const ImageSearchFilterState(
        searchTarget: ImageSearchTarget.cover,
      ),
    );
    notifier.updateFilter(const ImageSearchFilterState());
    await notifier.loadMore();

    expect(bundle.adapter.requests.map((r) => r.path), <String>[
      '/image-search/cover-sessions',
      '/image-search/cover-sessions/cover-session-1/results',
    ]);
    expect(readState().items.map((item) => item.movieId), <int>[501, 502]);
  });

  test(
    'ensureSubscribedActorsLoaded keeps retryable error then loads all genders',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors',
        statusCode: 500,
        body: const <String, dynamic>{},
      );
      await notifier.ensureSubscribedActorsLoaded();
      expect(readState().subscribedActorsErrorMessage, '加载已订阅女优失败');

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors',
        body: const <String, dynamic>{
          'items': [
            <String, dynamic>{
              'id': 1,
              'name': '三上悠亚',
              'alias_name': '三上悠亚',
              'profile_image': null,
              'is_subscribed': true,
            },
          ],
          'page': 1,
          'page_size': 200,
          'total': 1,
        },
      );
      await notifier.ensureSubscribedActorsLoaded();
      expect(readState().subscribedActors.single.id, 1);
      expect(
        bundle.adapter.requests.last.uri.queryParameters,
        allOf([
          containsPair('subscription_status', 'subscribed'),
          containsPair('gender', 'all'),
          containsPair('page_size', '200'),
        ]),
      );
    },
  );

  test('search errors clear session and map index rebuild conflict', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/sessions',
      statusCode: 500,
      body: const <String, dynamic>{},
    );
    _setSource(notifier);
    await notifier.search();
    expect(readState().sessionId, isNull);
    expect(readState().errorMessage, '以图搜图失败，请稍后重试');

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/sessions',
      statusCode: 409,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'image_search_index_rebuild_required',
          'message': 'Image search index must be rebuilt',
        },
      },
    );
    await notifier.search();
    expect(readState().errorMessage, '嵌入空间已变更，请先重建图搜索索引');
    expect(readState().sessionId, isNull);
  });

  test('loadMore stops on repeated next cursor', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/sessions',
      body: _sessionBody(nextCursor: 'cursor-1'),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/image-search/sessions/session-1/results',
      body: _sessionBody(nextCursor: 'cursor-1'),
    );

    _setSource(notifier);
    await notifier.search();
    await notifier.loadMore();
    await notifier.loadMore();

    expect(
      bundle.adapter.hitCount(
        'GET',
        '/image-search/sessions/session-1/results',
      ),
      1,
    );
    expect(readState().nextCursor, isNull);
    expect(readState().hasMore, isFalse);
  });

  test(
    'loadMore failure preserves existing results and cursor for retry',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/image-search/sessions',
        body: _sessionBody(nextCursor: 'cursor-1', thumbnailId: 1),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/image-search/sessions/session-1/results',
        statusCode: 500,
        body: const <String, dynamic>{},
      );

      _setSource(notifier);
      await notifier.search();
      await notifier.loadMore();

      expect(readState().items.map((item) => item.thumbnailId), <int>[1]);
      expect(readState().nextCursor, 'cursor-1');
      expect(readState().isLoadingMore, isFalse);
      expect(readState().errorMessage, '加载更多失败，请稍后重试');
    },
  );

  test(
    'actor filter resolves movie ids and filters current movie results',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors/7/movie-ids',
        body: const <int>[22, 11, 22],
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/image-search/sessions',
        body: <String, dynamic>{
          ..._sessionBody(),
          'items': <Map<String, dynamic>>[
            _itemBody(thumbnailId: 1, movieNumber: 'ABC-001'),
            _itemBody(thumbnailId: 2, movieNumber: 'ABC-002'),
          ],
        },
      );
      const actor = ActorListItemDto(
        id: 7,
        name: '女优',
        aliasName: '',
        profileImage: null,
        isSubscribed: true,
      );

      _setSource(notifier);
      await notifier.search(
        filter: const ImageSearchFilterState(
          currentMovieScope: ImageSearchCurrentMovieScope.onlyCurrent,
          actorFilterMode: ImageSearchActorFilterMode.includeSelected,
          selectedActors: <ActorListItemDto>[actor],
        ),
        currentMovieNumber: ' ABC-001 ',
      );

      expect(readState().errorMessage, isNull);
      expect(readState().items.map((item) => item.thumbnailId), <int>[1]);
      expect(bundle.adapter.requests.map((r) => r.path), <String>[
        '/actors/7/movie-ids',
        '/image-search/sessions',
      ]);
    },
  );

  test('replacing source discards a delayed search response', () async {
    final started = Completer<void>();
    final response = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/image-search/sessions',
      responder: (_, __) {
        started.complete();
        return response.future;
      },
    );
    _setSource(notifier);
    final searchFuture = notifier.search();
    await started.future;

    notifier.setSource(
      fileBytes: Uint8List.fromList(const <int>[9, 8, 7]),
      fileName: 'replacement.png',
      mimeType: 'image/png',
    );
    response.complete(
      ResponseBody.fromString(
        jsonEncode(_sessionBody(thumbnailId: 999)),
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      ),
    );
    await searchFuture;

    expect(readState().fileName, 'replacement.png');
    expect(readState().items, isEmpty);
    expect(readState().sessionId, isNull);
    expect(readState().isSearching, isFalse);
  });
}

void _setSource(ImageSearch notifier) {
  notifier.setSource(
    fileBytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
    fileName: 'query.png',
    mimeType: 'image/png',
  );
}

Map<String, dynamic> _sessionBody({String? nextCursor, int? thumbnailId}) =>
    <String, dynamic>{
      'session_id': 'session-1',
      'status': 'ready',
      'page_size': 20,
      'next_cursor': nextCursor,
      'expires_at': '2026-03-08T10:10:00Z',
      'items': <Map<String, dynamic>>[
        if (thumbnailId != null) _itemBody(thumbnailId: thumbnailId),
      ],
    };

Map<String, dynamic> _itemBody({
  required int thumbnailId,
  String movieNumber = 'ABC-001',
}) => <String, dynamic>{
  'thumbnail_id': thumbnailId,
  'media_id': 456,
  'movie_id': 789,
  'movie_number': movieNumber,
  'offset_seconds': 120,
  'score': 0.91,
  'image': <String, dynamic>{'id': 10, 'origin': '/thumb-$thumbnailId.webp'},
};

Map<String, dynamic> _plotSessionBody({
  String? nextCursor,
  required int plotImageId,
}) => <String, dynamic>{
  'session_id': 'plot-session-1',
  'status': 'ready',
  'page_size': 20,
  'next_cursor': nextCursor,
  'expires_at': '2026-03-08T10:10:00Z',
  'items': <Map<String, dynamic>>[
    <String, dynamic>{
      'plot_image_id': plotImageId,
      'movie_id': 789,
      'movie_number': 'ABC-001',
      'score': 0.91,
      'image': <String, dynamic>{'id': 10, 'origin': '/plot-$plotImageId.webp'},
    },
  ],
};

Map<String, dynamic> _coverSessionBody({
  String? nextCursor,
  required int movieId,
}) => <String, dynamic>{
  'session_id': 'cover-session-1',
  'status': 'ready',
  'page_size': 20,
  'next_cursor': nextCursor,
  'expires_at': '2026-03-08T10:10:00Z',
  'items': <Map<String, dynamic>>[
    <String, dynamic>{
      'movie_id': movieId,
      'movie_number': 'ABC-001',
      'score': 0.91,
      'image': <String, dynamic>{'id': 10, 'origin': '/cover-$movieId.webp'},
    },
  ],
};
