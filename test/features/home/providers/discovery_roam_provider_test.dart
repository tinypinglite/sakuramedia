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
    'initial load, refresh session dedup, and scope switch clearing dedup pool',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          items: <Map<String, dynamic>>[_roamItem(10), _roamItem(11)],
          hasMore: true,
        ),
      );

      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);

      final initial = await container.read(discoveryRoamProvider.future);
      expect(initial.scope, RoamScope.all);
      expect(initial.items.map((e) => e.id), <int>[10, 11]);
      expect(initial.hasMore, isTrue);

      // refresh passes accumulated seen movie IDs
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          items: <Map<String, dynamic>>[_roamItem(20)],
          hasMore: false,
        ),
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.refresh();

      final refreshReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(refreshReq['exclude_movie_ids'], <int>[10, 11]);
      expect(
        container.read(discoveryRoamProvider).requireValue.items.single.id,
        20,
      );

      // setScope switches scope and clears session dedup pool
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          items: <Map<String, dynamic>>[_roamItem(40)],
          hasMore: false,
        ),
      );
      await notifier.setScope(RoamScope.playable);

      final scopeReq =
          bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(scopeReq['scope'], 'playable');
      expect(scopeReq['exclude_movie_ids'], isEmpty);
      expect(
        container.read(discoveryRoamProvider).requireValue.scope,
        RoamScope.playable,
      );
    },
  );

  test('refresh caps seen movie IDs at 400 keeping latest IDs', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(
        items: <Map<String, dynamic>>[
          for (var i = 1; i <= 300; i++) _roamItem(i),
        ],
        hasMore: true,
      ),
    );
    final sub = container.listen(discoveryRoamProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(discoveryRoamProvider.future);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(
        items: <Map<String, dynamic>>[
          for (var i = 301; i <= 500; i++) _roamItem(i),
        ],
        hasMore: true,
      ),
    );
    final notifier = container.read(discoveryRoamProvider.notifier);
    await notifier.refresh();

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/discovery/roam',
      body: _roamBody(items: const <Map<String, dynamic>>[], hasMore: false),
    );
    await notifier.refresh();

    final thirdReq = bundle.adapter.requests.last.body as Map<String, dynamic>;
    final excluded = (thirdReq['exclude_movie_ids'] as List<dynamic>)
        .cast<int>();
    expect(excluded, hasLength(400));
    expect(excluded.first, 101);
    expect(excluded.last, 500);
  });

  test(
    'loadMore appends unique items, handles error/retry, and stops when exhausted',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          items: <Map<String, dynamic>>[_roamItem(1), _roamItem(2)],
          hasMore: true,
        ),
      );
      final sub = container.listen(discoveryRoamProvider, (_, _) {});
      addTearDown(sub.close);
      final initial = await container.read(discoveryRoamProvider.future);
      expect(initial.canAutoLoadMore, isTrue);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        statusCode: 500,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'server_error',
            'message': '加载更多失败',
          },
        },
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.loadMore();

      final failedMore = container.read(discoveryRoamProvider).requireValue;
      expect(failedMore.items, hasLength(2));
      expect(failedMore.isLoadingMore, isFalse);
      expect(failedMore.loadMoreError, '加载更多失败');
      expect(failedMore.canAutoLoadMore, isFalse);

      // Manual retry appends unique items (skipping duplicate ID 2) and ends when hasMore=false
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          items: <Map<String, dynamic>>[_roamItem(2), _roamItem(3)],
          hasMore: false,
        ),
      );
      await notifier.loadMore();

      final moreReq = bundle.adapter.requests.last.body as Map<String, dynamic>;
      expect(moreReq['exclude_movie_ids'], <int>[1, 2]);
      final afterMore = container.read(discoveryRoamProvider).requireValue;
      expect(afterMore.items.map((e) => e.id), <int>[1, 2, 3]);
      expect(afterMore.loadMoreError, isNull);
      expect(afterMore.hasMore, isFalse);
      expect(afterMore.canAutoLoadMore, isFalse);

      final beforeCount = bundle.adapter.requests.length;
      await notifier.loadMore();
      expect(bundle.adapter.requests.length, beforeCount);
    },
  );

  test(
    'failed scope switch preserves committed scope, items, and dedup pool and allows retry; mutation events patch in place',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          items: <Map<String, dynamic>>[_roamItem(10), _roamItem(11)],
          hasMore: true,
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
            'message': '切换范围失败',
          },
        },
      );
      final notifier = container.read(discoveryRoamProvider.notifier);
      await notifier.setScope(RoamScope.playable);

      final afterFail = container.read(discoveryRoamProvider).requireValue;
      expect(afterFail.scope, RoamScope.all);
      expect(afterFail.items.map((e) => e.id), <int>[10, 11]);
      expect(afterFail.bannerError, '切换范围失败');
      expect(afterFail.isRefreshing, isFalse);

      container
          .read(movieSubscriptionEventsProvider.notifier)
          .reportChange(movieNumber: 'ROAM-10', isSubscribed: true);
      container
          .read(movieBlacklistEventsProvider.notifier)
          .reportChange(movieNumber: 'ROAM-10', isBlacklisted: true);
      final patched = container
          .read(discoveryRoamProvider)
          .requireValue
          .items
          .first;
      expect(patched.isSubscribed, isTrue);
      expect(patched.isBlacklisted, isTrue);

      // Retrying setScope(playable) succeeds because committed scope remained all
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/discovery/roam',
        body: _roamBody(
          scope: 'playable',
          items: <Map<String, dynamic>>[_roamItem(20)],
          hasMore: false,
        ),
      );
      await notifier.setScope(RoamScope.playable);
      final afterRetry = container.read(discoveryRoamProvider).requireValue;
      expect(afterRetry.scope, RoamScope.playable);
      expect(afterRetry.bannerError, isNull);
      expect(afterRetry.items.single.id, 20);
    },
  );

  test(
    'refresh while initial build is in flight awaits initial build without racing',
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
                items: <Map<String, dynamic>>[_roamItem(101)],
                hasMore: false,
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
      final refreshFuture = notifier.refresh();
      gate.complete();
      await refreshFuture;

      expect(bundle.adapter.hitCount('POST', '/discovery/roam'), 1);
      expect(
        container.read(discoveryRoamProvider).requireValue.items.single.id,
        101,
      );
    },
  );
}

Map<String, dynamic> _roamBody({
  String scope = 'all',
  required List<Map<String, dynamic>> items,
  required bool hasMore,
}) => <String, dynamic>{
  'seed': 42,
  'scope': scope,
  'items': items,
  'has_more': hasMore,
};

Map<String, dynamic> _roamItem(int id) => <String, dynamic>{
  'id': id,
  'movie_number': 'ROAM-$id',
  'title': '漫游影片 $id',
  'cover_image': null,
  'release_date': '2025-01-01',
  'duration_minutes': 100,
  'heat': 5,
  'is_subscribed': false,
  'can_play': true,
  'source_type': 'dusty_library',
};
