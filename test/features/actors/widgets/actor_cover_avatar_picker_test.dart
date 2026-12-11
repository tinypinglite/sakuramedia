import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_cover_avatar_picker.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

Future<Uint8List> _encodeTestPng(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFD84C57),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _encodeQuadrantPng(int width, int height) async {
  final halfW = width / 2;
  final halfH = height / 2;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, halfW, halfH),
    Paint()..color = const Color(0xFF2563EB),
  );
  canvas.drawRect(
    Rect.fromLTWH(halfW, 0, halfW, halfH),
    Paint()..color = const Color(0xFFDC2626),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, halfH, halfW, halfH),
    Paint()..color = const Color(0xFF16A34A),
  );
  canvas.drawRect(
    Rect.fromLTWH(halfW, halfH, halfW, halfH),
    Paint()..color = const Color(0xFFEAB308),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _encodeTopBottomPng(int width, int height) async {
  final halfH = height / 2;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), halfH),
    Paint()..color = const Color(0xFFDC2626),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, halfH, width.toDouble(), halfH),
    Paint()..color = const Color(0xFF2563EB),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Color> _sampleCenterColor(Uint8List pngBytes) async {
  final codec = await ui.instantiateImageCodec(pngBytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final cx = image.width ~/ 2;
  final cy = image.height ~/ 2;
  final offset = (cy * image.width + cx) * 4;
  final bytes = data!.buffer.asUint8List();
  final color = Color.fromARGB(
    bytes[offset + 3],
    bytes[offset],
    bytes[offset + 1],
    bytes[offset + 2],
  );
  image.dispose();
  return color;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late MoviesApi moviesApi;

  setUp(() async {
    debugRemoteImageOverrides.clear();
    bundle = await createTestApiBundle();
    moviesApi = MoviesApi(apiClient: bundle.apiClient);
  });

  tearDown(() {
    debugRemoteImageOverrides.clear();
    bundle.dispose();
  });

  testWidgets('单人封面优先排前，选择封面后可导出 0.7 比例头像 PNG', (tester) async {
    final coverBytes = await tester.runAsync(() => _encodeTestPng(160, 108));
    debugRemoteImageOverrides['https://api.example.com/files/images/multi.jpg'] =
        MemoryImage(coverBytes!);
    debugRemoteImageOverrides['https://api.example.com/files/images/solo.jpg'] =
        MemoryImage(coverBytes);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 11,
            'movie_number': 'MULTI-001',
            'title': '多人作品',
            'cover_image': <String, dynamic>{
              'id': 1,
              'origin': '/files/images/multi.jpg',
            },
            'duration_minutes': 120,
            'is_collection': false,
            'is_subscribed': false,
            'actor_names': <String>['女优甲', '女优乙'],
          },
          <String, dynamic>{
            'id': 12,
            'movie_number': 'SOLO-001',
            'title': '单人作品',
            'cover_image': <String, dynamic>{
              'id': 2,
              'origin': '/files/images/solo.jpg',
            },
            'duration_minutes': 120,
            'is_collection': false,
            'is_subscribed': false,
            'actor_names': <String>['女优甲'],
          },
        ],
        'page': 1,
        'page_size': 60,
        'total': 2,
      },
    );

    PickedFileWithBytes? result;
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () async {
              result = await showActorCoverAvatarPicker(
                context,
                actorId: 1,
                moviesApi: moviesApi,
                fetchBytes: (_) async => coverBytes,
              );
            },
            child: const Text('打开'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('SOLO-001'), findsOneWidget);
    expect(find.text('MULTI-001'), findsOneWidget);
    expect(find.text('单人'), findsOneWidget);
    // 单人封面排在多人封面左侧前面。
    expect(
      tester.getTopLeft(find.text('SOLO-001')).dx,
      lessThan(tester.getTopLeft(find.text('MULTI-001')).dx),
    );

    await tester.tap(find.text('SOLO-001'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('使用此裁剪'), findsOneWidget);
    await tester.runAsync(() async {
      // 触发确认裁切并等待 ui.PictureRecorder 异步导出完成。
      await tester.tap(find.text('使用此裁剪'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.fileName, 'SOLO-001-avatar.png');
    expect(result!.bytes, isNotEmpty);

    final cropped = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(result!.bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    });
    expect(cropped!.width / cropped.height, closeTo(0.7, 0.02));
    cropped.dispose();
  });

  testWidgets('横版封面裁切区域支持上下与左右自由移动', (tester) async {
    final coverBytes = await tester.runAsync(
      () => _encodeQuadrantPng(240, 160),
    );
    debugRemoteImageOverrides['https://api.example.com/files/images/quad.jpg'] =
        MemoryImage(coverBytes!);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 21,
            'movie_number': 'QUAD-001',
            'title': '四象限测试封面',
            'cover_image': <String, dynamic>{
              'id': 1,
              'origin': '/files/images/quad.jpg',
            },
            'duration_minutes': 120,
            'is_collection': false,
            'is_subscribed': false,
            'actor_names': <String>['女优甲'],
          },
        ],
        'page': 1,
        'page_size': 60,
        'total': 1,
      },
    );

    Future<PickedFileWithBytes?> openAndSelect(
      Future<void> Function() interact,
    ) async {
      PickedFileWithBytes? result;
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () async {
                result = await showActorCoverAvatarPicker(
                  context,
                  actorId: 1,
                  moviesApi: moviesApi,
                  fetchBytes: (_) async => coverBytes,
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QUAD-001'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await interact();

      await tester.runAsync(() async {
        await tester.tap(find.text('使用此裁剪'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      return result;
    }

    // 1. 先放大到 3.0 倍（让选区完整落入单个象限），再向下拖动到右下黄色象限。
    final bottomRight = await openAndSelect(() async {
      final slider = find.byType(Slider);
      final sliderRect = tester.getRect(slider);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.7, sliderRect.center.dy),
      );
      await tester.pumpAndSettle();
      final canvasFinder = find.descendant(
        of: find.byType(ActorCoverAvatarPicker),
        matching: find.byType(CustomPaint),
      );
      await tester.drag(canvasFinder, const Offset(0, 180));
      await tester.pumpAndSettle();
    });
    expect(bottomRight, isNotNull);
    final bottomRightColor = await tester.runAsync(
      () => _sampleCenterColor(bottomRight!.bytes),
    );
    expect(bottomRightColor, const Color(0xFFEAB308));

    // 2. 向上并向左拖动到左上蓝色象限，验证水平与垂直双向移动均生效。
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 21,
            'movie_number': 'QUAD-001',
            'title': '四象限测试封面',
            'cover_image': <String, dynamic>{
              'id': 1,
              'origin': '/files/images/quad.jpg',
            },
            'duration_minutes': 120,
            'is_collection': false,
            'is_subscribed': false,
            'actor_names': <String>['女优甲'],
          },
        ],
        'page': 1,
        'page_size': 60,
        'total': 1,
      },
    );
    final topLeft = await openAndSelect(() async {
      final slider = find.byType(Slider);
      final sliderRect = tester.getRect(slider);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.7, sliderRect.center.dy),
      );
      await tester.pumpAndSettle();
      final canvasFinder = find.descendant(
        of: find.byType(ActorCoverAvatarPicker),
        matching: find.byType(CustomPaint),
      );
      await tester.drag(canvasFinder, const Offset(-320, -180));
      await tester.pumpAndSettle();
    });
    expect(topLeft, isNotNull);
    final topLeftColor = await tester.runAsync(
      () => _sampleCenterColor(topLeft!.bytes),
    );
    expect(topLeftColor, const Color(0xFF2563EB));
  });

  testWidgets('默认缩放下不调滑块也能直接上下移动裁切区域', (tester) async {
    final coverBytes = await tester.runAsync(
      () => _encodeTopBottomPng(240, 160),
    );
    debugRemoteImageOverrides['https://api.example.com/files/images/tb.jpg'] =
        MemoryImage(coverBytes!);

    Future<PickedFileWithBytes?> openAndDrag(Offset delta) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 22,
              'movie_number': 'TB-001',
              'title': '上下分色测试封面',
              'cover_image': <String, dynamic>{
                'id': 1,
                'origin': '/files/images/tb.jpg',
              },
              'duration_minutes': 120,
              'is_collection': false,
              'is_subscribed': false,
              'actor_names': <String>['女优甲'],
            },
          ],
          'page': 1,
          'page_size': 60,
          'total': 1,
        },
      );
      PickedFileWithBytes? result;
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        home: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () async {
                result = await showActorCoverAvatarPicker(
                  context,
                  actorId: 1,
                  moviesApi: moviesApi,
                  fetchBytes: (_) async => coverBytes,
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TB-001'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      final canvasFinder = find.descendant(
        of: find.byType(ActorCoverAvatarPicker),
        matching: find.byType(CustomPaint),
      );
      await tester.drag(canvasFinder, delta);
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(find.text('使用此裁剪'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      return result;
    }

    final topResult = await openAndDrag(const Offset(0, -160));
    expect(topResult, isNotNull);
    final topColor = await tester.runAsync(
      () => _sampleCenterColor(topResult!.bytes),
    );
    expect(topColor, const Color(0xFFDC2626));

    final bottomResult = await openAndDrag(const Offset(0, 160));
    expect(bottomResult, isNotNull);
    final bottomColor = await tester.runAsync(
      () => _sampleCenterColor(bottomResult!.bytes),
    );
    expect(bottomColor, const Color(0xFF2563EB));
  });
}
