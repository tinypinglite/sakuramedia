import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/videos/pages/video_collection_detail_page.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/video-collections/3',
      body: const <String, dynamic>{
        'id': 3,
        'name': '城市夜行',
        'description': '周末连续播放。',
        'item_count': 1,
        'cover_image': null,
        'created_at': '2026-10-01T12:00:00',
        'updated_at': '2026-11-01T12:00:00',
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/video-collections/3/videos',
      body: const <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'position': 0,
            'video': <String, dynamic>{
              'id': 1,
              'title': '视频 1',
              'media_count': 1,
              'can_play': true,
              'cover_width': 720,
              'cover_height': 1080,
              'created_at': '2026-11-01T12:00:00',
              'updated_at': '2026-11-01T12:00:00',
            },
          },
        ],
        'page': 1,
        'page_size': 100,
        'total': 1,
      },
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'mobile collection sort drawer issues desc request after switching from manual sort',
    (tester) async {
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        wrap: (child) => child,
        home: const AppMobileSubpageShell(
          title: '视频合集详情',
          defaultLocation: '/videos',
          currentPath: '/videos/collections/3',
          glassChrome: true,
          autoHideAppBar: false,
          child: VideoCollectionDetailContent(collectionId: 3, mobile: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassSortSection<VideoSortField>), findsOneWidget);

      await tester.tap(find.text('入库时间'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassSortSection<VideoSortField>), findsOneWidget);

      await tester.tap(find.text('降序'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      final sortQueries = bundle.adapter.requests
          .where(
            (r) => r.method == 'GET' && r.path == '/video-collections/3/videos',
          )
          .map((r) => r.uri.queryParameters['sort'])
          .toList();
      expect(sortQueries, <String?>[null, 'created_at:asc', 'created_at:desc']);
      expect(tester.takeException(), isNull);
    },
  );
}
