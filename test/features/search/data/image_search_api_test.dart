import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/search/data/image_search_api.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ImageSearchApi imageSearchApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    imageSearchApi = ImageSearchApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test(
    'createSession sends multipart payload with media type and parses page',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/image-search/sessions',
        body: <String, dynamic>{
          'session_id': 'session-1',
          'status': 'ready',
          'page_size': 20,
          'next_cursor': 'cursor-1',
          'expires_at': '2026-03-08T10:10:00Z',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'thumbnail_id': 123,
              'media_id': 456,
              'movie_id': 789,
              'movie_number': 'ABC-001',
              'offset_seconds': 120,
              'score': 0.91,
              'image': <String, dynamic>{'id': 10, 'origin': 'large.webp'},
            },
          ],
        },
      );

      final session = await imageSearchApi.createSession(
        fileBytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
        fileName: 'query.png',
        mimeType: 'image/png',
      );

      expect(session.sessionId, 'session-1');
      expect(session.nextCursor, 'cursor-1');
      expect(session.items.single.movieNumber, 'ABC-001');

      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/image-search/sessions');
      final formData = request.body as FormData;
      final fields = Map<String, String>.fromEntries(formData.fields);
      expect(fields['page_size'], '20');
      expect(formData.files.single.key, 'file');
      expect(formData.files.single.value.filename, 'query.png');
      expect(formData.files.single.value.contentType?.mimeType, 'image/png');
    },
  );

  test('createSession deduplicates include and exclude movie ids', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/sessions',
      body: _emptySessionBody(),
    );

    await imageSearchApi.createSession(
      fileBytes: Uint8List.fromList(const <int>[1, 2, 3]),
      fileName: 'query.webp',
      movieIds: const <int>[10, 20, 20],
      excludeMovieIds: const <int>[30, 40, 30],
    );

    final formData = bundle.adapter.requests.single.body as FormData;
    final fields = Map<String, String>.fromEntries(formData.fields);
    expect(fields['movie_ids'], '10,20');
    expect(fields['exclude_movie_ids'], '30,40');
  });

  test('createTextSession routes to the selected target endpoint', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/plot-text-sessions',
      body: _plotSessionBody(plotImageId: 321),
    );

    final session = await imageSearchApi.createTextSession(
      text: '长发 海边',
      target: ImageSearchTarget.plot,
    );

    expect(session.items.single.plotImageId, 321);
    final formData = bundle.adapter.requests.single.body as FormData;
    final fields = Map<String, String>.fromEntries(formData.fields);
    expect(fields['text'], '长发 海边');
    expect(
      bundle.adapter.requests.single.path,
      '/image-search/plot-text-sessions',
    );
  });

  test(
    'plot image sessions use dedicated paths, cursor query, and parse plot image ids',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'POST',
          path: '/image-search/plot-sessions',
          body: _plotSessionBody(nextCursor: 'plot-cursor-1', plotImageId: 321),
        )
        ..enqueueJson(
          method: 'GET',
          path: '/image-search/plot-sessions/plot-session-1/results',
          body: _plotSessionBody(plotImageId: 322),
        );

      final firstPage = await imageSearchApi.createSession(
        fileBytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
        fileName: 'query.png',
        target: ImageSearchTarget.plot,
      );
      final nextPage = await imageSearchApi.getNextResults(
        sessionId: firstPage.sessionId,
        cursor: firstPage.nextCursor!,
        target: ImageSearchTarget.plot,
      );

      expect(firstPage.items.single.plotImageId, 321);
      expect(nextPage.items.single.plotImageId, 322);
      expect(bundle.adapter.requests.map((r) => r.path), <String>[
        '/image-search/plot-sessions',
        '/image-search/plot-sessions/plot-session-1/results',
      ]);
      expect(
        bundle.adapter.requests.last.uri.queryParameters['cursor'],
        'plot-cursor-1',
      );
    },
  );

  test(
    'cover image sessions use dedicated paths, text search, and parse movie cover results',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'POST',
          path: '/image-search/cover-sessions',
          body: _coverSessionBody(nextCursor: 'cover-cursor-1', movieId: 789),
        )
        ..enqueueJson(
          method: 'GET',
          path: '/image-search/cover-sessions/cover-session-1/results',
          body: _coverSessionBody(movieId: 790),
        )
        ..enqueueJson(
          method: 'POST',
          path: '/image-search/cover-text-sessions',
          body: _coverSessionBody(movieId: 791),
        );

      final firstPage = await imageSearchApi.createSession(
        fileBytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
        fileName: 'query.png',
        target: ImageSearchTarget.cover,
      );
      final nextPage = await imageSearchApi.getNextResults(
        sessionId: firstPage.sessionId,
        cursor: firstPage.nextCursor!,
        target: ImageSearchTarget.cover,
      );
      final textPage = await imageSearchApi.createTextSession(
        text: '白色连衣裙',
        target: ImageSearchTarget.cover,
      );

      expect(firstPage.items.single.movieId, 789);
      expect(firstPage.items.single.thumbnailId, 0);
      expect(firstPage.items.single.plotImageId, isNull);
      expect(
        firstPage.items.single.defaultFileName,
        'image_search_ABC-001_789.webp',
      );
      expect(nextPage.items.single.movieId, 790);
      expect(textPage.items.single.movieId, 791);
      expect(bundle.adapter.requests.map((r) => r.path), <String>[
        '/image-search/cover-sessions',
        '/image-search/cover-sessions/cover-session-1/results',
        '/image-search/cover-text-sessions',
      ]);
      expect(
        bundle.adapter.requests[1].uri.queryParameters['cursor'],
        'cover-cursor-1',
      );
    },
  );

  test(
    'createSession normalizes empty and whitespace next_cursor to null',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'POST',
          path: '/image-search/sessions',
          body: _emptySessionBody(nextCursor: ''),
        )
        ..enqueueJson(
          method: 'POST',
          path: '/image-search/sessions',
          body: _emptySessionBody(nextCursor: '   '),
        );

      final emptyCursorSession = await imageSearchApi.createSession(
        fileBytes: Uint8List.fromList(const <int>[1, 2]),
        fileName: 'query-empty.png',
      );
      final blankCursorSession = await imageSearchApi.createSession(
        fileBytes: Uint8List.fromList(const <int>[3, 4]),
        fileName: 'query-blank.png',
      );

      expect(emptyCursorSession.nextCursor, isNull);
      expect(blankCursorSession.nextCursor, isNull);
    },
  );
}

Map<String, dynamic> _emptySessionBody({String? nextCursor}) =>
    <String, dynamic>{
      'session_id': 'session-1',
      'status': 'ready',
      'page_size': 20,
      'next_cursor': nextCursor,
      'expires_at': '2026-03-08T10:10:00Z',
      'items': const <Map<String, dynamic>>[],
    };

Map<String, dynamic> _plotSessionBody({
  String? nextCursor,
  required int plotImageId,
}) {
  return <String, dynamic>{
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
        'image': <String, dynamic>{'id': 10, 'origin': 'large.webp'},
      },
    ],
  };
}

Map<String, dynamic> _coverSessionBody({
  String? nextCursor,
  required int movieId,
}) {
  return <String, dynamic>{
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
        'image': <String, dynamic>{'id': 10, 'origin': 'cover.webp'},
      },
    ],
  };
}
