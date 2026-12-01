import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/media/providers/multi_version_movies_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(overrides: bundle.riverpodOverrides());
    bundle.adapter.setFallbackJson(method: 'GET', path: '/media', body: _page([]));
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  void enqueuePage(List<dynamic> items, {int? total, int number = 1}) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/multi-version-movies',
      body: _page(items, total: total, number: number),
    );
  }

  Future<MultiVersionMovies> loadProvider(MultiVersionMoviesQuery query) async {
    final provider = multiVersionMoviesProvider(query);
    container.listen(provider, (_, __) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  test('paginates by movie and resets pagination after removing a group', () async {
    const query = (includeVr: true, includeFc2: true, includeProcessed: true);
    final provider = multiVersionMoviesProvider(query);
    enqueuePage([_group('A', [1, 2])], total: 3);
    enqueuePage([_group('B', [3, 4])], total: 3, number: 2);

    final notifier = await loadProvider(query);
    await notifier.loadMore();
    expect(
      container.read(provider).requireValue.items.map((g) => g.movieNumber),
      ['A', 'B'],
    );

    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
    enqueuePage([_group('B', [3, 4])], total: 2);
    await notifier.deleteVersion(
      container.read(provider).requireValue.items.first.mediaItems.first,
    );
    expect(container.read(provider).requireValue.currentPage, 1);
    expect(container.read(provider).requireValue.total, 2);

    enqueuePage([_group('C', [5, 6])], total: 2, number: 2);
    await notifier.loadMore();
    expect(
      container.read(provider).requireValue.items.map((g) => g.movieNumber),
      ['B', 'C'],
    );

    final requests = bundle.adapter.requests
        .where((r) => r.path == '/media/multi-version-movies')
        .toList();
    expect(requests.map((r) => r.uri.queryParameters['page']), ['1', '2', '1', '2']);
    expect(requests.first.uri.queryParameters.containsKey('kind'), isFalse);
    expect(
      requests.every(
        (r) =>
            r.uri.queryParameters['include_vr'] == 'true' &&
            r.uri.queryParameters['include_fc2'] == 'true' &&
            r.uri.queryParameters['include_processed'] == 'true',
      ),
      isTrue,
    );
  });

  test('deleting one version updates the group before silent refresh', () async {
    const query = (includeVr: false, includeFc2: false, includeProcessed: true);
    final provider = multiVersionMoviesProvider(query);
    enqueuePage([_group('A', [1, 2, 3], isProcessed: true)]);
    final notifier = await loadProvider(query);
    final item = container.read(provider).requireValue.items.single.mediaItems.first;

    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
    final pendingRefresh = Completer<ResponseBody>();
    final refreshStarted = Completer<void>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/media/multi-version-movies',
      responder: (_, __) {
        refreshStarted.complete();
        return pendingRefresh.future;
      },
    );

    final deletion = notifier.deleteVersion(item);
    await refreshStarted.future;
    final state = container.read(provider);
    expect(state.isLoading, isFalse);
    final groupState = state.requireValue.items.single;
    expect(groupState.mediaCount, 2);
    expect(groupState.mediaItems.map((i) => i.id), [2, 3]);
    expect(groupState.isProcessed, isFalse);

    pendingRefresh.complete(_responseBody(_page([_group('A', [2, 3])])));
    await deletion;
    expect(container.read(provider).requireValue.items.single.mediaCount, 2);
  });

  test('failed deletion preserves versions; failed refresh keeps local removal', () async {
    final provider = multiVersionMoviesProvider(kDefaultMultiVersionMoviesQuery);
    enqueuePage([_group('A', [1, 2])]);
    final notifier = await loadProvider(kDefaultMultiVersionMoviesQuery);
    final before = container.read(provider).requireValue;
    final item = before.items.first.mediaItems.first;

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media/1',
      statusCode: 503,
      body: const {'error': {'code': 'provider_unavailable', 'message': '存储暂不可用'}},
    );
    await expectLater(notifier.deleteVersion(item), throwsA(anything));
    expect(container.read(provider).requireValue, same(before));
    expect(bundle.adapter.hitCount('GET', '/media/multi-version-movies'), 1);

    bundle.adapter.enqueueJson(method: 'DELETE', path: '/media/1', statusCode: 204);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/multi-version-movies',
      statusCode: 503,
      body: const {'error': {'message': '暂不可用'}},
    );
    await notifier.deleteVersion(item);
    final after = container.read(provider);
    expect(after.hasError, isFalse);
    expect(after.requireValue.items, isEmpty);
    expect(after.requireValue.total, 0);
  });

  test('markProcessed removes or patches in-place without collapsing loaded pages', () async {
    // 1) includeProcessed=false: mark removes the group locally without refetching.
    final pendingProvider = multiVersionMoviesProvider(kDefaultMultiVersionMoviesQuery);
    enqueuePage([_group('A', [1, 2]), _group('B', [3, 4])], total: 3);
    enqueuePage([_group('C', [5, 6])], total: 3, number: 2);
    final pendingNotifier = await loadProvider(kDefaultMultiVersionMoviesQuery);
    await pendingNotifier.loadMore();
    final hitsBefore = bundle.adapter.hitCount('GET', '/media/multi-version-movies');

    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/media/multi-version-movies/A/processed',
      statusCode: 204,
    );
    await pendingNotifier.markProcessed(
      container.read(pendingProvider).requireValue.items.first,
    );
    final removedState = container.read(pendingProvider).requireValue;
    expect(bundle.adapter.hitCount('GET', '/media/multi-version-movies'), hitsBefore);
    expect(removedState.currentPage, 2);
    expect(removedState.items.map((g) => g.movieNumber), ['B', 'C']);
    expect(removedState.total, 2);
    expect(
      bundle.adapter.requests.firstWhere((r) => r.method == 'PUT').body,
      {'media_ids': [1, 2]},
    );

    // 2) includeProcessed=true: mark & clear patch in place while keeping page 2.
    const allQuery = (includeVr: false, includeFc2: false, includeProcessed: true);
    final allProvider = multiVersionMoviesProvider(allQuery);
    enqueuePage([_group('B', [3, 4]), _group('C', [5, 6])], total: 3);
    enqueuePage([_group('D', [7, 8])], total: 3, number: 2);
    final allNotifier = await loadProvider(allQuery);
    await allNotifier.loadMore();
    final hitsAfterAll = bundle.adapter.hitCount('GET', '/media/multi-version-movies');

    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/media/multi-version-movies/B/processed',
      statusCode: 204,
    );
    await allNotifier.markProcessed(container.read(allProvider).requireValue.items.first);
    final marked = container.read(allProvider).requireValue;
    expect(marked.items.map((g) => g.movieNumber), ['B', 'C', 'D']);
    expect(marked.items.first.isProcessed, isTrue);

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media/multi-version-movies/B/processed',
      statusCode: 204,
    );
    await allNotifier.clearProcessed(marked.items.first);
    final cleared = container.read(allProvider).requireValue;
    expect(cleared.items.map((g) => g.movieNumber), ['B', 'C', 'D']);
    expect(cleared.currentPage, 2);
    expect(cleared.items.first.isProcessed, isFalse);
    expect(bundle.adapter.hitCount('GET', '/media/multi-version-movies'), hitsAfterAll);
  });
}

Map<String, dynamic> _page(List<dynamic> items, {int? total, int number = 1}) => {
  'items': items,
  'total': total ?? items.length,
  'page': number,
  'page_size': 20,
};

Map<String, dynamic> _group(
  String number,
  List<int> ids, {
  bool isProcessed = false,
}) => {
  'movie_number': number,
  'media_count': ids.length,
  'is_processed': isProcessed,
  'media_items': [
    for (final id in ids)
      {
        'id': id,
        'kind': 'jav',
        'movie_number': number,
        'file_name': '$id.mp4',
        'valid': true,
      },
  ],
};

ResponseBody _responseBody(Map<String, dynamic> body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: const {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);
