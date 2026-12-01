import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_order_store.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';

import '../../../support/test_api_bundle.dart';

const _scopeWithOrder = PlaylistsOverviewScope(orderScopeKey: 'test');
const _scopeNoOrder = PlaylistsOverviewScope();

void main() {
  late TestApiBundle bundle;
  late InMemoryPlaylistOrderStore orderStore;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    orderStore = InMemoryPlaylistOrderStore();
    container = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        playlistOrderStoreProvider.overrideWithValue(orderStore),
      ],
      retry: (_, __) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<PlaylistsOverviewState> loadScope(
    PlaylistsOverviewScope scope,
    List<Map<String, dynamic>> playlists,
  ) {
    bundle.adapter.enqueueJson(method: 'GET', path: '/playlists', body: playlists);
    container.listen(playlistsOverviewProvider(scope), (_, __) {});
    return container.read(playlistsOverviewProvider(scope).future);
  }

  test('build includes system lists, applies stored order and skips persistence without key', () async {
    await orderStore.savePlaylistOrder(scopeKey: 'test', playlistIds: const [2, 1]);
    final ordered = await loadScope(_scopeWithOrder, [
      _playlistJson(id: 1, name: 'Alpha'),
      _playlistJson(id: 2, name: 'Beta'),
    ]);
    expect(ordered.playlists.map((p) => p.id), <int>[2, 1]);
    expect(
      bundle.adapter.requests.single.uri.queryParameters['include_system'],
      'true',
    );

    await loadScope(_scopeNoOrder, [
      _playlistJson(id: 10, name: 'A'),
      _playlistJson(id: 11, name: 'B'),
    ]);
    container.read(playlistsOverviewProvider(_scopeNoOrder).notifier).reorderPlaylists(0, 1);
    await Future<void>.delayed(Duration.zero);
    expect(orderStore.snapshot, const <String, List<int>>{'test': <int>[2, 1]});
  });

  test('reorder, custom reorder, insert and remove mutate order and persist', () async {
    await loadScope(_scopeWithOrder, [
      _playlistJson(id: 10, name: 'A'),
      _playlistJson(id: 1, name: 'Favorites', isSystem: true),
      _playlistJson(id: 11, name: 'B'),
      _playlistJson(id: 12, name: 'C'),
    ]);
    final notifier = container.read(playlistsOverviewProvider(_scopeWithOrder).notifier);

    // 系统列表留在原槽位，用户列表 A 移到用户列表末尾。
    notifier.reorderCustomPlaylists(0, 2);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(playlistsOverviewProvider(_scopeWithOrder)).requireValue.playlists.map((p) => p.id),
      <int>[11, 1, 12, 10],
    );
    expect(orderStore.snapshot['test'], <int>[11, 1, 12, 10]);

    notifier.reorderPlaylists(0, 1);
    await Future<void>.delayed(Duration.zero);
    expect(orderStore.snapshot['test'], <int>[1, 11, 12, 10]);

    notifier.insertPlaylist(PlaylistDto.fromJson(_playlistJson(id: 99, name: 'New')));
    await Future<void>.delayed(Duration.zero);
    expect(orderStore.snapshot['test'], <int>[99, 1, 11, 12, 10]);

    notifier.removePlaylist(11);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(playlistsOverviewProvider(_scopeWithOrder)).requireValue.playlists.map((p) => p.id),
      <int>[99, 1, 12, 10],
    );
    expect(orderStore.snapshot['test'], <int>[99, 1, 12, 10]);
  });

  test('insertPlaylist during initial load is merged after load', () async {
    final gate = Completer<void>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/playlists',
      responder: (_, __) async {
        await gate.future;
        return _jsonResponse([_playlistJson(id: 10, name: 'A')]);
      },
    );

    container.listen(playlistsOverviewProvider(_scopeWithOrder), (_, __) {});
    final future = container.read(playlistsOverviewProvider(_scopeWithOrder).future);
    container
        .read(playlistsOverviewProvider(_scopeWithOrder).notifier)
        .insertPlaylist(PlaylistDto.fromJson(_playlistJson(id: 99, name: 'New')));
    gate.complete();

    final state = await future;
    expect(state.playlists.map((p) => p.id), <int>[99, 10]);
    expect(orderStore.snapshot['test'], <int>[99, 10]);
  });

  test('mutation broadcast inserts created and patches updated/deleted entries', () async {
    await loadScope(_scopeWithOrder, [
      _playlistJson(id: 10, name: 'A'),
      _playlistJson(id: 11, name: 'B'),
    ]);
    final events = container.read(playlistMutationEventsProvider.notifier);

    events.reportCreated(PlaylistDto.fromJson(_playlistJson(id: 12, name: '智能片单')));
    events.reportUpdated(PlaylistDto.fromJson(_playlistJson(id: 11, name: 'B2')));
    events.reportDeleted(10);

    final playlists = container
        .read(playlistsOverviewProvider(_scopeWithOrder))
        .requireValue
        .playlists;
    expect(playlists.map((p) => p.id), <int>[12, 11]);
    expect(playlists.map((p) => p.name), <String>['智能片单', 'B2']);
  });

  test('refresh keeps valid covers while rechecking, retains on cover error, clears on empty', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/10/movies',
      body: _moviesPage('/covers/old-10.jpg'),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/11/movies',
      body: _moviesPage('/covers/old-11.jpg'),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/12/movies',
      body: _moviesPage('/covers/old-12.jpg'),
    );
    await loadScope(_scopeNoOrder, [
      _playlistJson(id: 10, name: 'A', movieCount: 1),
      _playlistJson(id: 11, name: 'Deleted', movieCount: 1),
      _playlistJson(id: 12, name: 'Becomes empty', movieCount: 1),
    ]);
    await pumpEventQueue();
    expect(
      container.read(playlistsOverviewProvider(_scopeNoOrder)).requireValue.coverUrlFor(10),
      '/covers/old-10.jpg',
    );

    // 刷新列表：11 删除、12 变空、新增 20；10 封面刷新挂起时先保留旧封面。
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists',
      body: [
        _playlistJson(id: 10, name: 'A', movieCount: 1),
        _playlistJson(id: 12, name: 'Becomes empty', movieCount: 0),
        _playlistJson(id: 20, name: 'New', movieCount: 1),
      ],
    );
    final refreshedCover = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/playlists/10/movies',
      responder: (_, __) => refreshedCover.future,
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/20/movies',
      body: _moviesPage('/covers/new-20.jpg'),
    );

    final notifier = container.read(playlistsOverviewProvider(_scopeNoOrder).notifier);
    await notifier.refresh();
    var state = container.read(playlistsOverviewProvider(_scopeNoOrder)).requireValue;
    expect(state.coverUrlFor(10), '/covers/old-10.jpg');
    expect(state.coverUrlFor(12), isNull);
    expect(state.coverUrls.containsKey(11), isFalse);

    refreshedCover.complete(_jsonResponse(_moviesPage('/covers/new-10.jpg')));
    await pumpEventQueue();
    state = container.read(playlistsOverviewProvider(_scopeNoOrder)).requireValue;
    expect(state.coverUrlFor(10), '/covers/new-10.jpg');
    expect(state.coverUrlFor(20), '/covers/new-20.jpg');
    expect(bundle.adapter.hitCount('GET', '/playlists/11/movies'), 1);
    expect(bundle.adapter.hitCount('GET', '/playlists/12/movies'), 1);

    // 封面单请求失败保留旧封面；空结果则清空封面。
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists',
      body: [_playlistJson(id: 10, name: 'A', movieCount: 1)],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/10/movies',
      statusCode: 500,
      body: const {'detail': 'temporary failure'},
    );
    await notifier.refresh();
    await pumpEventQueue();
    expect(
      container.read(playlistsOverviewProvider(_scopeNoOrder)).requireValue.coverUrlFor(10),
      '/covers/new-10.jpg',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists',
      body: [_playlistJson(id: 10, name: 'A', movieCount: 1)],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists/10/movies',
      body: _moviesPage(null),
    );
    await notifier.refresh();
    await pumpEventQueue();
    expect(
      container.read(playlistsOverviewProvider(_scopeNoOrder)).requireValue.coverUrlFor(10),
      isNull,
    );
  });

  test('refresh rethrows and keeps existing playlists on failure', () async {
    await loadScope(_scopeNoOrder, [_playlistJson(id: 10, name: 'A')]);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/playlists',
      statusCode: 500,
      body: const {'detail': 'boom'},
    );

    await expectLater(
      container.read(playlistsOverviewProvider(_scopeNoOrder).notifier).refresh(),
      throwsA(anything),
    );

    final async = container.read(playlistsOverviewProvider(_scopeNoOrder));
    expect(async.hasError, isFalse);
    expect(async.value?.playlists.map((p) => p.id), <int>[10]);
  });
}

Map<String, dynamic> _playlistJson({
  required int id,
  required String name,
  int movieCount = 0,
  bool isSystem = false,
}) => <String, dynamic>{
  'id': id,
  'name': name,
  'description': '',
  'movie_count': movieCount,
  'is_system': isSystem,
  'is_mutable': !isSystem,
  'is_deletable': !isSystem,
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> _moviesPage(String? coverUrl) => <String, dynamic>{
  'items': coverUrl == null
      ? const <Map<String, dynamic>>[]
      : <Map<String, dynamic>>[
          {
            'movie_number': 'ABC-001',
            'cover_image': {'id': 1, 'origin': coverUrl},
          },
        ],
  'page': 1,
  'page_size': 1,
  'total': coverUrl == null ? 0 : 1,
};

ResponseBody _jsonResponse(Object body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: const {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);
