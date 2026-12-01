import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, __) => null,
    );
    container.listen(videoMutationEventsProvider, (_, __) {});
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<void> prime(List<Map<String, dynamic>> items) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/videos',
      body: <String, dynamic>{
        'items': items,
        'page': 1,
        'page_size': 24,
        'total': items.length,
      },
    );
    container.listen(videoSummaryProvider(VideoSummaryScope.desktop), (_, __) {});
    return container.read(videoSummaryProvider(VideoSummaryScope.desktop).future);
  }

  test('初始加载默认参数，applyFilter 清空旧页并带上 uncollected 重拉', () async {
    await prime(<Map<String, dynamic>>[_video(1)]);
    final initial = bundle.adapter.requests.single;
    expect(initial.path, '/videos');
    expect(initial.uri.queryParameters['page_size'], '24');
    expect(initial.uri.queryParameters['sort'], 'created_at:desc');
    expect(initial.uri.queryParameters.containsKey('uncollected'), isFalse);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/videos',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[_video(2)],
        'page': 1,
        'page_size': 24,
        'total': 1,
      },
    );
    await container
        .read(videoSummaryProvider(VideoSummaryScope.desktop).notifier)
        .applyFilter(const VideoFilterState(uncollected: true));

    final state = container
        .read(videoSummaryProvider(VideoSummaryScope.desktop))
        .requireValue;
    expect(state.filter.uncollected, isTrue);
    expect(state.paged.items.single.id, 2);
    expect(bundle.adapter.requests.last.uri.queryParameters['uncollected'], 'true');
  });

  test('删除广播就地移除条目，合集成员变更不影响网格', () async {
    await prime(<Map<String, dynamic>>[_video(1), _video(2)]);

    final broadcaster = container.read(videoMutationEventsProvider.notifier);
    broadcaster.reportCollectionMembershipChanged(videoId: 1);
    await Future<void>.delayed(Duration.zero);
    expect(
      container
          .read(videoSummaryProvider(VideoSummaryScope.desktop))
          .requireValue
          .paged
          .items
          .map((item) => item.id),
      <int>[1, 2],
    );

    broadcaster.reportDeleted(1);
    await Future<void>.delayed(Duration.zero);
    final state = container
        .read(videoSummaryProvider(VideoSummaryScope.desktop))
        .requireValue;
    expect(state.paged.items.map((item) => item.id), <int>[2]);
    expect(state.paged.total, 1);
  });
}

Map<String, dynamic> _video(int id) => <String, dynamic>{
  'id': id,
  'title': '视频$id',
  'summary': '',
  'cover_image': null,
  'release_date': null,
  'media_count': 1,
  'can_play': true,
  'created_at': '2026-01-02T03:04:05',
  'updated_at': '2026-01-02T03:04:05',
};
