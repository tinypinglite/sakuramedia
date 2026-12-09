import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/pages/download_tasks_page.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  void enqueueDownloadTasksInitial() {
    for (var i = 0; i < 2; i++) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/download-tasks',
        body: const <String, dynamic>{
          'items': <Map<String, dynamic>>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
    }
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': '115-main',
          'library_id': 10,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>[
            'magnet',
            'torrent',
            'ed2k',
            'http',
          ],
        },
        <String, dynamic>{
          'id': 2,
          'name': 'qb-local',
          'library_id': 11,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>['magnet', 'torrent'],
        },
      ],
    );
  }

  void enqueueResourceClientsAndLibraries() {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': '115-main',
          'library_id': 10,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>[
            'magnet',
            'torrent',
            'ed2k',
            'http',
          ],
        },
        <String, dynamic>{
          'id': 2,
          'name': 'qb-local',
          'library_id': 11,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>['magnet', 'torrent'],
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 10,
          'name': '115 网盘',
          'provider_key': 'cloud115',
          'provider_config': <String, dynamic>{},
        },
        <String, dynamic>{
          'id': 11,
          'name': '本地硬盘',
          'provider_key': 'local',
          'provider_config': <String, dynamic>{},
        },
      ],
    );
  }

  void enqueueResourcePage(List<Map<String, dynamic>> items) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-resources',
      body: <String, dynamic>{
        'items': items,
        'page': 1,
        'page_size': 20,
        'total': items.length,
        'protocol_counts': const <String, int>{
          'ed2k': 1,
          'magnet': 0,
          'torrent_magnet': 1,
          'http': 0,
        },
        'available_indexers': const <String>['M-Team', 'manual'],
        'has_deleted_clients': false,
      },
    );
  }

  testWidgets(
    'switches to resource library tab, filters by protocol, and opens redownload dialog',
    (tester) async {
      enqueueDownloadTasksInitial();
      await pumpWithProviders(
        tester,
        home: const DesktopDownloadTasksPage(),
        bundle: bundle,
        mobile: false,
      );
      await tester.pumpAndSettle();

      // 初始停留在「下载任务」Tab，不会提前请求资源库接口。
      expect(
        bundle.adapter.requests.where(
          (req) => req.path == '/download-resources',
        ),
        isEmpty,
      );

      enqueueResourceClientsAndLibraries();
      enqueueResourcePage(<Map<String, dynamic>>[
        <String, dynamic>{
          'record_id': 101,
          'resource_key': 'ed2k:0123456789abcdef0123456789abcdef:1024',
          'media_kind': 'jav',
          'movie_number': 'SSIS-001',
          'title': 'SSIS-001 LTX',
          'release_title': 'SSIS-001 LTX 破解版',
          'protocol': 'ed2k',
          'source_uri':
              'ed2k://|file|SSIS-001.mp4|1024|0123456789abcdef0123456789abcdef|/',
          'redownload_uri':
              'ed2k://|file|SSIS-001.mp4|1024|0123456789abcdef0123456789abcdef|/',
          'redownload_source_kind': 'ed2k',
          'indexer_names': const <String>['manual'],
          'client_ids': const <int>[1],
          'latest_client_id': 1,
          'latest_client_name': '115-main',
          'latest_library_name': '115 网盘',
          'latest_state': 'submitted',
          'availability': 'missing',
          'available_library_names': const <String>[],
          'is_blacklisted': false,
          'last_submitted_at': '2026-12-10T08:00:00Z',
        },
        <String, dynamic>{
          'record_id': 102,
          'resource_key': 'bt:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'media_kind': 'jav',
          'movie_number': 'SSIS-002',
          'title': 'SSIS-002 4K',
          'release_title': 'SSIS-002.4K.MTeam',
          'protocol': 'torrent_magnet',
          'source_uri': 'https://pt.example.com/102.torrent',
          'redownload_uri':
              'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'redownload_source_kind': 'magnet',
          'info_hash': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'indexer_names': const <String>['M-Team'],
          'client_ids': const <int>[2],
          'latest_client_id': 2,
          'latest_client_name': 'qb-local',
          'latest_library_name': '本地硬盘',
          'latest_state': 'submitted',
          'availability': 'missing',
          'available_library_names': const <String>[],
          'is_blacklisted': false,
          'last_submitted_at': '2026-12-10T08:05:00Z',
        },
      ]);

      await tester.tap(find.byKey(const Key('download-tab-resources')));
      await tester.pumpAndSettle();

      expect(find.text('SSIS-001'), findsOneWidget);
      expect(find.text('SSIS-002'), findsOneWidget);
      expect(find.text('M-Team'), findsOneWidget);
      expect(find.text('种子转磁力 (1)'), findsOneWidget);

      // 点击协议芯片筛选「种子转磁力」
      enqueueResourcePage(<Map<String, dynamic>>[
        <String, dynamic>{
          'record_id': 102,
          'resource_key': 'bt:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'media_kind': 'jav',
          'movie_number': 'SSIS-002',
          'title': 'SSIS-002 4K',
          'release_title': 'SSIS-002.4K.MTeam',
          'protocol': 'torrent_magnet',
          'source_uri': 'https://pt.example.com/102.torrent',
          'redownload_uri':
              'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'redownload_source_kind': 'magnet',
          'info_hash': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'indexer_names': const <String>['M-Team'],
          'client_ids': const <int>[2],
          'latest_client_id': 2,
          'latest_client_name': 'qb-local',
          'latest_library_name': '本地硬盘',
          'latest_state': 'submitted',
          'availability': 'missing',
          'available_library_names': const <String>[],
          'is_blacklisted': false,
          'last_submitted_at': '2026-12-10T08:05:00Z',
        },
      ]);
      await tester.tap(find.text('种子转磁力 (1)'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final lastResourceReq = bundle.adapter.requests.lastWhere(
        (req) => req.path == '/download-resources',
      );
      expect(lastResourceReq.uri.queryParametersAll['protocol'], <String>[
        'torrent_magnet',
      ]);
      expect(find.text('SSIS-001'), findsNothing);
      expect(find.text('SSIS-002'), findsOneWidget);

      // 打开单条重投弹窗，确认默认选中旧下载器并提示旧任务清理语义
      await tester.tap(find.byTooltip('重新下载'));
      await tester.pumpAndSettle();
      final modal = find.byKey(const Key('download-resource-redownload-modal'));
      expect(find.text('重新提交下载'), findsOneWidget);
      expect(
        find.descendant(of: modal, matching: find.text('qb-local · 本地硬盘')),
        findsOneWidget,
      );
      expect(find.textContaining('曾使用过的下载器'), findsOneWidget);

      // 提交重投
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/download-resources/102/redownload',
        statusCode: 201,
        body: const <String, dynamic>{
          'task': <String, dynamic>{
            'id': 777,
            'client_id': 2,
            'movie_number': 'SSIS-002',
            'name': 'SSIS-002',
            'remote_id': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
            'state': 'queued',
            'progress': 0.0,
            'import_status': 'pending',
            'created_at': '2026-12-10T08:10:00Z',
            'updated_at': '2026-12-10T08:10:00Z',
          },
          'created': true,
        },
      );
      enqueueResourceClientsAndLibraries();
      enqueueResourcePage(const <Map<String, dynamic>>[]);
      enqueueDownloadTasksInitial();

      await tester.tap(find.text('开始下载'));
      await tester.pumpAndSettle();

      final postReq = bundle.adapter.requests.firstWhere(
        (req) => req.path == '/download-resources/102/redownload',
      );
      expect(postReq.body, <String, dynamic>{'client_id': 2});

      // 重投 invalidate downloadTaskCenterProvider 后切回「下载任务」Tab，
      // 应自动绑定新 controller 恢复轮询而不落到已销毁 Notifier 上。
      final taskRequestsBeforeSwitchBack = bundle.adapter.requests
          .where((req) => req.path == '/download-tasks')
          .length;
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/download-tasks',
        body: const <String, dynamic>{
          'items': <Map<String, dynamic>>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
      );
      await tester.tap(find.byKey(const Key('download-tab-tasks')));
      await tester.pumpAndSettle();
      expect(
        bundle.adapter.requests
            .where((req) => req.path == '/download-tasks')
            .length,
        greaterThan(taskRequestsBeforeSwitchBack),
      );
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'multi-select opens batch redownload modal with custom interval and preview summary',
    (tester) async {
      enqueueDownloadTasksInitial();
      await pumpWithProviders(
        tester,
        home: const DesktopDownloadTasksPage(),
        bundle: bundle,
        mobile: false,
      );
      await tester.pumpAndSettle();

      enqueueResourceClientsAndLibraries();
      enqueueResourcePage(<Map<String, dynamic>>[
        <String, dynamic>{
          'record_id': 201,
          'resource_key': 'ed2k:0123456789abcdef0123456789abcdef:1024',
          'media_kind': 'jav',
          'movie_number': 'ABP-001',
          'title': 'ABP-001 ed2k',
          'protocol': 'ed2k',
          'source_uri':
              'ed2k://|file|ABP-001.mp4|1024|0123456789abcdef0123456789abcdef|/',
          'redownload_uri':
              'ed2k://|file|ABP-001.mp4|1024|0123456789abcdef0123456789abcdef|/',
          'redownload_source_kind': 'ed2k',
          'indexer_names': const <String>['manual'],
          'client_ids': const <int>[1],
          'latest_client_id': 1,
          'latest_client_name': '115-main',
          'latest_library_name': '115 网盘',
          'latest_state': 'submitted',
          'availability': 'missing',
          'available_library_names': const <String>[],
          'is_blacklisted': false,
          'last_submitted_at': '2026-12-10T08:00:00Z',
        },
        <String, dynamic>{
          'record_id': 202,
          'resource_key': 'bt:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'media_kind': 'jav',
          'movie_number': 'ABP-002',
          'title': 'ABP-002 magnet',
          'protocol': 'magnet',
          'source_uri':
              'magnet:?xt=urn:btih:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'redownload_uri':
              'magnet:?xt=urn:btih:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'redownload_source_kind': 'magnet',
          'info_hash': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'indexer_names': const <String>['Sukebei'],
          'client_ids': const <int>[1],
          'latest_client_id': 1,
          'latest_client_name': '115-main',
          'latest_library_name': '115 网盘',
          'latest_state': 'submitted',
          'availability': 'available',
          'available_library_names': const <String>['115 网盘'],
          'is_blacklisted': false,
          'last_submitted_at': '2026-12-10T08:01:00Z',
        },
      ]);

      await tester.tap(find.byKey(const Key('download-tab-resources')));
      await tester.pumpAndSettle();

      // 进入多选并全选两条
      await tester.tap(find.text('选择'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('全选（2）'));
      await tester.pumpAndSettle();

      // 点击批量重下打开弹窗
      await tester.tap(find.text('批量重下 (2)'));
      await tester.pumpAndSettle();

      final batchModal = find.byKey(
        const Key('download-resource-batch-redownload-modal'),
      );
      expect(find.text('批量重新下载 (2 项)'), findsOneWidget);
      // 115 默认支持 ed2k + magnet，勾选「跳过已有可用媒体」后预计提交 1 项（跳过已有媒体 1 项）
      expect(
        find.text('预计提交 1 项（已选 2 · 协议不兼容 0 · 已有媒体 1 · 已拉黑 0）'),
        findsOneWidget,
      );
      // 切换到 qb-local（不支持 ed2k），预计提交变为 0（协议不兼容 1 · 已有媒体 1）
      await tester.tap(
        find.descendant(of: batchModal, matching: find.text('qb-local · 本地硬盘')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('预计提交 0 项（已选 2 · 协议不兼容 1 · 已有媒体 1 · 已拉黑 0）'),
        findsOneWidget,
      );

      // 切回 115-main，取消勾选跳过已有媒体，填写间隔 10 秒
      await tester.tap(
        find.descendant(
          of: batchModal,
          matching: find.text('115-main · 115 网盘'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('跳过已有可用媒体的影片'));
      await tester.pumpAndSettle();
      expect(
        find.text('预计提交 2 项（已选 2 · 协议不兼容 0 · 已有媒体 0 · 已拉黑 0）'),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(of: batchModal, matching: find.byType(EditableText)),
        '10',
      );
      await tester.pumpAndSettle();

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/download-resources/redownload-batch',
        statusCode: 202,
        body: const <String, dynamic>{
          'task_run_id': 88,
          'task_key': 'download_resource_batch_redownload',
          'state': 'pending',
        },
      );
      enqueueDownloadTasksInitial();
      await tester.tap(find.text('开始下载'));
      await tester.pumpAndSettle();

      final batchReq = bundle.adapter.requests.firstWhere(
        (req) => req.path == '/download-resources/redownload-batch',
      );
      expect(batchReq.body, <String, dynamic>{
        'record_ids': <int>[201, 202],
        'client_id': 1,
        'submit_interval_seconds': 10,
        'skip_existing_media': false,
      });
      expect(find.text('批量重新下载 (2 项)'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
    },
  );
}
