import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/movies/providers/ranking_summary_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  const scope = 'desktop:rankings:list';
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
    container.listen(movieSubscriptionEventsProvider, (_, __) {});
    container.listen(movieMediaEventsProvider, (_, __) {});
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  void enqueueMetadata({
    String sourceKey = 'javdb',
    String boardKey = 'censored',
  }) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources',
      body: <Map<String, dynamic>>[
        <String, dynamic>{'source_key': sourceKey, 'name': 'JavDB'},
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/$sourceKey/boards',
      body: <Map<String, dynamic>>[
        <String, dynamic>{
          'source_key': sourceKey,
          'board_key': boardKey,
          'name': '有码',
          'supported_periods': const <String>['daily', 'weekly'],
          'default_period': 'daily',
        },
      ],
    );
  }

  Future<void> prime({List<Map<String, dynamic>>? items, int total = 1}) {
    enqueueMetadata();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/javdb/boards/censored/items',
      body: _page(
        items: items ?? <Map<String, dynamic>>[_rankedMovie(1)],
        total: total,
      ),
    );
    container.listen(rankingSummaryProvider(scope), (_, __) {});
    return container.read(rankingSummaryProvider(scope).future);
  }

  test('初始按来源榜单默认周期加载，切换来源加载新榜单与默认周期', () async {
    await prime();
    final initial = bundle.adapter.requests.last;
    expect(initial.path, '/ranking-sources/javdb/boards/censored/items');
    expect(initial.uri.queryParameters['period'], 'daily');
    expect(initial.uri.queryParameters['page_size'], '24');
    expect(initial.uri.queryParameters.containsKey('sort'), isFalse);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/mock-source/boards',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'source_key': 'mock-source',
          'board_key': 'hot',
          'name': '热门',
          'supported_periods': <String>['weekly'],
          'default_period': 'weekly',
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/mock-source/boards/hot/items',
      body: _page(items: <Map<String, dynamic>>[_rankedMovie(2)], total: 1),
    );

    await container
        .read(rankingSummaryProvider(scope).notifier)
        .selectSource(
          const RankingSourceDto(sourceKey: 'mock-source', name: 'Mock Source'),
        );

    final state = container.read(rankingSummaryProvider(scope)).requireValue;
    expect(state.filters.selectedSource?.sourceKey, 'mock-source');
    expect(state.filters.selectedBoard?.boardKey, 'hot');
    expect(state.filters.selectedPeriod, 'weekly');
    expect(state.paged.items.single.movieNumber, 'ABC-002');
  });

  test('切换周期、排序与互动范围写入请求参数', () async {
    await prime();
    final notifier = container.read(rankingSummaryProvider(scope).notifier);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/javdb/boards/censored/items',
      body: _page(items: <Map<String, dynamic>>[_rankedMovie(2)], total: 1),
    );
    await notifier.selectPeriod('weekly');
    expect(
      bundle.adapter.requests.last.uri.queryParameters['period'],
      'weekly',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/javdb/boards/censored/items',
      body: _page(items: <Map<String, dynamic>>[_rankedMovie(3)], total: 1),
    );
    await notifier.selectSort(RankingSortField.heat, SortDirection.asc);
    expect(
      bundle.adapter.requests.last.uri.queryParameters['sort'],
      'heat:asc',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/javdb/boards/censored/items',
      body: _page(items: <Map<String, dynamic>>[_rankedMovie(4)], total: 1),
    );
    await notifier.selectInteraction(
      MovieInteractionFilter.initial.withRange(
        MovieInteractionMetric.heat,
        min: 100,
      ),
    );
    expect(bundle.adapter.requests.last.uri.queryParameters['heat_min'], '100');
  });

  test('互动数来源不可用时忽略热度排序和范围', () async {
    final local = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        statsFeaturesEnabledProvider.overrideWithValue(false),
      ],
      retry: (_, __) => null,
    );
    addTearDown(local.dispose);
    enqueueMetadata();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/ranking-sources/javdb/boards/censored/items',
      body: _page(items: <Map<String, dynamic>>[_rankedMovie(1)], total: 1),
    );
    local.listen(rankingSummaryProvider(scope), (_, __) {});
    await local.read(rankingSummaryProvider(scope).future);

    for (var i = 0; i < 2; i++) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/ranking-sources/javdb/boards/censored/items',
        body: _page(items: <Map<String, dynamic>>[_rankedMovie(1)], total: 1),
      );
    }
    final notifier = local.read(rankingSummaryProvider(scope).notifier);
    await notifier.selectSort(RankingSortField.heat, SortDirection.desc);
    await notifier.selectInteraction(
      MovieInteractionFilter.initial.withRange(
        MovieInteractionMetric.heat,
        min: 100,
      ),
    );

    final params = bundle.adapter.requests.last.uri.queryParameters;
    expect(params.containsKey('sort'), isFalse);
    expect(params.containsKey('heat_min'), isFalse);
    expect(params.containsKey('heat_max'), isFalse);
  });

  test('媒体变更、订阅广播和单条订阅操作均就地修正榜单条目且保留行', () async {
    await prime();

    container
        .read(movieMediaEventsProvider.notifier)
        .reportChange(
          const MovieMediaChange(
            movieNumber: 'ABC-001',
            canPlay: false,
            isSubscribed: true,
          ),
        );
    container
        .read(movieSubscriptionEventsProvider.notifier)
        .reportChange(movieNumber: 'ABC-001', isSubscribed: true);
    await Future<void>.delayed(Duration.zero);

    var state = container.read(rankingSummaryProvider(scope)).requireValue;
    expect(state.paged.items.single.movie.canPlay, isFalse);
    expect(state.paged.items.single.isSubscribed, isTrue);
    expect(state.paged.total, 1);

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/movies/ABC-001/subscription',
      statusCode: 204,
    );
    final result = await container
        .read(rankingSummaryProvider(scope).notifier)
        .toggleSubscription('ABC-001');
    expect(result.status.name, 'unsubscribed');
    state = container.read(rankingSummaryProvider(scope)).requireValue;
    expect(state.paged.items.single.isSubscribed, isFalse);
    expect(bundle.adapter.requests, hasLength(4));
  });

  test('榜单条目保留观看进度与影片基础字段并在订阅更新后保持不变', () async {
    await prime(
      items: <Map<String, dynamic>>[
        <String, dynamic>{
          ..._rankedMovie(1),
          'id': 42,
          'series_id': 7,
          'series_name': 'Series 7',
          'watch_progress': <String, dynamic>{
            'media_id': 9,
            'position_seconds': 1800,
            'duration_seconds': 3600,
            'last_watched_at': '2026-12-01T10:00:00Z',
            'finished': false,
          },
        },
      ],
    );

    var item = container
        .read(rankingSummaryProvider(scope))
        .requireValue
        .paged
        .items
        .single;
    expect(item.rank, 1);
    expect(item.movie.id, 42);
    expect(item.movie.seriesId, 7);
    expect(item.movie.seriesName, 'Series 7');
    expect(item.movie.watchProgress?.mediaId, 9);
    expect(item.movie.watchProgress?.positionSeconds, 1800);
    expect(item.movie.watchProgress?.durationSeconds, 3600);
    expect(item.movie.watchProgress?.finished, isFalse);
    expect(item.movie.watchProgress?.ratio, 0.5);

    container
        .read(movieSubscriptionEventsProvider.notifier)
        .reportChange(movieNumber: 'ABC-001', isSubscribed: true);
    await Future<void>.delayed(Duration.zero);

    item = container
        .read(rankingSummaryProvider(scope))
        .requireValue
        .paged
        .items
        .single;
    expect(item.isSubscribed, isTrue);
    expect(item.movie.watchProgress?.positionSeconds, 1800);
  });
}

Map<String, dynamic> _page({
  required List<Map<String, dynamic>> items,
  required int total,
}) => <String, dynamic>{
  'items': items,
  'page': 1,
  'page_size': 24,
  'total': total,
};

Map<String, dynamic> _rankedMovie(int rank) => <String, dynamic>{
  'rank': rank,
  'movie_number': 'ABC-${rank.toString().padLeft(3, '0')}',
  'title': 'Movie $rank',
  'cover_image': null,
  'release_date': '2024-01-02',
  'duration_minutes': 120,
  'heat': 1,
  'is_subscribed': false,
  'can_play': true,
};
