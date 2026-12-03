import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';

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

  Future<ActivityCenterState> boot({
    List<Map<String, dynamic>> jobs = const [],
    List<Map<String, dynamic>>? activeTaskRuns,
    List<Map<String, dynamic>>? historyItems,
    int? historyTotal,
  }) {
    container.listen(activityCenterProvider, (_, __) {});
    bundle.adapter.enqueueJson(method: 'GET', path: '/system/jobs', body: jobs);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/activity/bootstrap',
      body: <String, dynamic>{
        'notifications': const <String, dynamic>{
          'items': <dynamic>[],
          'page': 1,
          'page_size': 20,
          'total': 0,
        },
        'unread_count': 0,
        'active_task_runs':
            activeTaskRuns ?? [_taskRunJson(id: 8, state: 'running')],
        'task_runs': _taskPage(
          historyItems ?? [_taskRunJson(id: 9, state: 'completed')],
          total: historyTotal,
        ),
      },
    );
    return container.read(activityCenterProvider.future);
  }

  void enqueueTaskRuns(
    List<Map<String, dynamic>> items, {
    int page = 1,
    int? total,
  }) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/task-runs',
      body: _taskPage(items, page: page, total: total),
    );
  }

  void enqueueActive(List<Map<String, dynamic>> items) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/task-runs/active',
      body: items,
    );
  }

  test('build loads snapshot and resolves task key labels', () async {
    final state = await boot(
      jobs: const <Map<String, dynamic>>[
        {
          'task_key': 'gfriends_filetree_refresh',
          'cli_help': '拉取一次 GFriends Filetree 并写入本地缓存',
          'manual_trigger_allowed': true,
        },
        {
          'task_key': 'media_import',
          'cli_help': '执行一次媒体库导入',
          'manual_trigger_allowed': true,
        },
      ],
    );

    expect(container.read(activityCenterProvider).hasError, isFalse);
    expect(state.activeTaskRuns.single.id, 8);
    expect(state.taskPaged.items.single.id, 9);
    expect(
      bundle.adapter.requests.where(
        (r) =>
            r.path.contains('/system/events/') ||
            r.path == '/system/task-runs/attention',
      ),
      isEmpty,
    );
    expect(state.knownTaskKeyLabels, <String, String>{
      'gfriends_filetree_refresh': '拉取一次 GFriends Filetree 并写入本地缓存',
      'media_import': '媒体导入',
    });
  });

  test(
    'refreshTaskHistory, resumePolling and refreshAll update snapshot',
    () async {
      await boot(
        activeTaskRuns: [_taskRunJson(id: 1, state: 'running')],
        historyItems: [_taskRunJson(id: 2, state: 'completed')],
      );
      final controller = container.read(activityCenterProvider.notifier);

      enqueueTaskRuns([_taskRunJson(id: 10, state: 'completed')]);
      await controller.refreshTaskHistory();
      expect(
        container
            .read(activityCenterProvider)
            .requireValue
            .taskPaged
            .items
            .single
            .id,
        10,
      );

      controller.pausePolling();
      enqueueTaskRuns([_taskRunJson(id: 12, state: 'completed')]);
      enqueueActive([_taskRunJson(id: 11, state: 'running')]);
      await controller.resumePolling();
      var state = container.read(activityCenterProvider).requireValue;
      expect(state.activeTaskRuns.single.id, 11);
      expect(state.taskPaged.items.single.id, 12);

      enqueueTaskRuns([_taskRunJson(id: 44, state: 'completed')]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/jobs',
        body: const <Map<String, dynamic>>[
          {
            'task_key': 'media_import',
            'cli_help': '执行一次媒体库导入',
            'cron_expr': '0 3 * * *',
            'manual_trigger_allowed': true,
          },
        ],
      );
      final before = bundle.adapter.requests.length;
      await controller.refreshAll();
      state = container.read(activityCenterProvider).requireValue;
      expect(state.taskPaged.items.single.id, 44);
      expect(state.jobs.single.taskKey, 'media_import');
      final paths = bundle.adapter.requests
          .skip(before)
          .map((r) => r.path)
          .toSet();
      expect(paths, containsAll(<String>['/system/task-runs', '/system/jobs']));
      expect(paths, isNot(contains('/system/task-runs/attention')));
    },
  );

  test('polling keeps loaded pages and patches rows in place', () async {
    final firstPage = [
      for (var id = 1; id <= 20; id++)
        _taskRunJson(id: id, state: 'completed', progressCurrent: 1),
    ];
    final secondPage = [
      for (var id = 21; id <= 40; id++)
        _taskRunJson(id: id, state: 'completed', progressCurrent: 1),
    ];
    await boot(
      activeTaskRuns: const [],
      historyItems: firstPage,
      historyTotal: 40,
    );

    final controller = container.read(activityCenterProvider.notifier);
    controller.pausePolling();
    enqueueTaskRuns(secondPage, page: 2, total: 40);
    await controller.loadMoreTasks();

    var state = container.read(activityCenterProvider).requireValue;
    expect(state.taskPaged.items, hasLength(40));
    expect(state.taskPaged.currentPage + 1, 3);
    expect(state.taskPaged.hasMore, isFalse);

    enqueueTaskRuns([
      for (var id = 1; id <= 20; id++)
        _taskRunJson(
          id: id,
          state: 'completed',
          progressCurrent: id == 1 ? 99 : 1,
        ),
    ], total: 40);
    enqueueActive([_taskRunJson(id: 999, state: 'running')]);
    await controller.resumePolling();

    state = container.read(activityCenterProvider).requireValue;
    expect(state.taskPaged.items, hasLength(40));
    expect(state.taskPaged.items.map((t) => t.id).toSet(), {
      for (var id = 1; id <= 40; id++) id,
    });
    expect(state.taskPaged.currentPage + 1, 3);
    expect(state.taskPaged.hasMore, isFalse);
    expect(
      state.taskPaged.items.firstWhere((t) => t.id == 1).progressCurrent,
      99,
    );
  });

  test(
    'triggerJob keeps a long-running active task outside the history page',
    () async {
      await boot();

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/jobs/media_import/runs',
        body: const <String, dynamic>{
          'task_run_id': 10,
          'task_key': 'media_import',
          'state': 'pending',
        },
      );
      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      enqueueActive([
        _taskRunJson(id: 8, state: 'running', progressCurrent: 7),
        _taskRunJson(id: 10, state: 'pending'),
      ]);

      await container
          .read(activityCenterProvider.notifier)
          .triggerJob('media_import');

      final activeTask = container
          .read(activityCenterProvider)
          .requireValue
          .activeTaskRuns
          .firstWhere((task) => task.id == 8);
      expect(activeTask.progressCurrent, 7);
      expect(bundle.adapter.hitCount('GET', '/system/task-runs/active'), 1);
    },
  );

  test(
    'polling skips notification on identical snapshot and notifies on progress change',
    () async {
      var notifications = 0;
      container.listen(activityCenterProvider, (_, __) => notifications++);
      await boot();

      final controller = container.read(activityCenterProvider.notifier);
      controller.pausePolling();
      final afterPause = notifications;
      expect(afterPause, greaterThan(0));

      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      enqueueActive([_taskRunJson(id: 8, state: 'running')]);
      await controller.resumePolling();
      expect(notifications, afterPause);

      controller.pausePolling();
      final afterSecondPause = notifications;
      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      enqueueActive([
        _taskRunJson(id: 8, state: 'running', progressCurrent: 7),
      ]);
      await controller.resumePolling();
      expect(notifications, greaterThan(afterSecondPause));
      expect(
        container
            .read(activityCenterProvider)
            .requireValue
            .activeTaskRuns
            .single
            .progressCurrent,
        7,
      );
    },
  );

  test(
    'run scope defaults to operations, switches to all under filters and persists across polling',
    () async {
      await boot();
      expect(
        bundle.adapter.requests
            .lastWhere((r) => r.path == '/system/activity/bootstrap')
            .uri
            .queryParameters['task_scope'],
        'operations',
      );

      final controller = container.read(activityCenterProvider.notifier);
      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      await controller.applyTaskFilter(
        container
            .read(activityCenterProvider)
            .requireValue
            .taskFilter
            .copyWith(taskKey: 'media_import', triggerType: 'scheduled'),
      );
      var lastRuns = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/system/task-runs',
      );
      expect(lastRuns.uri.queryParameters['task_key'], 'media_import');
      expect(lastRuns.uri.queryParameters['scope'], 'all');

      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      enqueueActive([_taskRunJson(id: 8, state: 'running')]);
      await controller.resumePolling();
      lastRuns = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/system/task-runs',
      );
      expect(lastRuns.uri.queryParameters['scope'], 'all');
      expect(lastRuns.uri.queryParameters['trigger_type'], 'scheduled');

      enqueueTaskRuns([_taskRunJson(id: 9, state: 'completed')]);
      await controller.applyTaskFilter(
        container
            .read(activityCenterProvider)
            .requireValue
            .taskFilter
            .resetFilters(),
      );
      expect(
        bundle.adapter.requests
            .lastWhere((r) => r.path == '/system/task-runs')
            .uri
            .queryParameters['scope'],
        'operations',
      );
    },
  );

  test('refreshes job definitions when interface language changes', () async {
    await boot();

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/jobs',
      body: const <Map<String, dynamic>>[
        {
          'task_key': 'movie_stats_sync',
          'cli_help': 'Movie stats and heat sync',
          'manual_trigger_allowed': true,
        },
      ],
    );
    await container
        .read(appLanguageControllerProvider.notifier)
        .setLanguage(AppLanguage.en);
    await pumpEventQueue();

    expect(bundle.adapter.hitCount('GET', '/system/jobs'), 2);
    expect(
      container.read(activityCenterProvider).requireValue.jobs.single.cliHelp,
      'Movie stats and heat sync',
    );
  });

  test('reloadAll cancels pending debounced task filter request', () async {
    await boot();
    final controller = container.read(activityCenterProvider.notifier);
    controller.pausePolling();

    final filterFuture = controller.applyTaskFilter(
      container
          .read(activityCenterProvider)
          .requireValue
          .taskFilter
          .copyWith(state: 'failed'),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/jobs',
      body: const <Map<String, dynamic>>[],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/activity/bootstrap',
      body: <String, dynamic>{
        'active_task_runs': const <Map<String, dynamic>>[],
        'task_runs': _taskPage([_taskRunJson(id: 9, state: 'failed')]),
        'notifications': _taskPage(const []),
        'unread_notification_count': 0,
      },
    );

    await controller.reloadAll();
    await filterFuture;
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(bundle.adapter.hitCount('GET', '/system/task-runs'), 0);
  });

  test(
    'bootstrap failure exposes AsyncError and refreshAll recovers cleanly',
    () async {
      container.listen(activityCenterProvider, (_, __) {});
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/jobs',
        body: const [],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/activity/bootstrap',
        statusCode: 500,
      );

      await expectLater(
        container.read(activityCenterProvider.future),
        throwsA(anything),
      );
      expect(container.read(activityCenterProvider).hasError, isTrue);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/jobs',
        body: const [],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/activity/bootstrap',
        body: <String, dynamic>{
          'notifications': _taskPage(const []),
          'unread_count': 0,
          'active_task_runs': [_taskRunJson(id: 8, state: 'running')],
          'task_runs': _taskPage([_taskRunJson(id: 9, state: 'completed')]),
        },
      );
      await container.read(activityCenterProvider.notifier).refreshAll();

      final recovered = container.read(activityCenterProvider);
      expect(recovered.hasError, isFalse);
      expect(recovered.requireValue.activeTaskRuns.single.id, 8);
      expect(recovered.requireValue.taskPaged.items.single.id, 9);
    },
  );
}

Map<String, dynamic> _taskPage(
  List<Map<String, dynamic>> items, {
  int page = 1,
  int? total,
}) => <String, dynamic>{
  'items': items,
  'page': page,
  'page_size': 20,
  'total': total ?? items.length,
};

Map<String, dynamic> _taskRunJson({
  required int id,
  required String state,
  int progressCurrent = 1,
}) => <String, dynamic>{
  'id': id,
  'task_key': 'media_import',
  'task_name': '媒体导入',
  'trigger_type': 'manual',
  'state': state,
  'progress_current': progressCurrent,
  'progress_total': 2,
  'progress_text': '处理中',
  'created_at': '2026-03-26T09:10:00Z',
  'updated_at': '2026-03-26T09:11:00Z',
};
