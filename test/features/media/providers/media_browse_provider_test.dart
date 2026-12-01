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

  test('loads first page with default filter and applies filter query', () async {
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
    expect(bundle.adapter.requests.last.uri.queryParameters, allOf([
      containsPair('kind', 'jav'),
      containsPair('library_id', '8'),
      containsPair('search', 'abc'),
      containsPair('sort', 'heat:desc'),
    ]));
  });

  test('deleteMediaFile removes item before silent refresh completes', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media',
      body: _mediaPage(items: [_javItemJson(id: 1), _javItemJson(id: 2)], total: 2),
    );
    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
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
    final item = container.read(mediaBrowseProvider).requireValue.paged.items.first;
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
  });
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
  required int total,
}) => <String, dynamic>{
  'items': items,
  'page': 1,
  'page_size': 20,
  'total': total,
};
