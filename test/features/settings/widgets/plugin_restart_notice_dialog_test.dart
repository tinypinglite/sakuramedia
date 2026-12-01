import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_restart_notice_dialog.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  testWidgets('restart now applies, waits for recovery, and refreshes', (
    tester,
  ) async {
    final bundle = await _createBundle();
    for (var i = 0; i < 2; i++) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: const <Map<String, dynamic>>[],
      );
    }
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/apply',
      statusCode: 202,
      body: const <String, dynamic>{
        'status': 'restarting',
        'processes': <String>['api', 'aps'],
      },
    );
    // 第一次探活必须失败，证明旧进程已经下线。
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/healthz',
      responder: (options, _) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/healthz',
      body: const <String, dynamic>{'status': 'ok'},
    );

    await _openRestartNotice(tester, bundle: bundle, watchPlugins: true);
    await tester.pumpAndSettle();

    await _tapDialogText(tester, '立即重启');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const Key('plugin-restart-notice-dialog')),
        matching: find.text('正在应用变更并等待后端重启…'),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(
      find.byKey(const Key('plugin-restart-notice-dialog')),
      findsOneWidget,
    );

    await _pumpUntil(
      tester,
      () => find
          .byKey(const Key('plugin-restart-notice-dialog'))
          .evaluate()
          .isEmpty,
      step: const Duration(seconds: 1),
      maxPumps: 60,
    );
    await tester.pump();

    expect(bundle.adapter.hitCount('POST', '/system/plugins/apply'), 1);
    expect(bundle.adapter.hitCount('GET', '/healthz'), greaterThanOrEqualTo(3));
    expect(bundle.adapter.hitCount('GET', '/system/plugins'), 2);
    expect(find.text('后端已重启，变更已生效'), findsOneWidget);
    await _drainToastTimers(tester);
  });

  testWidgets('boot id change confirms a fast restart without a down probe', (
    tester,
  ) async {
    final bundle = await _createBundle();
    for (var i = 0; i < 2; i++) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: const <Map<String, dynamic>>[],
      );
    }
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/apply',
      statusCode: 202,
      body: const <String, dynamic>{
        'status': 'restarting',
        'processes': <String>['api', 'aps'],
        'boot_id': 'boot-old',
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/healthz',
      body: const <String, dynamic>{'status': 'ok', 'boot_id': 'boot-new'},
    );

    await _openRestartNotice(tester, bundle: bundle, watchPlugins: true);
    await tester.pumpAndSettle();

    await _tapDialogText(tester, '立即重启');
    await tester.pump();

    await _pumpUntil(
      tester,
      () => find
          .byKey(const Key('plugin-restart-notice-dialog'))
          .evaluate()
          .isEmpty,
      step: const Duration(seconds: 1),
      maxPumps: 60,
    );
    await tester.pump();

    expect(bundle.adapter.hitCount('POST', '/system/plugins/apply'), 1);
    expect(bundle.adapter.hitCount('GET', '/healthz'), greaterThanOrEqualTo(1));
    expect(bundle.adapter.hitCount('GET', '/system/plugins'), 2);
    expect(find.text('后端已重启，变更已生效'), findsOneWidget);
    await _drainToastTimers(tester);
  });

  testWidgets('apply failure keeps the dialog open and retryable', (
    tester,
  ) async {
    final bundle = await _createBundle();
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/apply',
      statusCode: 422,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'plugin_dependency_sync_failed',
          'message': '插件依赖同步失败，未触发重启',
          'details': <String, dynamic>{
            'failures': <String, dynamic>{'demo_plugin': 'pip install failed'},
          },
        },
      },
    );

    await _openRestartNotice(tester, bundle: bundle);
    await _tapDialogText(tester, '立即重启');
    await _pumpUntil(
      tester,
      () => find
          .byKey(const Key('plugin-restart-notice-error'))
          .evaluate()
          .isNotEmpty,
    );

    expect(
      find.byKey(const Key('plugin-restart-notice-dialog')),
      findsOneWidget,
    );
    expect(find.text('插件依赖同步失败，未触发重启'), findsOneWidget);
    expect(bundle.adapter.hitCount('GET', '/healthz'), 0);
    expect(
      find.descendant(
        of: find.byKey(const Key('plugin-restart-notice-dialog')),
        matching: find.text('稍后'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('plugin-restart-notice-dialog')),
        matching: find.text('重试'),
      ),
      findsOneWidget,
    );

    await _tapLater(tester);
  });

  testWidgets('continuous healthy responses without a down probe time out', (
    tester,
  ) async {
    final bundle = await _createBundle();
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/apply',
      statusCode: 202,
      body: const <String, dynamic>{
        'status': 'restarting',
        'processes': <String>['api', 'aps'],
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/healthz',
      body: const <String, dynamic>{'status': 'ok'},
    );

    await _openRestartNotice(tester, bundle: bundle);
    await _tapDialogText(tester, '立即重启');
    await _pumpUntil(
      tester,
      () => find.text('等待后端重启超时，请稍后重试').evaluate().isNotEmpty,
      step: const Duration(seconds: 1),
      maxPumps: 45,
    );

    expect(
      find.byKey(const Key('plugin-restart-notice-dialog')),
      findsOneWidget,
    );
    expect(find.text('后端已重启，变更已生效'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('plugin-restart-notice-dialog')),
        matching: find.text('重试'),
      ),
      findsOneWidget,
    );

    await _tapLater(tester);
  });
}

Future<TestApiBundle> _createBundle() async {
  final bundle = await createTestApiBundle();
  addTearDown(bundle.dispose);
  return bundle;
}

Future<void> _openRestartNotice(
  WidgetTester tester, {
  required TestApiBundle bundle,
  bool watchPlugins = false,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: false,
    home: _RestartNoticeHost(watchPlugins: watchPlugins),
  );
  await tester.tap(find.byKey(const Key('open-plugin-restart-notice')));
  await tester.pumpAndSettle();
}

Future<void> _tapDialogText(WidgetTester tester, String text) {
  return tester.tap(
    find.descendant(
      of: find.byKey(const Key('plugin-restart-notice-dialog')),
      matching: find.text(text),
    ),
  );
}

Future<void> _tapLater(WidgetTester tester) async {
  await _tapDialogText(tester, '稍后');
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('plugin-restart-notice-dialog')), findsNothing);
}

Future<void> _drainToastTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

class _RestartNoticeHost extends ConsumerWidget {
  const _RestartNoticeHost({required this.watchPlugins});

  final bool watchPlugins;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (watchPlugins) {
      ref.watch(pluginsProvider);
    }
    return Center(
      child: TextButton(
        key: const Key('open-plugin-restart-notice'),
        onPressed: () => showPluginRestartNoticeDialog(
          context,
          action: PluginRestartNoticeAction.upgraded,
          pluginName: '115 provider',
        ),
        child: const Text('open'),
      ),
    );
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration step = const Duration(milliseconds: 20),
  int maxPumps = 200,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    if (condition()) {
      return;
    }
    await tester.pump(step);
  }
  expect(
    condition(),
    isTrue,
    reason: 'condition not met after $maxPumps pumps',
  );
}
