import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        statsFeaturesEnabledProvider.overrideWithValue(true),
      ],
      retry: (_, __) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test(
    'loads first page with default filter and applies filter query',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(items: [_javItemJson(id: 1)], total: 1),
      );
      final initial = await container.read(mediaBrowseProvider.future);
      expect(initial.paged.items.single.id, 1);
      expect(initial.filter.hasActiveFilters, isFalse);
      expect(
        bundle.adapter.requests.single.uri.queryParameters.containsKey('sort'),
        isFalse,
      );

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(items: const [], total: 0),
      );
      await container
          .read(mediaBrowseProvider.notifier)
          .applyFilterState(
            const MediaBrowseFilterState().copyWith(
              kind: MediaListItemKind.jav,
              libraryId: 8,
              search: '  abc  ',
              sortField: MediaBrowseSortField.heat,
              sortDirection: SortDirection.desc,
            ),
          );

      final state = container.read(mediaBrowseProvider).requireValue;
      expect(state.filter.kind, MediaListItemKind.jav);
      expect(
        bundle.adapter.requests.last.uri.queryParameters,
        allOf([
          containsPair('kind', 'jav'),
          containsPair('library_id', '8'),
          containsPair('search', 'abc'),
          containsPair('sort', 'heat:desc'),
        ]),
      );
    },
  );

  test(
    'deleteMediaFile removes item before silent refresh completes',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(
          items: [_javItemJson(id: 1), _javItemJson(id: 2)],
          total: 2,
        ),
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
        path: '/media',
        responder: (_, __) {
          refreshStarted.complete();
          return pendingRefresh.future;
        },
      );

      await container.read(mediaBrowseProvider.future);
      final item = container
          .read(mediaBrowseProvider)
          .requireValue
          .paged
          .items
          .first;
      final deletion = container
          .read(mediaBrowseProvider.notifier)
          .deleteMediaFile(item);
      await refreshStarted.future;

      final asyncState = container.read(mediaBrowseProvider);
      expect(asyncState.isLoading, isFalse);
      expect(asyncState.requireValue.paged.items.map((item) => item.id), [2]);
      expect(asyncState.requireValue.paged.total, 1);
      pendingRefresh.complete(
        ResponseBody.fromString(
          jsonEncode(_mediaPage(items: [_javItemJson(id: 2)], total: 1)),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      await deletion;
    },
  );

  test('loadMore deduplicates items by id across pages', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media',
      body: _mediaPage(items: [_javItemJson(id: 1)], total: 2),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media',
      body: _mediaPage(
        items: [_javItemJson(id: 1), _javItemJson(id: 2)],
        page: 2,
        total: 2,
      ),
    );

    await container.read(mediaBrowseProvider.future);
    await container.read(mediaBrowseProvider.notifier).loadMore();

    final paged = container.read(mediaBrowseProvider).requireValue.paged;
    expect(paged.items.map((item) => item.id), [1, 2]);
    expect(paged.hasMore, isFalse);
  });

  test(
    'loadAllPages uses page_size=90 when faster and loads all items',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(
          items: [for (var id = 1; id <= 30; id++) _javItemJson(id: id)],
          page: 1,
          pageSize: 30,
          total: 200,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(
          items: [for (var id = 1; id <= 90; id++) _javItemJson(id: id)],
          page: 1,
          pageSize: 90,
          total: 200,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(
          items: [for (var id = 91; id <= 180; id++) _javItemJson(id: id)],
          page: 2,
          pageSize: 90,
          total: 200,
        ),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media',
        body: _mediaPage(
          items: [for (var id = 181; id <= 200; id++) _javItemJson(id: id)],
          page: 3,
          pageSize: 90,
          total: 200,
        ),
      );

      await container.read(mediaBrowseProvider.future);
      final result = await container
          .read(mediaBrowseProvider.notifier)
          .loadAllPages();

      expect(result.loadedCount, 200);
      final paged = container.read(mediaBrowseProvider).requireValue.paged;
      expect(paged.items, hasLength(200));
      expect(paged.hasMore, isFalse);
      expect(paged.currentPage, 9);
      expect(
        bundle.adapter.requests
            .skip(1)
            .map((r) => r.uri.queryParameters['page_size']),
        ['90', '90', '90'],
      );
    },
  );
}

Map<String, dynamic> _javItemJson({required int id}) => <String, dynamic>{
  'id': id,
  'kind': 'jav',
  'movie_number': 'ABC-$id',
  'video_item_id': null,
  'title': 'Movie $id',
  'cover_image': null,
  'thin_cover_image': null,
  'library_id': 1,
  'library_name': 'Main',
  'file_name': 'abc-$id.mp4',
  'file_size_bytes': 100,
  'duration_seconds': 60,
  'resolution': '1920x1080',
  'valid': true,
  'heat': 100,
  'created_at': '2026-03-12T10:00:00Z',
  'updated_at': '2026-03-12T10:00:00Z',
};

Map<String, dynamic> _mediaPage({
  required List<Map<String, dynamic>> items,
  int page = 1,
  int pageSize = 20,
  required int total,
}) => <String, dynamic>{
  'items': items,
  'page': page,
  'page_size': pageSize,
  'total': total,
};
