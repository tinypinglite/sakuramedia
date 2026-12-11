import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/pages/media_library_detail_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  Map<String, dynamic> libraryJson({
    int id = 1,
    String name = '测试媒体库',
    String libraryMode = 'external_scan',
    String contentKind = 'jav',
    String defaultViewMode = 'folders',
    int itemCount = 30,
    int unmatchedCount = 2,
  }) {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'connection_id': 1,
      'connection_name': '本地存储',
      'provider_key': 'local',
      'library_mode': libraryMode,
      'content_kind': contentKind,
      'default_view_mode': defaultViewMode,
      'is_scanning': false,
      'item_count': itemCount,
      'unmatched_count': unmatchedCount,
    };
  }

  Map<String, dynamic> movieJson(String movieNumber, String title) =>
      <String, dynamic>{
        'id': movieNumber.hashCode,
        'movie_number': movieNumber,
        'title': title,
        'duration_minutes': 120,
        'heat': 10,
        'is_subscribed': false,
        'can_play': true,
      };

  Map<String, dynamic> videoJson(int id, String title) => <String, dynamic>{
    'id': id,
    'title': title,
    'duration_seconds': 600,
    'file_size_bytes': 1024,
    'media_count': 1,
    'can_play': true,
  };

  Map<String, dynamic> folderItemJson(int mediaId, String title) =>
      <String, dynamic>{
        'media_id': mediaId,
        'kind': 'video',
        'video_item_id': mediaId,
        'title': title,
        'file_name': '$title.mp4',
        'relative_path': '$title.mp4',
        'folder_path': '',
        'duration_seconds': 300,
        'file_size_bytes': 1024,
        'valid': true,
        'match_status': 'matched',
      };

  Map<String, dynamic> unmatchedJson(int mediaId, String fileName) =>
      <String, dynamic>{
        'media_id': mediaId,
        'library_id': 1,
        'file_name': fileName,
        'relative_path': fileName,
        'folder_path': '',
        'file_size_bytes': 2048,
        'match_status': 'unmatched',
      };

  Future<void> pumpDetailPage(
    WidgetTester tester, {
    int libraryId = 1,
    bool mobile = false,
    String? initialTab,
  }) {
    return pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: mobile,
      home: MediaLibraryDetailPage(
        libraryId: libraryId,
        mobile: mobile,
        initialTab: initialTab,
      ),
    );
  }

  testWidgets(
    'movies tab uses infinite scroll instead of numeric page buttons',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1',
        body: libraryJson(),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'page': 1,
          'page_size': 24,
          'total': 3,
          'items': <Map<String, dynamic>>[
            movieJson('ABC-001', '第一页影片1'),
            movieJson('ABC-002', '第一页影片2'),
          ],
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'page': 2,
          'page_size': 24,
          'total': 3,
          'items': <Map<String, dynamic>>[movieJson('ABC-003', '第二页影片3')],
        },
      );

      await pumpDetailPage(tester);
      await tester.pumpAndSettle();

      expect(find.text('ABC-001'), findsOneWidget);
      expect(find.text('ABC-003'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.text('1 / 2'), findsNothing);
      expect(bundle.adapter.hitCount('GET', '/movies'), 2);
    },
  );

  testWidgets(
    'folders tab appends next page automatically and reloads on folder enter',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1',
        body: libraryJson(contentKind: 'video'),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/folders',
        body: <String, dynamic>{
          'library_id': 1,
          'library_name': '测试媒体库',
          'library_mode': 'external_scan',
          'content_kind': 'video',
          'current_path': '',
          'breadcrumbs': <Map<String, dynamic>>[
            <String, dynamic>{'name': '根目录', 'path': ''},
          ],
          'subfolders': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': '合集A',
              'path': '合集A',
              'item_count': 5,
              'child_folder_count': 0,
            },
          ],
          'items': <String, dynamic>{
            'page': 1,
            'page_size': 40,
            'total': 2,
            'items': <Map<String, dynamic>>[folderItemJson(10, '目录视频1')],
          },
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/folders',
        body: <String, dynamic>{
          'library_id': 1,
          'library_name': '测试媒体库',
          'library_mode': 'external_scan',
          'content_kind': 'video',
          'current_path': '',
          'breadcrumbs': <Map<String, dynamic>>[
            <String, dynamic>{'name': '根目录', 'path': ''},
          ],
          'subfolders': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': '合集A',
              'path': '合集A',
              'item_count': 5,
              'child_folder_count': 0,
            },
          ],
          'items': <String, dynamic>{
            'page': 2,
            'page_size': 40,
            'total': 2,
            'items': <Map<String, dynamic>>[folderItemJson(11, '目录视频2')],
          },
        },
      );

      await pumpDetailPage(tester);
      await tester.pumpAndSettle();

      expect(find.text('目录视频1'), findsOneWidget);
      expect(find.text('目录视频2'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/folders',
        body: <String, dynamic>{
          'library_id': 1,
          'library_name': '测试媒体库',
          'library_mode': 'external_scan',
          'content_kind': 'video',
          'current_path': '合集A',
          'breadcrumbs': <Map<String, dynamic>>[
            <String, dynamic>{'name': '根目录', 'path': ''},
            <String, dynamic>{'name': '合集A', 'path': '合集A'},
          ],
          'subfolders': <Map<String, dynamic>>[],
          'items': <String, dynamic>{
            'page': 1,
            'page_size': 40,
            'total': 1,
            'items': <Map<String, dynamic>>[folderItemJson(12, '子目录视频')],
          },
        },
      );

      await tester.tap(find.text('合集A'));
      await tester.pumpAndSettle();

      expect(find.text('子目录视频'), findsOneWidget);
      expect(
        bundle.adapter.requests.last.uri.queryParameters['path'],
        '合集A',
      );
    },
  );

  testWidgets(
    'unmatched tab appends next page and switches status cleanly',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1',
        body: libraryJson(),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/unmatched',
        body: <String, dynamic>{
          'page': 1,
          'page_size': 20,
          'total': 2,
          'items': <Map<String, dynamic>>[unmatchedJson(101, 'unmatched-1.mp4')],
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/unmatched',
        body: <String, dynamic>{
          'page': 2,
          'page_size': 20,
          'total': 2,
          'items': <Map<String, dynamic>>[unmatchedJson(102, 'unmatched-2.mp4')],
        },
      );

      await pumpDetailPage(tester, initialTab: 'unmatched');
      await tester.pumpAndSettle();

      expect(find.text('unmatched-1.mp4'), findsOneWidget);
      expect(find.text('unmatched-2.mp4'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1/unmatched',
        body: <String, dynamic>{
          'page': 1,
          'page_size': 20,
          'total': 1,
          'items': <Map<String, dynamic>>[unmatchedJson(201, 'ignored-1.mp4')],
        },
      );

      await tester.tap(find.text('已忽略'));
      await tester.pumpAndSettle();

      expect(find.text('ignored-1.mp4'), findsOneWidget);
      expect(
        bundle.adapter.requests.last.uri.queryParameters['status'],
        'ignored',
      );
    },
  );

  testWidgets(
    'flat videos tab shows load-more footer retry on page 2 failure',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1',
        body: libraryJson(contentKind: 'video', defaultViewMode: 'flat'),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/videos',
        body: <String, dynamic>{
          'page': 1,
          'page_size': 24,
          'total': 2,
          'items': <Map<String, dynamic>>[videoJson(1, '平铺视频1')],
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/videos',
        statusCode: 500,
        body: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'server_error',
            'message': '加载失败',
          },
        },
      );

      await pumpDetailPage(tester);
      await tester.pumpAndSettle();

      expect(find.byType(AppPagedLoadMoreFooter), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/videos',
        body: <String, dynamic>{
          'page': 2,
          'page_size': 24,
          'total': 2,
          'items': <Map<String, dynamic>>[videoJson(2, '平铺视频2')],
        },
      );

      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('GET', '/videos'), 3);
      expect(find.byType(AppPagedLoadMoreFooter), findsNothing);
    },
  );

  testWidgets(
    'mobile scrolling near bottom triggers next page load',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries/1',
        body: libraryJson(),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'page': 1,
          'page_size': 24,
          'total': 26,
          'items': <Map<String, dynamic>>[
            for (var i = 1; i <= 24; i++)
              movieJson(
                'ABC-${i.toString().padLeft(3, '0')}',
                '第一页影片$i',
              ),
          ],
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies',
        body: <String, dynamic>{
          'page': 2,
          'page_size': 24,
          'total': 26,
          'items': <Map<String, dynamic>>[
            movieJson('ABC-025', '第二页影片25'),
            movieJson('ABC-026', '第二页影片26'),
          ],
        },
      );

      await pumpDetailPage(tester, mobile: true);
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('GET', '/movies'), 1);

      final scrollable = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(
        find.text('ABC-024'),
        400,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('GET', '/movies'), 2);
      await tester.scrollUntilVisible(
        find.text('ABC-026'),
        400,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('ABC-026'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
    },
  );
}
