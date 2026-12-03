import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/discovery_roam_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(overrides: bundle.riverpodOverrides());
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test(
    'initial load, rerollAll session dedup, filter reset of dedup pool, and refreshShelf',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:1',
              type: 'tag_deep_dive',
              title: '标签一',
              movieIds: const <int>[10, 11],
            ),
            _shelfJson(
              key: 'series:2',
              type: 'series_spotlight',
              title: '系列二',
              movieIds: const <int>[12],
            ),
          ],
        ),
      );

      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);

      final initial = await container.read(discoveryRoamProvider.future);
      expect(initial.scope, RoamScope.all);
      expect(initial.excludeWatched, isTrue);
      expect(initial.preferNewFaces, isTrue);
      expect(initial.shelves.map((s) => s.shelfKey), <String>[
        'tag:1',
        'series:2',
      ]);

      // rerollAll passes seen movie IDs and last shelf keys
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:3',
              type: 'tag_deep_dive',
              title: '标签三',
              movieIds: const <int>[20, 21],
            ),
          ],
        ),
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.rerollAll();

      final rerollReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(rerollReq['exclude_movie_ids'], <int>[10, 11, 12]);
      expect(rerollReq['exclude_shelf_keys'], <String>['tag:1', 'series:2']);
      expect(
        container
            .read(discoveryRoamProvider)
            .requireValue
            .shelves
            .single
            .shelfKey,
        'tag:3',
      );

      // refreshShelf passes accumulated seen movie IDs and replaces only the target shelf
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam/shelf',
        body: _shelfJson(
          key: 'tag:3',
          type: 'tag_deep_dive',
          title: '标签三（已换一批）',
          movieIds: const <int>[30],
        ),
      );
      await notifier.refreshShelf(
        container.read(discoveryRoamProvider).requireValue.shelves.single,
      );

      final shelfReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(shelfReq['shelf_type'], 'tag_deep_dive');
      expect(shelfReq['shelf_key'], 'tag:3');
      expect(shelfReq['exclude_movie_ids'], <int>[10, 11, 12, 20, 21]);
      expect(
        container.read(discoveryRoamProvider).requireValue.shelves.single.title,
        '标签三（已换一批）',
      );

      // Changing filter clears session dedup pool
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:9',
              type: 'tag_deep_dive',
              title: '可播放精选',
              movieIds: const <int>[40],
            ),
          ],
        ),
      );
      await notifier.setScope(RoamScope.playable);

      final scopeReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(scopeReq['scope'], 'playable');
      expect(scopeReq['exclude_movie_ids'], isEmpty);
      expect(scopeReq['exclude_shelf_keys'], isEmpty);
      expect(
        container.read(discoveryRoamProvider).requireValue.scope,
        RoamScope.playable,
      );

      // Toggle filters update flags and clear dedup pool
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          excludeWatched: false,
          shelves: const <Map<String, dynamic>>[],
        ),
      );
      await notifier.toggleExcludeWatched();
      final toggleWatchedReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(toggleWatchedReq['exclude_watched'], isFalse);
      expect(toggleWatchedReq['exclude_movie_ids'], isEmpty);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          excludeWatched: false,
          preferNewFaces: false,
          shelves: const <Map<String, dynamic>>[],
        ),
      );
      await notifier.togglePreferNewFaces();
      final toggleFacesReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(toggleFacesReq['prefer_new_faces'], isFalse);
      expect(toggleFacesReq['exclude_movie_ids'], isEmpty);
    },
  );

  test('rerollAll caps seen movie IDs at 400 keeping latest IDs', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(
        shelves: <Map<String, dynamic>>[
          _shelfJson(
            key: 'bulk:1',
            type: 'bulk',
            title: '批量一',
            movieIds: List<int>.generate(300, (index) => index + 1),
          ),
        ],
      ),
    );
    final sub = container.listen(discoveryRoamProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(discoveryRoamProvider.future);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(
        shelves: <Map<String, dynamic>>[
          _shelfJson(
            key: 'bulk:2',
            type: 'bulk',
            title: '批量二',
            movieIds: List<int>.generate(200, (index) => index + 301),
          ),
        ],
      ),
    );
    final notifier = container.read(discoveryRoamProvider.notifier);
    await notifier.rerollAll();

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(shelves: const <Map<String, dynamic>>[]),
    );
    await notifier.rerollAll();

    final thirdReq = bundle.adapter.requests.last.body as Map<String, dynamic>;
    final excluded = (thirdReq['exclude_movie_ids'] as List<dynamic>)
        .cast<int>();
    expect(excluded, hasLength(400));
    expect(excluded.first, 101);
    expect(excluded.last, 500);
  });

  test(
    'rerollAll error preserves shelves and sets bannerError; subscription events patch in place',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:1',
              type: 'tag_deep_dive',
              title: '保留货架',
              movieIds: const <int>[10],
            ),
          ],
        ),
      );
      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(discoveryRoamProvider.future);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        statusCode: 500,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'server_error',
            'message': '漫游服务繁忙',
          },
        },
      );
      await container.read(discoveryRoamProvider.notifier).rerollAll();

      final failedState = container.read(discoveryRoamProvider).requireValue;
      expect(failedState.shelves.single.title, '保留货架');
      expect(failedState.bannerError, '漫游服务繁忙');
      expect(failedState.isRerolling, isFalse);

      container
          .read(movieSubscriptionEventsProvider.notifier)
          .reportChange(movieNumber: 'ROAM-10', isSubscribed: true);
      expect(
        container
            .read(discoveryRoamProvider)
            .requireValue
            .shelves
            .single
            .items
            .single
            .isSubscribed,
        isTrue,
      );
      container
          .read(movieBlacklistEventsProvider.notifier)
          .reportChange(movieNumber: 'ROAM-10', isBlacklisted: true);
      expect(
        container
            .read(discoveryRoamProvider)
            .requireValue
            .shelves
            .single
            .items
            .single
            .isBlacklisted,
        isTrue,
      );
    },
  );

  test(
    'failed filter change preserves previous filters, shelves, and dedup pool and allows retry',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:1',
              type: 'tag_deep_dive',
              title: '全库货架',
              movieIds: const <int>[10, 11],
            ),
          ],
        ),
      );
      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(discoveryRoamProvider.future);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        statusCode: 500,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'server_error',
            'message': '切换筛选失败',
          },
        },
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.setScope(RoamScope.playable);

      final afterFail = container.read(discoveryRoamProvider).requireValue;
      expect(afterFail.scope, RoamScope.all);
      expect(afterFail.shelves.single.title, '全库货架');
      expect(afterFail.bannerError, '切换筛选失败');
      expect(afterFail.isRerolling, isFalse);

      // Dedup pool was preserved because the filter change failed
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:2',
              type: 'tag_deep_dive',
              title: '全库换一批',
              movieIds: const <int>[12],
            ),
          ],
        ),
      );
      await notifier.rerollAll();
      final rerollReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(rerollReq['exclude_movie_ids'], <int>[10, 11]);
      expect(rerollReq['exclude_shelf_keys'], <String>['tag:1']);

      // Retrying setScope(playable) works because committed scope stayed all
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:3',
              type: 'tag_deep_dive',
              title: '可播放货架',
              movieIds: const <int>[20],
            ),
          ],
        ),
      );
      await notifier.setScope(RoamScope.playable);
      final afterRetry = container.read(discoveryRoamProvider).requireValue;
      expect(afterRetry.scope, RoamScope.playable);
      expect(afterRetry.bannerError, isNull);
      expect(afterRetry.shelves.single.title, '可播放货架');
    },
  );

  test(
    'rerollAll while initial build is in flight awaits initial build without racing',
    () async {
      final gate = Completer<void>();
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/discovery/roam',
        responder: (RequestOptions _, dynamic _) async {
          await gate.future;
          return ResponseBody.fromString(
            jsonEncode(
              _roamBody(
                shelves: <Map<String, dynamic>>[
                  _shelfJson(
                    key: 'tag:init',
                    type: 'tag_deep_dive',
                    title: '首批货架',
                    movieIds: const <int>[101],
                  ),
                ],
              ),
            ),
            200,
            headers: const <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        },
      );

      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(discoveryRoamProvider.notifier);
      final rerollFuture = notifier.rerollAll();
      gate.complete();
      await rerollFuture;

      expect(bundle.adapter.hitCount('POST', '/discovery/roam'), 1);
      final loaded = container.read(discoveryRoamProvider).requireValue;
      expect(loaded.shelves.single.shelfKey, 'tag:init');

      // Follow-up rerollAll sees dedup IDs recorded by initial build
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(shelves: const <Map<String, dynamic>>[]),
      );
      await notifier.rerollAll();
      final nextReq = bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(nextReq['exclude_movie_ids'], <int>[101]);
      expect(nextReq['exclude_shelf_keys'], <String>['tag:init']);
    },
  );

  test(
    'refreshShelf error clears refreshing key and sets bannerError; resetFilters clears all filters',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          shelves: <Map<String, dynamic>>[
            _shelfJson(
              key: 'tag:1',
              type: 'tag_deep_dive',
              title: '原始货架',
              movieIds: const <int>[5],
            ),
          ],
        ),
      );
      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);
      final initial = await container.read(discoveryRoamProvider.future);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam/shelf',
        statusCode: 500,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'server_error',
            'message': '货架刷新失败',
          },
        },
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.refreshShelf(initial.shelves.single, changeAnchor: true);

      final failed = container.read(discoveryRoamProvider).requireValue;
      expect(failed.refreshingShelfKeys, isEmpty);
      expect(failed.bannerError, '货架刷新失败');
      expect(failed.shelves.single.title, '原始货架');

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'all',
          excludeWatched: false,
          preferNewFaces: false,
          shelves: const <Map<String, dynamic>>[],
        ),
      );
      await notifier.resetFilters();
      final resetReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(resetReq['scope'], 'all');
      expect(resetReq['exclude_watched'], isFalse);
      expect(resetReq['prefer_new_faces'], isFalse);
      expect(resetReq['exclude_movie_ids'], isEmpty);
      final resetState = container.read(discoveryRoamProvider).requireValue;
      expect(resetState.hasActiveFilters, isFalse);
      expect(resetState.bannerError, isNull);
    },
  );
}

Map<String, dynamic> _roamBody({
  String scope = 'all',
  bool excludeWatched = true,
  bool preferNewFaces = true,
  required List<Map<String, dynamic>> shelves,
}) => <String, dynamic>{
  'seed': 42,
  'scope': scope,
  'exclude_watched': excludeWatched,
  'prefer_new_faces': preferNewFaces,
  'shelves': shelves,
};

Map<String, dynamic> _shelfJson({
  required String key,
  required String type,
  required String title,
  required List<int> movieIds,
}) => <String, dynamic>{
  'shelf_key': key,
  'shelf_type': type,
  'title': title,
  'subtitle': '副标题',
  'anchor_type': null,
  'anchor_id': null,
  'anchor_label': null,
  'items': <Map<String, dynamic>>[
    for (final id in movieIds)
      <String, dynamic>{
        'id': id,
        'movie_number': 'ROAM-$id',
        'title': '漫游影片 $id',
        'cover_image': null,
        'release_date': '2025-01-01',
        'duration_minutes': 100,
        'heat': 5,
        'is_subscribed': false,
        'can_play': true,
      },
  ],
};
