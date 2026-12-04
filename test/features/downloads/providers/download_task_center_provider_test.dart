import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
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

  Future<DownloadTaskCenterState> prime(
    List<Map<String, dynamic>> items, {
    int? total,
  }) {
    _enqueueTaskPage(bundle, items, total: total);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: const <Map<String, dynamic>>[
        {
          'id': 2,
          'name': 'qb-main',
          'library_id': 1,
          'provider_config': {'endpoint': 'http://qb:8080'},
        },
      ],
    );
    return container.read(downloadTaskCenterProvider.future);
  }

  test(
    'build loads snapshot/clients, and polling start/pause/resume/stop cycle works',
    () async {
      final initial = await prime([_taskJson(id: 1)]);
      expect(initial.paged.items.single.task.id, 1);
      expect(initial.paged.items.single.task.remoteId, 'remote-1');
      expect(initial.clientOptions, const [
        DownloadClientOption(id: 2, name: 'qb-main'),
      ]);
      expect(initial.clientNames, {2: 'qb-main'});

      final controller = container.read(downloadTaskCenterProvider.notifier);
      _enqueueTaskPage(bundle, [_taskJson(id: 2)]);
      await controller.startPolling();
      expect(
        container.read(downloadTaskCenterProvider).requireValue.pollingState,
        DownloadTaskPollingState.polling,
      );
      expect(
        container
            .read(downloadTaskCenterProvider)
            .requireValue
            .paged
            .items
            .single
            .task
            .id,
        2,
      );

      controller.pausePolling();
      expect(
        container.read(downloadTaskCenterProvider).requireValue.pollingState,
        DownloadTaskPollingState.idle,
      );

      _enqueueTaskPage(bundle, [_taskJson(id: 3)]);
      await controller.resumePolling();
      expect(
        container
            .read(downloadTaskCenterProvider)
            .requireValue
            .paged
            .items
            .single
            .task
            .id,
        3,
      );

      controller.pausePolling();
      controller.stopPolling();
      _enqueueTaskPage(bundle, [_taskJson(id: 4)]);
      await controller.startPolling();
      final restarted = container.read(downloadTaskCenterProvider).requireValue;
      expect(restarted.pollingState, DownloadTaskPollingState.polling);
      expect(restarted.paged.items.single.task.id, 4);
    },
  );

  test(
    'triggerImport posts and refreshes status, deleteTask removes item locally',
    () async {
      await prime([_taskJson(id: 3)]);
      final controller = container.read(downloadTaskCenterProvider.notifier);
      _enqueueTaskPage(bundle, [_taskJson(id: 3)]);
      await controller.startPolling();

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/download-tasks/3/import',
        statusCode: 202,
        body: const {'task_id': 3, 'task_run_id': 9, 'status': 'accepted'},
      );
      _enqueueTaskPage(bundle, [
        _taskJson(id: 3, importStatus: 'running', importStatusLabel: '导入中'),
      ]);
      await controller.triggerImport(3);

      expect(bundle.adapter.hitCount('POST', '/download-tasks/3/import'), 1);
      final afterImport = container
          .read(downloadTaskCenterProvider)
          .requireValue;
      expect(afterImport.paged.items.single.task.importStatus, 'running');
      expect(afterImport.isTaskPending(3), isFalse);

      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/download-tasks/3',
        statusCode: 204,
      );
      await controller.deleteTask(3, deleteFiles: false);
      expect(
        container.read(downloadTaskCenterProvider).requireValue.paged.items,
        isEmpty,
      );
    },
  );

  test(
    'poll keeps loaded pages, patches rows in place and preserves in-flight pagination',
    () async {
      final firstPage = [for (var id = 1; id <= 20; id++) _taskJson(id: id)];
      final secondPage = [for (var id = 21; id <= 40; id++) _taskJson(id: id)];
      final thirdPage = [for (var id = 41; id <= 45; id++) _taskJson(id: id)];
      await prime(firstPage, total: 45);

      final controller = container.read(downloadTaskCenterProvider.notifier);
      _enqueueTaskPage(bundle, secondPage, page: 2, total: 45);
      await controller.loadMore();

      final started = Completer<void>();
      final gate = Completer<void>();
      _enqueueDeferredTaskPage(
        bundle,
        started: started,
        gate: gate,
        body: _taskPageJson(thirdPage, page: 3, total: 45),
      );
      final inFlight = controller.loadMore();
      await started.future;

      _enqueueTaskPage(bundle, [
        _taskJson(id: 1, progress: 0.9),
        for (var id = 2; id <= 20; id++) _taskJson(id: id),
      ], total: 45);
      await controller.startPolling();
      expect(
        container
            .read(downloadTaskCenterProvider)
            .requireValue
            .paged
            .items
            .first
            .progress,
        0.9,
      );

      gate.complete();
      await inFlight;

      final state = container.read(downloadTaskCenterProvider).requireValue;
      expect(state.paged.items.map((r) => r.task.id), [
        for (var id = 1; id <= 45; id++) id,
      ]);
      expect(state.paged.currentPage, 3);
      expect(state.paged.hasMore, isFalse);
      expect(state.paged.isLoadingMore, isFalse);
    },
  );

  test(
    'poll discards an in-flight loadMore while still on the first page',
    () async {
      await prime([_taskJson(id: 1), _taskJson(id: 2)], total: 4);

      final started = Completer<void>();
      final gate = Completer<void>();
      _enqueueDeferredTaskPage(
        bundle,
        started: started,
        gate: gate,
        body: _taskPageJson(
          [_taskJson(id: 3), _taskJson(id: 4)],
          page: 2,
          total: 4,
        ),
      );
      final controller = container.read(downloadTaskCenterProvider.notifier);
      final inFlight = controller.loadMore();
      await started.future;

      _enqueueTaskPage(bundle, [_taskJson(id: 1), _taskJson(id: 2)], total: 4);
      await controller.startPolling();

      gate.complete();
      await inFlight;

      final state = container.read(downloadTaskCenterProvider).requireValue;
      expect(state.paged.items.map((r) => r.task.id), [1, 2]);
      expect(state.paged.currentPage, 1);
      expect(state.paged.isLoadingMore, isFalse);
    },
  );

  test(
    'polling skips item notifications on identical snapshot and notifies on progress change',
    () async {
      var notifications = 0;
      container.listen(
        downloadTaskCenterProvider.select(
          (s) => s.value?.paged.items.first.progress,
        ),
        (_, __) => notifications++,
      );
      await prime([_taskJson(id: 1)]);

      final controller = container.read(downloadTaskCenterProvider.notifier);
      _enqueueTaskPage(bundle, [_taskJson(id: 1)]);
      await controller.startPolling();
      controller.pausePolling();
      final baseline = notifications;

      _enqueueTaskPage(bundle, [_taskJson(id: 1)]);
      await controller.resumePolling();
      expect(notifications, baseline);

      controller.pausePolling();
      _enqueueTaskPage(bundle, [_taskJson(id: 1, progress: 0.9)]);
      await controller.resumePolling();
      expect(notifications, greaterThan(baseline));
      expect(
        container
            .read(downloadTaskCenterProvider)
            .requireValue
            .paged
            .items
            .single
            .progress,
        0.9,
      );
    },
  );

  test(
    'loadAllPages uses page_size=100 when faster and ignores concurrent polling',
    () async {
      final firstPage = [for (var id = 1; id <= 20; id++) _taskJson(id: id)];
      await prime(firstPage, total: 250);

      final controller = container.read(downloadTaskCenterProvider.notifier);
      final bulk2Started = Completer<void>();
      final bulk2Gate = Completer<void>();

      _enqueueTaskPage(
        bundle,
        [for (var id = 1; id <= 100; id++) _taskJson(id: id)],
        page: 1,
        pageSize: 100,
        total: 250,
      );
      _enqueueDeferredTaskPage(
        bundle,
        started: bulk2Started,
        gate: bulk2Gate,
        body: _taskPageJson(
          [for (var id = 101; id <= 200; id++) _taskJson(id: id)],
          page: 2,
          pageSize: 100,
          total: 250,
        ),
      );
      _enqueueTaskPage(
        bundle,
        [for (var id = 201; id <= 250; id++) _taskJson(id: id)],
        page: 3,
        pageSize: 100,
        total: 250,
      );

      final loadAllFuture = controller.loadAllPages();
      await bulk2Started.future;

      // 轮询在 loadAllPages 执行期间应直接跳过，不发请求也不覆盖状态。
      await controller.startPolling();
      expect(
        bundle.adapter.requests
            .where((r) => r.path == '/download-tasks')
            .map((r) => r.uri.queryParameters),
        [
          containsPair('page_size', '20'),
          allOf(containsPair('page', '1'), containsPair('page_size', '100')),
          allOf(containsPair('page', '2'), containsPair('page_size', '100')),
        ],
      );

      bulk2Gate.complete();
      final result = await loadAllFuture;
      expect(result.loadedCount, 250);
      expect(result.total, 250);
      final state = container.read(downloadTaskCenterProvider).requireValue;
      expect(state.paged.items, hasLength(250));
      expect(state.paged.hasMore, isFalse);
      expect(state.paged.currentPage, 15);
    },
  );
}

Map<String, dynamic> _taskJson({
  required int id,
  double progress = 0.5,
  String importStatus = 'pending',
  String importStatusLabel = '等待导入',
}) => <String, dynamic>{
  'id': id,
  'client_id': 2,
  'movie_number': 'ABC-00$id',
  'name': 'ABC-00$id',
  'remote_id': 'remote-$id',
  'state': 'downloading',
  'progress': progress,
  'import_status': importStatus,
  'import_status_label': importStatusLabel,
  'created_at': '2026-07-10T08:00:00Z',
  'updated_at': '2026-07-10T08:01:00Z',
};

Map<String, dynamic> _taskPageJson(
  List<Map<String, dynamic>> items, {
  required int page,
  int pageSize = 20,
  required int total,
}) => <String, dynamic>{
  'items': items,
  'page': page,
  'page_size': pageSize,
  'total': total,
};

void _enqueueDeferredTaskPage(
  TestApiBundle bundle, {
  required Completer<void> started,
  required Completer<void> gate,
  required Map<String, dynamic> body,
}) {
  bundle.adapter.enqueueResponder(
    method: 'GET',
    path: '/download-tasks',
    responder: (_, _) async {
      started.complete();
      await gate.future;
      return ResponseBody.fromString(
        jsonEncode(body),
        200,
        headers: const {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    },
  );
}

void _enqueueTaskPage(
  TestApiBundle bundle,
  List<Map<String, dynamic>> items, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/download-tasks',
    body: _taskPageJson(
      items,
      page: page,
      pageSize: pageSize,
      total: total ?? items.length,
    ),
  );
}
