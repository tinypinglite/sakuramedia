import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  const scope = 'desktop:actors:list';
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

  Future<void> prime(List<Map<String, dynamic>> items, {int? total}) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _page(items: items, total: total ?? items.length),
    );
    container.listen(actorSummaryProvider(scope), (_, __) {});
    return container.read(actorSummaryProvider(scope).future);
  }

  test('默认加载与搜索关键词相关度省略默认 sort', () async {
    await prime(<Map<String, dynamic>>[_actor(1)]);
    final initial = bundle.adapter.requests.single;
    expect(initial.path, '/actors');
    expect(
      initial.uri.queryParameters,
      allOf([
        containsPair('page_size', '24'),
        containsPair('subscription_status', 'subscribed'),
        containsPair('gender', 'all'),
        containsPair('sort', 'subscribed_at:desc'),
      ]),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _page(items: <Map<String, dynamic>>[_actor(2)], total: 1),
    );
    await container
        .read(actorSummaryProvider(scope).notifier)
        .applyFilter(const ActorFilterState(query: '三上'));

    final query = bundle.adapter.requests.last.uri.queryParameters;
    expect(query['query'], '三上');
    expect(query.containsKey('sort'), isFalse);
  });

  test('订阅广播在已订阅和全部筛选下就地翻态且保留行', () async {
    await prime(<Map<String, dynamic>>[_actor(1), _actor(2)], total: 2);

    container
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(actorId: 2, isSubscribed: false);
    await _settle();

    var state = container.read(actorSummaryProvider(scope)).requireValue;
    expect(state.paged.items.map((a) => a.id), <int>[1, 2]);
    expect(state.paged.items.last.isSubscribed, isFalse);
    expect(state.paged.total, 2);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _page(items: <Map<String, dynamic>>[_actor(1)], total: 1),
    );
    await container
        .read(actorSummaryProvider(scope).notifier)
        .applyFilter(
          const ActorFilterState(
            subscriptionStatus: ActorSubscriptionStatus.all,
          ),
        );
    container
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(actorId: 1, isSubscribed: false);
    await _settle();

    state = container.read(actorSummaryProvider(scope)).requireValue;
    expect(state.paged.items.single.isSubscribed, isFalse);
    expect(state.paged.total, 1);
  });

  test('收藏列表外的新女优时重拉已订阅筛选', () async {
    await prime(<Map<String, dynamic>>[_actor(1)], total: 1);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: _page(
        items: <Map<String, dynamic>>[_actor(9), _actor(1)],
        total: 2,
      ),
    );

    container
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(actorId: 9, isSubscribed: true);
    await _waitFor(
      () =>
          container
              .read(actorSummaryProvider(scope))
              .value
              ?.paged
              .items
              .length ==
          2,
    );

    expect(bundle.adapter.requests, hasLength(2));
    expect(
      bundle.adapter.requests.last.uri.queryParameters['subscription_status'],
      'subscribed',
    );
    final state = container.read(actorSummaryProvider(scope)).requireValue;
    expect(state.paged.items.map((a) => a.id), <int>[9, 1]);
    expect(state.paged.total, 2);
  });

  test('演员资料更新就地覆写字段，合并移除广播摘掉条目并同步总数', () async {
    await prime(<Map<String, dynamic>>[_actor(1), _actor(2)], total: 2);

    final updated = ActorListItemDto.fromJson(<String, dynamic>{
      ..._actor(1),
      'display_name': '新的显示名',
      'profile_image': const <String, dynamic>{'id': 10, 'origin': 'large.jpg'},
      'movie_count': 12,
      'age': 28,
      'birthday': '1998-05-03',
      'height_cm': 165,
      'bust_cm': 86,
      'waist_cm': 58,
      'hips_cm': 88,
      'cup': 'E',
    });
    container.read(actorMutationEventsProvider.notifier).reportUpdated(updated);
    await _settle();

    final actor = container
        .read(actorSummaryProvider(scope))
        .requireValue
        .paged
        .items
        .first;
    expect(actor.displayName, '新的显示名');
    expect(actor.profileImage?.origin, 'large.jpg');
    expect(actor.movieCount, 12);
    expect(actor.age, 28);
    expect(actor.birthday, DateTime(1998, 5, 3));
    expect(actor.heightCm, 165);
    expect(actor.cup, 'E');

    container.read(actorRemovalEventsProvider.notifier).reportRemoved(<int>[2]);
    await _settle();
    final state = container.read(actorSummaryProvider(scope)).requireValue;
    expect(state.paged.items.map((a) => a.id), <int>[1]);
    expect(state.paged.total, 1);
  });
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Future<void> _waitFor(bool Function() predicate) async {
  for (var index = 0; index < 50; index++) {
    if (predicate()) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('条件未在预期轮次内满足');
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

Map<String, dynamic> _actor(int id, {bool isSubscribed = true}) =>
    <String, dynamic>{
      'id': id,
      'name': '演员$id',
      'alias_name': '',
      'profile_image': null,
      'is_subscribed': isSubscribed,
    };
