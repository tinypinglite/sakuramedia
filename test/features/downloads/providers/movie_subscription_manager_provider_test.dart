import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscriptions_api.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_status_tabs.dart';

import '../../../support/fake_http_client_adapter.dart';

void main() {
  final provider = movieSubscriptionManagerProvider(
    MovieSubscriptionStatus.missing,
  );
  late SessionStore sessionStore;
  late ApiClient apiClient;
  late FakeHttpClientAdapter adapter;
  late ProviderContainer container;

  setUp(() async {
    sessionStore = SessionStore.inMemory();
    await sessionStore.saveBaseUrl('https://api.example.com');
    await sessionStore.saveTokens(
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      expiresAt: DateTime.parse('2026-08-10T12:00:00Z'),
    );
    apiClient = ApiClient(sessionStore: sessionStore);
    adapter = FakeHttpClientAdapter();
    apiClient.rawDio.httpClientAdapter = adapter;
    apiClient.rawRefreshDio.httpClientAdapter = adapter;
    adapter.setFallbackJson(
      method: 'GET',
      path: '/movie-subscriptions/status-counts',
      body: <String, dynamic>{'total': 1, 'missing': 1},
    );
    container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(sessionStore),
        movieSubscriptionsApiProvider.overrideWithValue(
          MovieSubscriptionsApi(apiClient: apiClient),
        ),
        moviesApiProvider.overrideWithValue(MoviesApi(apiClient: apiClient)),
      ],
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    apiClient.dispose();
    sessionStore.dispose();
  });

  test('default filter loads missing subscriptions', () async {
    _enqueuePage(adapter, [_item('A-1', 'missing')]);

    final state = await container.read(provider.future);

    expect(state.filter.status, MovieSubscriptionStatus.missing);
    expect(state.paged.items.single.movieNumber, 'A-1');
    expect(adapter.requests.first.uri.queryParameters['status'], 'missing');
  });

  test(
    'resetAllByStatus sends target status to reset endpoint and refreshes list',
    () async {
      final failedProvider = movieSubscriptionManagerProvider(
        MovieSubscriptionStatus.failed,
      );
      _enqueuePage(adapter, [_item('A-1', 'failed')]);
      await container.read(failedProvider.future);
      adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: <String, dynamic>{'reset_count': 1},
      );
      _enqueuePage(adapter, const <Map<String, dynamic>>[]);

      final result = await container
          .read(failedProvider.notifier)
          .resetAllByStatus(MovieSubscriptionStatus.failed);

      expect(result.affectedCount, 1);
      final postRequest = adapter.requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(postRequest.body, <String, dynamic>{'status': 'failed'});
      expect(container.read(failedProvider).requireValue.paged.items, isEmpty);
    },
  );

  test(
    'resetSearch and batchResetSearch only send resettable movie ids',
    () async {
      final allProvider = movieSubscriptionManagerProvider(null);
      _enqueuePage(adapter, [
        _item('A-1', 'failed'),
        _item('A-2', 'exhausted'),
        _item('A-3', 'import_failed'),
      ]);
      final initial = await container.read(allProvider.future);

      // 非搜索态（import_failed）不发请求。
      final ignored = await container
          .read(allProvider.notifier)
          .resetSearch(initial.paged.items[2]);
      expect(ignored.affectedCount, 0);
      expect(
        adapter.requests.where((request) => request.method == 'POST'),
        isEmpty,
      );

      // 单条重置 failed。
      adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: <String, dynamic>{'reset_count': 1},
      );
      _enqueuePage(adapter, [
        _item('A-1', 'pending'),
        _item('A-2', 'exhausted'),
        _item('A-3', 'import_failed'),
      ]);
      final singleResult = await container
          .read(allProvider.notifier)
          .resetSearch(initial.paged.items[0]);
      expect(singleResult.affectedCount, 1);
      expect(
        adapter.requests
            .where((request) => request.method == 'POST')
            .single
            .body,
        <String, dynamic>{
          'movie_ids': <int>[1],
        },
      );

      // 批量重置只提交可重置项（跳过 pending 与 import_failed）。
      adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: <String, dynamic>{'reset_count': 1},
      );
      _enqueuePage(adapter, [
        _item('A-1', 'pending'),
        _item('A-2', 'pending'),
        _item('A-3', 'import_failed'),
      ]);
      final batchResult = await container
          .read(allProvider.notifier)
          .batchResetSearch(movieNumbers: const <String>['A-1', 'A-2', 'A-3']);
      expect(batchResult.affectedCount, 1);
      expect(
        adapter.requests.where((request) => request.method == 'POST').last.body,
        <String, dynamic>{
          'movie_ids': <int>[2],
        },
      );
    },
  );

  test('批量取消广播携带 fromBatch，单条取消不带', () async {
    _enqueuePage(adapter, [_item('A-1', 'missing'), _item('A-2', 'missing')]);
    await container.read(provider.future);
    final changes = <MovieSubscriptionChange>[];
    final subscription = container.listen(movieSubscriptionEventsProvider, (
      _,
      next,
    ) {
      if (next.hasValue) {
        changes.addAll(next.requireValue);
      }
    });
    addTearDown(subscription.close);

    // 单条取消：其它视图只翻态，广播不带来源标记。
    adapter.enqueueJson(
      method: 'DELETE',
      path: '/movies/A-1/subscription',
      statusCode: 204,
    );
    await container.read(provider.notifier).unsubscribe('A-1');
    await _settleEvent();
    expect(changes.single.movieNumber, 'A-1');
    expect(changes.single.fromBatch, isFalse);

    // 批量取消：即使只处理一条也走 reportBatch 并携带来源标记，供状态筛选视图即时移除。
    changes.clear();
    adapter.enqueueJson(
      method: 'POST',
      path: '/movies/unsubscriptions',
      body: <String, dynamic>{
        'requested_count': 1,
        'updated_count': 1,
        'skipped': <Map<String, dynamic>>[],
      },
    );
    await container
        .read(provider.notifier)
        .batchUnsubscribe(movieNumbers: const ['A-2']);
    await _settleEvent();
    expect(changes.single.movieNumber, 'A-2');
    expect(changes.single.fromBatch, isTrue);
  });

  test(
    'default subscription selection and first tab point to All (null)',
    () async {
      expect(MovieSubscriptionFilterState.initial.status, isNull);
      expect(kMovieSubscriptionStatusTabs.first, isNull);
      expect(container.read(movieSubscriptionStatusSelectionProvider), isNull);

      _enqueuePage(adapter, [_item('A-1', 'pending')]);
      final state = await container.read(
        movieSubscriptionManagerProvider(null).future,
      );
      expect(state.filter.status, isNull);
      expect(state.paged.items.single.movieNumber, 'A-1');
      expect(
        adapter.requests.first.uri.queryParameters.containsKey('status'),
        isFalse,
      );
    },
  );
}

Future<void> _settleEvent() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void _enqueuePage(
  FakeHttpClientAdapter adapter,
  List<Map<String, dynamic>> items,
) {
  adapter.enqueueJson(
    method: 'GET',
    path: '/movie-subscriptions',
    body: <String, dynamic>{
      'items': items,
      'page': 1,
      'page_size': 20,
      'total': items.length,
    },
  );
}

Map<String, dynamic> _item(String number, String status) => <String, dynamic>{
  'movie_id': int.parse(number.split('-').last),
  'movie_number': number,
  'title': 'Title $number',
  'status': status,
  'is_fresh': false,
  'attempt_count': 0,
  'attempt_limit': 3,
  'dead_download_task_count': 0,
  'media_count': 0,
};
