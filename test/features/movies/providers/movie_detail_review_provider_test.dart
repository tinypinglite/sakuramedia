import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_review_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test('首屏失败后 reload 恢复，再切换排序仍能发出请求并完成更新', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001/reviews',
      statusCode: 500,
    );
    final provider = movieDetailReviewProvider('ABC-001');
    container.listen(provider, (_, _) {});
    await expectLater(container.read(provider.future), throwsA(anything));

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001/reviews',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'score': 5,
          'content': '最热评论',
          'username': 'alice',
        },
      ],
    );
    await container.read(provider.notifier).reload();
    expect(
      container.read(provider).requireValue.paged.items.single.content,
      '最热评论',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-001/reviews',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 2,
          'score': 4,
          'content': '最新评论',
          'username': 'bob',
        },
      ],
    );
    await container.read(provider.notifier).setSort(MovieReviewSort.recently);

    final sorted = container.read(provider).requireValue;
    expect(sorted.sort, MovieReviewSort.recently);
    expect(sorted.paged.filterUpdate.isIdle, isTrue);
    expect(sorted.paged.items.single.content, '最新评论');
    expect(
      bundle.adapter.requests.last.uri.queryParameters['sort'],
      MovieReviewSort.recently.apiValue,
    );
  });

  test('无 total 评论分页：满页继续翻页、失败保留重试、不足一页结束', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-002/reviews',
      body: <Map<String, dynamic>>[
        for (var i = 1; i <= 20; i++)
          <String, dynamic>{
            'id': i,
            'score': 5,
            'content': '评论 $i',
            'username': 'u$i',
          },
      ],
    );
    final provider = movieDetailReviewProvider('ABC-002');
    container.listen(provider, (_, _) {});
    final first = await container.read(provider.future);
    expect(first.paged.items, hasLength(20));
    expect(first.paged.hasMore, isTrue);
    expect(first.paged.canAutoLoadMore, isTrue);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-002/reviews',
      statusCode: 500,
    );
    await container.read(provider.notifier).loadMore();
    final failed = container.read(provider).requireValue;
    expect(failed.paged.hasMore, isTrue);
    expect(failed.paged.loadMoreErrorMessage, isNotNull);
    expect(failed.paged.canAutoLoadMore, isFalse);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/ABC-002/reviews',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 21,
          'score': 4,
          'content': '尾页评论',
          'username': 'u21',
        },
      ],
    );
    await container.read(provider.notifier).loadMore();
    final done = container.read(provider).requireValue;
    expect(done.paged.items, hasLength(21));
    expect(done.paged.hasMore, isFalse);
    expect(done.paged.loadMoreErrorMessage, isNull);
  });
}
