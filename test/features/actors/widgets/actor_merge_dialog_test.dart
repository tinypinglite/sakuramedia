import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';
import 'package:sakuramedia/features/actors/widgets/actor_merge_dialog.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ActorsApi actorsApi;
  late RecentViewsApi recentViewsApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    actorsApi = ActorsApi(apiClient: bundle.apiClient);
    recentViewsApi = RecentViewsApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  ActorDetailDto buildDetail(int id, String name, {int movieCount = 2}) {
    return ActorDetailDto.fromJson(<String, dynamic>{
      'id': id,
      'name': name,
      'alias_name': name,
      'display_name': name,
      'profile_image': null,
      'is_subscribed': false,
      'movie_count': movieCount,
      'gender': 1,
      'mutation_revision': 0,
    });
  }

  testWidgets('打开详情合并弹窗自动推荐疑似重复与最近浏览，且支持切换保留方方向', (tester) async {
    bundle.adapter
      ..enqueueJson(
        method: 'GET',
        path: '/actors/1/merge-candidates',
        body: <Map<String, dynamic>>[
          <String, dynamic>{
            'actor': <String, dynamic>{
              'id': 2,
              'name': '三上悠亚',
              'alias_name': '三上悠亚 / 三上悠亜',
              'display_name': '三上悠亚',
              'profile_image': null,
              'is_subscribed': true,
              'movie_count': 20,
            },
            'reasons': <String>['gfriends_alias'],
          },
        ],
      )
      ..enqueueJson(
        method: 'GET',
        path: '/view-history',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'entity_type': 'actor',
              'viewed_at': '2026-12-10T10:00:00Z',
              'actor': <String, dynamic>{
                'id': 3,
                'name': '最近看过的演员',
                'alias_name': '最近看过的演员',
                'display_name': '最近看过的演员',
                'profile_image': null,
                'is_subscribed': false,
                'movie_count': 5,
              },
            },
          ],
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/actors/2/merge',
        body: <String, dynamic>{
          'id': 2,
          'name': '三上悠亚',
          'alias_name': '三上悠亚 / 三上悠亜 / 鬼头桃菜',
          'display_name': '三上悠亚',
          'profile_image': null,
          'is_subscribed': true,
          'movie_count': 22,
          'gender': 1,
          'mutation_revision': 1,
        },
      );

    ActorMergeResult? result;
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () async {
              result = await showActorMergeDialog(
                context,
                actor: buildDetail(1, '鬼头桃菜', movieCount: 2),
                api: actorsApi,
                recentViewsApi: recentViewsApi,
              );
            },
            child: const Text('打开合并'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开合并'));
    await tester.pumpAndSettle();

    expect(find.text('疑似同一人'), findsOneWidget);
    expect(find.text('三上悠亚'), findsOneWidget);
    expect(find.textContaining('GFriends 同人别名'), findsOneWidget);
    expect(find.text('最近浏览'), findsOneWidget);
    expect(find.text('最近看过的演员'), findsOneWidget);

    // 勾选推荐演员 #2 加入合并参与方，再点击参与方列表里的 #2 切换为主保留方。
    await tester.tap(find.text('三上悠亚'));
    await tester.pumpAndSettle();
    expect(find.text('选择保留主记录'), findsOneWidget);

    await tester.tap(find.text('三上悠亚').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('保留「三上悠亚」，并入 1 位演员（鬼头桃菜）'), findsOneWidget);

    await tester.tap(find.text('合并 1 位女优'));
    await tester.pumpAndSettle();

    final mergeReq = bundle.adapter.requests.firstWhere(
      (req) => req.method == 'POST',
    );
    expect(mergeReq.path, '/actors/2/merge');
    expect(mergeReq.body, <String, dynamic>{
      'source_actor_ids': <int>[1],
    });
    expect(result?.actor.summary.id, 2);
    expect(result?.sourceActorIds, <int>[1]);
  });

  testWidgets('列表多选直连合并免搜索并自动预选最优保留方', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/actors/2/merge',
      body: <String, dynamic>{
        'id': 2,
        'name': '大号演员',
        'alias_name': '大号演员 / 小号演员',
        'display_name': '大号演员',
        'profile_image': null,
        'is_subscribed': true,
        'movie_count': 18,
        'gender': 1,
        'mutation_revision': 1,
      },
    );

    final selected = <ActorListItemDto>[
      ActorListItemDto.fromJson(<String, dynamic>{
        'id': 1,
        'name': '小号演员',
        'alias_name': '小号演员',
        'display_name': '小号演员',
        'profile_image': null,
        'is_subscribed': false,
        'movie_count': 3,
      }),
      ActorListItemDto.fromJson(<String, dynamic>{
        'id': 2,
        'name': '大号演员',
        'alias_name': '大号演员',
        'display_name': '大号演员',
        'profile_image': null,
        'is_subscribed': true,
        'movie_count': 15,
      }),
    ];

    ActorMergeResult? result;
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () async {
              result = await showActorMergeSelectionDialog(
                context,
                selectedActors: selected,
                api: actorsApi,
              );
            },
            child: const Text('多选合并'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('多选合并'));
    await tester.pumpAndSettle();

    // 不出现搜索框，自动选中已订阅/片数最多的 #2 作为保留方。
    expect(find.byType(TextFormField), findsNothing);
    expect(find.textContaining('保留「大号演员」，并入 1 位演员（小号演员）'), findsOneWidget);

    await tester.tap(find.text('合并 1 位女优'));
    await tester.pumpAndSettle();

    final mergeReq = bundle.adapter.requests.single;
    expect(mergeReq.path, '/actors/2/merge');
    expect(mergeReq.body, <String, dynamic>{
      'source_actor_ids': <int>[1],
    });
    expect(result?.actor.summary.id, 2);
  });
}
