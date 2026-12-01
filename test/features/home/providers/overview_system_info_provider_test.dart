import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';

import '../../../support/fake_http_client_adapter.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  void keepAlive() {
    final subscription = container.listen(overviewSystemInfoProvider, (_, __) {});
    addTearDown(subscription.close);
  }

  OverviewSystemInfo notifier() =>
      container.read(overviewSystemInfoProvider.notifier);

  test('build kicks off load; all legs land and flags clear', () async {
    _enqueueOverviewStatus(bundle.adapter);

    keepAlive();
    expect(container.read(overviewSystemInfoProvider).isLoadingStatus, isTrue);
    await pumpEventQueue();

    final state = container.read(overviewSystemInfoProvider);
    expect(state.isLoadingStatus, isFalse);
    expect(state.isLoadingImageSearchStatus, isFalse);
    expect(state.isLoadingInsights, isFalse);
    expect(state.isLoadingWatchTrend, isFalse);
    expect(state.status, isNotNull);
    expect(state.statusError, isNull);
    expect(state.insights, isNotNull);
    expect(state.insightsError, isNull);
    expect(state.watchTrend, isNotNull);
    expect(state.watchTrendError, isNull);
  });

  test('status/insights failures set own errors while image-search stays silent', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'failed'},
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'failed'},
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/insights',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'failed'},
    );
    _enqueueWatchTrend(bundle.adapter);

    keepAlive();
    await pumpEventQueue();

    final state = container.read(overviewSystemInfoProvider);
    expect(state.statusError, '媒体资产加载失败，请稍后重试');
    expect(state.insightsError, '统计数据加载失败');
    expect(state.imageSearchStatus, isNull);
    expect(state.watchTrendError, isNull);
    expect(state.isLoadingStatus, isFalse);
    expect(state.isLoadingImageSearchStatus, isFalse);

    _enqueueOverviewStatus(bundle.adapter);
    await notifier().refresh();
    final refreshed = container.read(overviewSystemInfoProvider);
    expect(refreshed.statusError, isNull);
    expect(refreshed.insightsError, isNull);
    expect(refreshed.status, isNotNull);
  });

  test('setWatchTrendRange requests the new range', () async {
    _enqueueOverviewStatus(bundle.adapter);
    keepAlive();
    await pumpEventQueue();

    _enqueueWatchTrend(bundle.adapter, range: '7d', watchedMovieCount: 3);
    await notifier().setWatchTrendRange(WatchTrendRange.last7Days);

    final state = container.read(overviewSystemInfoProvider);
    expect(state.watchTrendRange, WatchTrendRange.last7Days);
    expect(state.watchTrend?.watchedMovieCount, 3);
    expect(bundle.adapter.requests.last.uri.queryParameters['range'], '7d');
  });

  test('resetImageSearch refreshes the image-search status', () async {
    _enqueueOverviewStatus(bundle.adapter);
    keepAlive();
    await pumpEventQueue();

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/image-search/reset',
      statusCode: 202,
      body: const <String, dynamic>{},
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      body: const <String, dynamic>{
        'index_space': <String, dynamic>{
          'state': 'rebuild_required',
          'indexed_space_id': 'siglip2-old',
          'current_space_id': 'siglip2-new',
          'is_rebuilding': true,
        },
      },
    );

    await notifier().resetImageSearch();

    final state = container.read(overviewSystemInfoProvider);
    expect(state.isResettingImageSearch, isFalse);
    expect(state.imageSearchStatus?.indexSpace.isRebuilding, isTrue);
    expect(bundle.adapter.hitCount('POST', '/image-search/reset'), 1);
  });
}

void _enqueueOverviewStatus(FakeHttpClientAdapter adapter) {
  adapter.enqueueJson(method: 'GET', path: '/status', body: const <String, dynamic>{});
  adapter.enqueueJson(method: 'GET', path: '/status/image-search', body: const <String, dynamic>{});
  adapter.enqueueJson(
    method: 'GET',
    path: '/status/insights',
    body: const <String, dynamic>{'media_libraries': <dynamic>[]},
  );
  _enqueueWatchTrend(adapter);
}

void _enqueueWatchTrend(
  FakeHttpClientAdapter adapter, {
  String range = '30d',
  int watchedMovieCount = 5,
}) {
  adapter.enqueueJson(
    method: 'GET',
    path: '/status/watch-trend',
    body: <String, dynamic>{
      'range': range,
      'granularity': 'day',
      'watched_movie_count': watchedMovieCount,
      'buckets': const <dynamic>[],
    },
  );
}
