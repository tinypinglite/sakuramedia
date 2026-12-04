import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/features/videos/pages/video_thumbnail_page.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/videos/7',
      body: const <String, dynamic>{
        'id': 7,
        'title': '测试视频',
        'duration_seconds': 120,
        'media_count': 1,
        'can_play': true,
        'media_items': <Map<String, dynamic>>[
          <String, dynamic>{
            'media_id': 77,
            'library_id': 1,
            'path': '/videos/7.mp4',
            'storage_mode': 'hardlink',
            'resolution': '1080p',
            'file_size_bytes': 1024,
            'duration_seconds': 120,
            'valid': true,
          },
        ],
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/77/thumbnails',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'thumbnail_id': 101,
          'media_id': 77,
          'offset_seconds': 10,
          'image': <String, dynamic>{
            'id': 1,
            'origin': '/files/images/thumb-101.webp',
            'small': '/files/images/thumb-101-s.webp',
            'medium': '/files/images/thumb-101-m.webp',
            'large': '/files/images/thumb-101-l.webp',
          },
        },
      ],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets('首次进入视频缩略图页自动发起缩略图请求并结束骨架屏', (tester) async {
    await pumpWithProviders(
      tester,
      bundle: bundle,
      home: const Scaffold(
        body: VideoThumbnailContent(videoId: 7, mobile: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(bundle.adapter.hitCount('GET', '/videos/7'), 1);
    expect(bundle.adapter.hitCount('GET', '/media/77/thumbnails'), 1);
    expect(find.text('测试视频'), findsOneWidget);
    final section = tester.widget<ThumbnailClipSelectionSection>(
      find.byType(ThumbnailClipSelectionSection),
    );
    expect(section.state.isLoading, isFalse);
    expect(section.state.thumbnails.single.thumbnailId, 101);
  });

  testWidgets('媒体缩略图处于 terminal 状态且无缩略图时展示失败重试引导文案', (tester) async {
    final terminalBundle = await createTestApiBundle();
    addTearDown(terminalBundle.dispose);
    terminalBundle.adapter.enqueueJson(
      method: 'GET',
      path: '/videos/8',
      body: const <String, dynamic>{
        'id': 8,
        'title': '失败视频',
        'duration_seconds': 120,
        'media_count': 1,
        'can_play': true,
        'media_items': <Map<String, dynamic>>[
          <String, dynamic>{
            'media_id': 88,
            'library_id': 1,
            'path': '/videos/8.mp4',
            'storage_mode': 'hardlink',
            'resolution': '1080p',
            'file_size_bytes': 1024,
            'duration_seconds': 120,
            'valid': true,
            'thumbnail_generation_state': 'terminal',
          },
        ],
      },
    );
    terminalBundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/88/thumbnails',
      body: const <Map<String, dynamic>>[],
    );

    await pumpWithProviders(
      tester,
      bundle: terminalBundle,
      home: const Scaffold(
        body: VideoThumbnailContent(videoId: 8, mobile: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('该媒体的缩略图生成失败，请前往「媒体管理 → 媒体列表」筛选「生成失败」后重试或重新生成。'),
      findsOneWidget,
    );
  });
}
