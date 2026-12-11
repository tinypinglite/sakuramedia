import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/features/actors/pages/actors_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/discovery/taste-profile',
      body: const <String, dynamic>{
        'sample_movie_count': 0,
        'subscribed_actresses': <dynamic>[],
        'unsubscribed_actresses': <dynamic>[],
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/actors/filter-options',
      body: const <String, dynamic>{
        'actor_count': 2,
        'as_of_date': '2026-12-12',
        'age': <String, dynamic>{
          'min': null,
          'max': null,
          'populated_count': 0,
        },
        'height_cm': <String, dynamic>{
          'min': null,
          'max': null,
          'populated_count': 0,
        },
        'cups': <dynamic>[],
      },
    );
  });

  tearDown(() => bundle.dispose());

  Map<String, dynamic> actorJson(
    int id,
    String name, {
    int movieCount = 0,
    bool isSubscribed = true,
  }) => <String, dynamic>{
    'id': id,
    'name': name,
    'alias_name': name,
    'display_name': name,
    'profile_image': null,
    'is_subscribed': isSubscribed,
    'movie_count': movieCount,
  };

  testWidgets('桌面端列表多选支持直接合并并移除源卡片', (tester) async {
    bundle.adapter
      ..enqueueJson(
        method: 'GET',
        path: '/actors',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            actorJson(1, '演员甲', movieCount: 2, isSubscribed: true),
            actorJson(2, '演员乙', movieCount: 10, isSubscribed: true),
          ],
          'page': 1,
          'page_size': 24,
          'total': 2,
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/actors/2/merge',
        body: <String, dynamic>{
          ...actorJson(2, '演员乙', movieCount: 12, isSubscribed: true),
          'alias_name': '演员乙 / 演员甲',
          'gender': 1,
          'mutation_revision': 1,
        },
      );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const ActorsPage(mobile: false),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('选择'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('演员甲'));
    await tester.tap(find.text('演员乙'));
    await tester.pumpAndSettle();

    expect(find.text('已选 2 位'), findsOneWidget);
    await tester.tap(find.text('合并'));
    await tester.pumpAndSettle();

    expect(find.text('选择保留主记录'), findsOneWidget);
    await tester.tap(find.text('合并 1 位女优'));
    await tester.pumpAndSettle();

    final mergeReq = bundle.adapter.requests.firstWhere(
      (req) => req.method == 'POST',
    );
    expect(mergeReq.path, '/actors/2/merge');
    expect(mergeReq.body, <String, dynamic>{
      'source_actor_ids': <int>[1],
    });
    expect(find.text('演员甲'), findsNothing);
    expect(find.text('演员乙'), findsOneWidget);
    dismissAllToast();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('多选删除跳过仍关联影片的演员，仅删除 0 影片演员', (tester) async {
    bundle.adapter
      ..enqueueJson(
        method: 'GET',
        path: '/actors',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            actorJson(1, '空演员', movieCount: 0),
            actorJson(2, '有片演员', movieCount: 5),
          ],
          'page': 1,
          'page_size': 24,
          'total': 2,
        },
      )
      ..enqueueJson(method: 'DELETE', path: '/actors/1', statusCode: 204);

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const ActorsPage(mobile: false),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('选择'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('空演员'));
    await tester.tap(find.text('有片演员'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('删除').first);
    await tester.pumpAndSettle();

    expect(find.text('将删除 1 位无关联影片的演员，并跳过 1 位仍有关联影片的演员。'), findsOneWidget);
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();

    expect(bundle.adapter.hitCount('DELETE', '/actors/1'), 1);
    expect(bundle.adapter.hitCount('DELETE', '/actors/2'), 0);
    expect(find.text('空演员'), findsNothing);
    expect(find.text('有片演员'), findsOneWidget);
    dismissAllToast();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('移动端支持进入多选模式并展示底部合并与删除栏', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/actors',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          actorJson(1, '移动甲', movieCount: 1),
          actorJson(2, '移动乙', movieCount: 3),
        ],
        'page': 1,
        'page_size': 24,
        'total': 2,
      },
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: true,
      home: const ActorsPage(mobile: true),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.checklist_rounded));
    await tester.pumpAndSettle();

    expect(find.text('已选 0 位'), findsOneWidget);
    expect(find.text('合并'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
  });
}
