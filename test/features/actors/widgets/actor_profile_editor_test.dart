import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';
import 'package:sakuramedia/features/actors/widgets/actor_profile_editor.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

Future<Uint8List> _encodeTinyPng() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 8, 8),
    Paint()..color = const Color(0xFFD84C57),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(8, 8);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ActorsApi actorsApi;

  setUp(() async {
    debugRemoteImageOverrides.clear();
    bundle = await createTestApiBundle();
    actorsApi = ActorsApi(apiClient: bundle.apiClient);
  });

  tearDown(() {
    debugRemoteImageOverrides.clear();
    bundle.dispose();
  });

  ActorDetailDto buildDetail({
    int movieCount = 0,
    bool hasProfileImageOverride = false,
  }) {
    return ActorDetailDto.fromJson(<String, dynamic>{
      'id': 1,
      'name': '旧主名',
      'alias_name': '旧主名 / 常用中文名 / 曾用艺名',
      'display_name': '旧主名',
      'profile_image': hasProfileImageOverride
          ? const <String, dynamic>{
              'id': 8,
              'origin': '/files/images/actors/manual/1.webp',
            }
          : null,
      'is_subscribed': false,
      'movie_count': movieCount,
      'gender': 1,
      'has_profile_image_override': hasProfileImageOverride,
      'mutation_revision': 3,
    });
  }

  testWidgets('支持编辑别名标签、将别名设为主名并提交恢复默认头像', (tester) async {
    final avatarBytes = await tester.runAsync(_encodeTinyPng);
    debugRemoteImageOverrides['https://api.example.com/files/images/actors/manual/1.webp'] =
        MemoryImage(avatarBytes!);
    bundle.adapter
      ..enqueueJson(
        method: 'PATCH',
        path: '/actors/1',
        body: <String, dynamic>{
          'id': 1,
          'name': '常用中文名',
          'alias_name': '常用中文名 / 旧主名 / 曾用艺名 / 新别名',
          'display_name': '常用中文名',
          'profile_image': const <String, dynamic>{
            'id': 8,
            'origin': '/files/images/actors/manual/1.webp',
          },
          'is_subscribed': false,
          'movie_count': 2,
          'gender': 1,
          'has_profile_image_override': true,
          'mutation_revision': 3,
        },
      )
      ..enqueueJson(
        method: 'DELETE',
        path: '/actors/1/profile-image',
        body: <String, dynamic>{
          'id': 1,
          'name': '常用中文名',
          'alias_name': '常用中文名 / 旧主名 / 曾用艺名 / 新别名',
          'display_name': '常用中文名',
          'profile_image': null,
          'is_subscribed': false,
          'movie_count': 2,
          'gender': 1,
          'has_profile_image_override': false,
          'mutation_revision': 4,
        },
      );

    ActorProfileEditorResult? result;
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () async {
              result = await showActorProfileEditor(
                context,
                actor: buildDetail(
                  movieCount: 2,
                  hasProfileImageOverride: true,
                ),
                api: actorsApi,
              );
            },
            child: const Text('打开编辑'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开编辑'));
    await tester.pumpAndSettle();

    // 新增一个别名并点击把「常用中文名」设为主名。
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppTextField && widget.hintText == '输入别名，按回车或逗号添加',
      ),
      '新别名',
    );
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('设为主名').first);
    await tester.pumpAndSettle();

    // 点击恢复默认头像（仅暂存待保存，不立即发起 DELETE）。
    await tester.tap(find.text('恢复默认头像'));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('DELETE', '/actors/1/profile-image'), 0);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final patchReq = bundle.adapter.requests.firstWhere(
      (req) => req.method == 'PATCH',
    );
    expect(patchReq.body, <String, dynamic>{
      'expected_revision': 3,
      'name': '常用中文名',
      'alias_name': '旧主名 / 曾用艺名 / 新别名',
    });
    expect(bundle.adapter.hitCount('DELETE', '/actors/1/profile-image'), 1);
    expect(result?.deleted, isFalse);
    expect(result?.actor?.summary.name, '常用中文名');
    expect(result?.actor?.hasProfileImageOverride, isFalse);
  });

  testWidgets('关联影片时禁止删除，0 影片时二次确认可删除演员', (tester) async {
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton(
              onPressed: () => showActorProfileEditor(
                context,
                actor: buildDetail(movieCount: 3),
                api: actorsApi,
              ),
              child: const Text('有影片'),
            ),
            FilledButton(
              onPressed: () async {
                final res = await showActorProfileEditor(
                  context,
                  actor: buildDetail(movieCount: 0),
                  api: actorsApi,
                );
                if (res?.deleted == true && context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('已删除回调')));
                }
              },
              child: const Text('无影片'),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('有影片'));
    await tester.pumpAndSettle();
    expect(find.text('仍有 3 部关联影片，请先从影片中移除后再删除'), findsOneWidget);
    final blockedBtn = find.widgetWithText(FilledButton, '删除演员');
    expect(blockedBtn, findsNothing);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/actors/1',
      statusCode: 204,
    );
    await tester.tap(find.text('无影片'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('删除演员'));
    await tester.tap(find.text('删除演员'));
    await tester.pumpAndSettle();

    expect(find.text('确认删除演员'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(bundle.adapter.hitCount('DELETE', '/actors/1'), 1);
    expect(find.text('已删除回调'), findsOneWidget);
  });
}
