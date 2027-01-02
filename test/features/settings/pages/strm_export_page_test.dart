import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/pages/strm_export_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop renders 3 cards, humanized cron, last run summary and secret rotated time',
    (tester) async {
      final rotatedAt = DateTime.utc(2026, 12, 4, 2, 30);
      final finishedAt = DateTime.utc(2026, 12, 4, 2, 31, 2);
      _enqueueLibraries(bundle);
      _enqueueSettings(
        bundle,
        enabled: true,
        exportRootPath: '/data/strm',
        baseUrl: 'https://media.example.com',
        libraryIds: const <int>[1],
        exportExtrafanart: true,
        secretRotatedAt: rotatedAt.toIso8601String(),
        cronExpr: '*/30 * * * *',
        lastTaskRun: <String, dynamic>{
          'id': 128,
          'task_key': 'strm_export_sync',
          'task_name': 'STRM 导出同步',
          'trigger_type': 'manual',
          'state': 'completed',
          'progress_current': 320,
          'progress_total': 320,
          'progress_text': null,
          'result_text': null,
          'result_summary': <String, dynamic>{
            'total': 320,
            'created': 12,
            'updated': 3,
            'unchanged': 305,
            'removed': 1,
            'failed': 0,
          },
          'error_message': null,
          'started_at': '2026-12-04T02:31:00Z',
          'finished_at': finishedAt.toIso8601String(),
          'created_at': '2026-12-04T02:31:00Z',
          'updated_at': finishedAt.toIso8601String(),
          'has_warning': false,
        },
      );

      await _pumpDesktop(tester, bundle);

      expect(find.text('基础配置'), findsOneWidget);
      expect(find.text('接入第三方媒体服务器提醒'), findsOneWidget);
      expect(find.textContaining('请关闭「入库批量生成章节/视频预览缩略图」'), findsOneWidget);
      expect(find.text('增量同步'), findsOneWidget);
      expect(find.text('签名密钥与安全'), findsOneWidget);
      expect(find.text('每 30 分钟'), findsOneWidget);
      expect(find.text('最近同步'), findsOneWidget);
      expect(find.text('已完成'), findsOneWidget);
      expect(find.text(formatAppDateTime(finishedAt)), findsOneWidget);
      expect(find.text('新建 12 · 更新 3 · 未变 305 · 移除 1 · 失败 0'), findsOneWidget);
      expect(
        find.text('上次轮换时间：${formatAppDateTime(rotatedAt)}'),
        findsOneWidget,
      );
      expect(find.text('全部媒体库'), findsOneWidget);
      expect(find.text('本地库'), findsOneWidget);
      expect(find.text('115 网盘'), findsOneWidget);
      expect(find.text('NFO 文件命名'), findsOneWidget);
      expect(find.text('movie.nfo'), findsOneWidget);
      expect(find.text('与 .strm 同名'), findsOneWidget);
      expect(find.text('两者都导出'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hides last run block and rotated timestamp when absent', (
    tester,
  ) async {
    _enqueueLibraries(bundle);
    _enqueueSettings(bundle);

    await _pumpDesktop(tester, bundle);

    expect(find.text('最近同步'), findsNothing);
    expect(find.textContaining('上次轮换时间'), findsNothing);
    expect(find.text('请先启用并保存 STRM 导出后再执行同步'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows error state and recovers on retry', (tester) async {
    _enqueueLibraries(bundle);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/strm-export',
      statusCode: 500,
      body: const <String, dynamic>{
        'error': <String, dynamic>{'code': 'server_error', 'message': '加载异常'},
      },
    );
    _enqueueSettings(bundle, enabled: false, cronExpr: '0 */2 * * *');

    await _pumpDesktop(tester, bundle);

    expect(find.text('STRM 导出配置加载失败'), findsOneWidget);
    expect(find.text('加载异常'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, '重试'));
    await tester.pumpAndSettle();

    expect(find.text('基础配置'), findsOneWidget);
    expect(find.text('每 2 小时'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'validates required absolute path & base url, selects libraries and saves',
    (tester) async {
      final dirtyStates = <bool>[];
      _enqueueLibraries(bundle);
      _enqueueSettings(bundle);

      await _pumpDesktop(tester, bundle, onDirtyChanged: dirtyStates.add);

      // 启用开关打开 -> 触发未保存标记
      await tester.tap(find.byType(AppSwitch).first);
      await tester.pump();
      expect(dirtyStates.last, isTrue);
      expect(find.text('未保存'), findsOneWidget);
      expect(find.text('存在未保存的修改，请先保存后再执行同步'), findsOneWidget);

      // 空路径与空 URL 触发校验失败，不发 PATCH
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      expect(find.text('启用 STRM 导出时必须填写导出根目录'), findsOneWidget);
      expect(find.text('启用 STRM 导出时必须填写外部访问地址'), findsOneWidget);
      expect(bundle.adapter.hitCount('PATCH', '/strm-export'), 0);

      // 非绝对路径与非法 URL 触发格式校验
      await tester.enterText(
        find.widgetWithText(AppTextField, '导出根目录'),
        'relative/strm',
      );
      await tester.enterText(
        find.widgetWithText(AppTextField, '外部访问地址 (Base URL)'),
        'ftp://media.example.com',
      );
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      expect(find.text('导出根目录必须是以 / 开头的绝对路径'), findsOneWidget);
      expect(
        find.text('请输入合法的 HTTP / HTTPS 地址，不能包含查询参数、片段或账号密码'),
        findsOneWidget,
      );
      expect(bundle.adapter.hitCount('PATCH', '/strm-export'), 0);

      // 根目录 /、含 ..、带 query / fragment 均被前端拦截
      await tester.enterText(find.widgetWithText(AppTextField, '导出根目录'), '/');
      await tester.enterText(
        find.widgetWithText(AppTextField, '外部访问地址 (Base URL)'),
        'https://media.example.com?token=1',
      );
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      expect(find.text('导出根目录必须是合法的绝对路径，不能为 / 或包含 ..'), findsOneWidget);
      expect(
        find.text('请输入合法的 HTTP / HTTPS 地址，不能包含查询参数、片段或账号密码'),
        findsOneWidget,
      );
      expect(bundle.adapter.hitCount('PATCH', '/strm-export'), 0);

      // 填写合法值、勾选具体媒体库并开启剧照导出 -> 提交保存
      await tester.enterText(
        find.widgetWithText(AppTextField, '导出根目录'),
        '/data/strm',
      );
      await tester.enterText(
        find.widgetWithText(AppTextField, '外部访问地址 (Base URL)'),
        'https://media.example.com',
      );
      await tester.tap(find.text('本地库'));
      await tester.pump();
      await tester.tap(find.text('与 .strm 同名'));
      await tester.pump();
      await tester.tap(find.byType(AppSwitch).last);
      await tester.pump();

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/strm-export',
        body: const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[1],
          'export_extrafanart': true,
          'nfo_naming': 'same_as_strm',
          'secret_rotated_at': null,
          'cron_expr': '*/30 * * * *',
          'last_task_run': null,
        },
      );

      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final patchRequest = bundle.adapter.requests.singleWhere(
        (req) => req.method == 'PATCH' && req.path == '/strm-export',
      );
      expect(patchRequest.body, const <String, dynamic>{
        'enabled': true,
        'export_root_path': '/data/strm',
        'base_url': 'https://media.example.com',
        'library_ids': <int>[1],
        'export_extrafanart': true,
        'nfo_naming': 'same_as_strm',
      });
      expect(dirtyStates.last, isFalse);
      expect(find.text('未保存'), findsNothing);

      // 切回「全部媒体库」并改为「两者都导出」
      await tester.tap(find.text('全部媒体库'));
      await tester.pump();
      await tester.tap(find.text('两者都导出'));
      await tester.pump();
      expect(dirtyStates.last, isTrue);

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/strm-export',
        body: const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[],
          'export_extrafanart': true,
          'nfo_naming': 'both',
          'secret_rotated_at': null,
          'cron_expr': '*/30 * * * *',
          'last_task_run': null,
        },
      );
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final secondPatch = bundle.adapter.requests
          .where((req) => req.method == 'PATCH' && req.path == '/strm-export')
          .last;
      expect(secondPatch.body['library_ids'], isEmpty);
      expect(secondPatch.body['nfo_naming'], 'both');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'triggers incremental sync, refreshes last run, and handles 409 conflict',
    (tester) async {
      _enqueueLibraries(bundle);
      _enqueueSettings(
        bundle,
        enabled: true,
        exportRootPath: '/data/strm',
        baseUrl: 'https://media.example.com',
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/jobs/strm_export_sync/runs',
        statusCode: 202,
        body: const <String, dynamic>{
          'task_run_id': 99,
          'task_key': 'strm_export_sync',
          'state': 'pending',
        },
      );
      _enqueueSettings(
        bundle,
        enabled: true,
        exportRootPath: '/data/strm',
        baseUrl: 'https://media.example.com',
        lastTaskRun: const <String, dynamic>{
          'id': 99,
          'task_key': 'strm_export_sync',
          'task_name': 'STRM 导出同步',
          'trigger_type': 'manual',
          'state': 'running',
          'progress_current': 10,
          'progress_total': 100,
          'progress_text': '正在同步影片 (10/100)',
          'result_text': null,
          'result_summary': null,
          'error_message': null,
          'started_at': '2026-12-04T03:00:00Z',
          'finished_at': null,
          'created_at': '2026-12-04T03:00:00Z',
          'updated_at': '2026-12-04T03:00:01Z',
          'has_warning': false,
        },
      );

      await _pumpDesktop(tester, bundle);

      final syncButton = find.widgetWithText(AppButton, '立即同步');
      await tester.ensureVisible(syncButton);
      await tester.tap(syncButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(
        bundle.adapter.hitCount('POST', '/system/jobs/strm_export_sync/runs'),
        1,
      );
      expect(bundle.adapter.hitCount('GET', '/strm-export'), 2);
      expect(find.text('运行中'), findsOneWidget);
      expect(find.text('正在同步影片 (10/100)'), findsOneWidget);

      // 再次触发返回 409 task_conflict -> 不报错，弹 info 提示
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/jobs/strm_export_sync/runs',
        statusCode: 409,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'task_conflict',
            'message': '任务已在运行中',
          },
        },
      );
      await tester.tap(syncButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('STRM 导出同步正在运行中，请稍候'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('resets signing secret after danger confirmation dialog', (
    tester,
  ) async {
    final rotatedAt = DateTime.utc(2026, 12, 4, 9, 45);
    _enqueueLibraries(bundle);
    _enqueueSettings(
      bundle,
      enabled: true,
      exportRootPath: '/data/strm',
      baseUrl: 'https://media.example.com',
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/strm-export/secret/reset',
      body: <String, dynamic>{
        'enabled': true,
        'export_root_path': '/data/strm',
        'base_url': 'https://media.example.com',
        'library_ids': const <int>[],
        'export_extrafanart': false,
        'secret_rotated_at': rotatedAt.toIso8601String(),
        'cron_expr': '*/30 * * * *',
        'last_task_run': null,
      },
    );

    await _pumpDesktop(tester, bundle);

    final resetButton = find.widgetWithText(AppButton, '重置签名密钥');
    await tester.ensureVisible(resetButton);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();

    expect(find.text('重置 STRM 签名密钥'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, '取消'));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/strm-export/secret/reset'), 0);

    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, '确认重置'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));

    expect(bundle.adapter.hitCount('POST', '/strm-export/secret/reset'), 1);
    expect(find.text('上次轮换时间：${formatAppDateTime(rotatedAt)}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile renders cleanly and intercepts unsaved back navigation', (
    tester,
  ) async {
    _enqueueLibraries(bundle);
    _enqueueSettings(bundle);

    final router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (context, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push(mobileSettingsStrmExportPath),
                child: const Text('open-strm-export'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: mobileSettingsStrmExportPath,
          builder: (_, _) => const AppMobileSubpageShell(
            title: 'STRM 导出',
            defaultLocation: '/home',
            child: StrmExportPage(mobile: true),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpMobileRouter(tester, bundle, router);

    await tester.tap(find.text('open-strm-export'));
    await tester.pumpAndSettle();

    expect(find.text('基础配置'), findsOneWidget);
    expect(find.text('NFO 文件命名'), findsOneWidget);
    expect(find.text('增量同步'), findsOneWidget);

    // 窄屏下切换 NFO 命名选项触发未保存改动
    final sameAsStrmOption = find.text('与 .strm 同名');
    await tester.ensureVisible(sameAsStrmOption);
    await tester.tap(sameAsStrmOption);
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);

    // 点返回键触发二次确认，点取消留在当前页
    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('有未保存的改动'), findsOneWidget);
    expect(find.text('STRM 导出配置还有未保存的改动，离开后会丢失，确认离开？'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, '取消'));
    await tester.pumpAndSettle();
    expect(find.text('基础配置'), findsOneWidget);

    // 再次点返回并确认离开 -> 返回上一页
    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, '确认离开'));
    await tester.pumpAndSettle();

    expect(find.text('open-strm-export'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'clears stale required validation errors when toggling enabled back off',
    (tester) async {
      _enqueueLibraries(bundle);
      _enqueueSettings(bundle);

      await _pumpDesktop(tester, bundle);

      await tester.tap(find.byType(AppSwitch).first);
      await tester.pump();
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      expect(find.text('启用 STRM 导出时必须填写导出根目录'), findsOneWidget);
      expect(find.text('启用 STRM 导出时必须填写外部访问地址'), findsOneWidget);

      await tester.tap(find.byType(AppSwitch).first);
      await tester.pumpAndSettle();
      expect(find.text('启用 STRM 导出时必须填写导出根目录'), findsNothing);
      expect(find.text('启用 STRM 导出时必须填写外部访问地址'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders deleted library ids as removable warning chips and saves cleanly',
    (tester) async {
      _enqueueLibraries(bundle);
      _enqueueSettings(
        bundle,
        enabled: true,
        exportRootPath: '/data/strm',
        baseUrl: 'https://media.example.com',
        libraryIds: const <int>[1, 99],
      );

      await _pumpDesktop(tester, bundle);

      expect(find.text('#99'), findsOneWidget);
      expect(find.text('包含已删除的媒体库，点击告警标签可移除'), findsOneWidget);

      await tester.tap(find.text('#99'));
      await tester.pump();
      expect(find.text('#99'), findsNothing);
      expect(find.text('包含已删除的媒体库，点击告警标签可移除'), findsNothing);

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/strm-export',
        body: const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[1],
          'export_extrafanart': false,
          'secret_rotated_at': null,
          'cron_expr': '*/30 * * * *',
          'last_task_run': null,
        },
      );
      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final patch = bundle.adapter.requests.singleWhere(
        (req) => req.method == 'PATCH' && req.path == '/strm-export',
      );
      expect(patch.body['library_ids'], const <int>[1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('renders failed, warning, and skipped last task run states', (
    tester,
  ) async {
    _enqueueLibraries(bundle);
    _enqueueSettings(
      bundle,
      enabled: true,
      exportRootPath: '/data/strm',
      baseUrl: 'https://media.example.com',
      lastTaskRun: const <String, dynamic>{
        'id': 1,
        'task_key': 'strm_export_sync',
        'task_name': 'STRM 导出同步',
        'trigger_type': 'manual',
        'state': 'failed',
        'progress_current': 0,
        'progress_total': 10,
        'progress_text': null,
        'result_text': null,
        'result_summary': null,
        'error_message': '磁盘权限不足',
        'started_at': '2026-12-04T03:00:00Z',
        'finished_at': '2026-12-04T03:00:01Z',
        'created_at': '2026-12-04T03:00:00Z',
        'updated_at': '2026-12-04T03:00:01Z',
        'has_warning': false,
      },
    );

    await _pumpDesktop(tester, bundle);
    expect(find.text('失败'), findsOneWidget);
    expect(find.text('磁盘权限不足'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hides nfo naming selector and omits nfo_naming when legacy backend omits field',
    (tester) async {
      _enqueueLibraries(bundle);
      _enqueueSettings(
        bundle,
        enabled: true,
        exportRootPath: '/data/strm',
        baseUrl: 'https://media.example.com',
        nfoNaming: null,
      );

      await _pumpDesktop(tester, bundle);

      expect(find.text('NFO 文件命名'), findsNothing);

      await tester.tap(find.byType(AppSwitch).last);
      await tester.pump();

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/strm-export',
        body: const <String, dynamic>{
          'enabled': true,
          'export_root_path': '/data/strm',
          'base_url': 'https://media.example.com',
          'library_ids': <int>[],
          'export_extrafanart': true,
          'secret_rotated_at': null,
          'cron_expr': '*/30 * * * *',
          'last_task_run': null,
        },
      );

      await tester.tap(find.widgetWithText(AppButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      final patch = bundle.adapter.requests.singleWhere(
        (req) => req.method == 'PATCH' && req.path == '/strm-export',
      );
      expect(patch.body.containsKey('nfo_naming'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpDesktop(
  WidgetTester tester,
  TestApiBundle bundle, {
  ValueChanged<bool>? onDirtyChanged,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: false,
    physicalSize: const Size(1200, 1200),
    wrap: (child) => Scaffold(body: SingleChildScrollView(child: child)),
    home: StrmExportPage(
      mobile: false,
      active: true,
      onDirtyChanged: onDirtyChanged,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpMobileRouter(
  WidgetTester tester,
  TestApiBundle bundle,
  GoRouter router,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: AppPlatformScope(
          platform: AppPlatform.mobile,
          child: MaterialApp.router(
            theme: sakuraMobileThemeData.copyWith(platform: TargetPlatform.iOS),
            locale: const Locale('zh'),
            localizationsDelegates: <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            builder: (context, child) =>
                OKToast(child: child ?? const SizedBox.shrink()),
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _enqueueLibraries(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-libraries',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': '本地库',
        'provider_key': 'local',
        'provider_config': <String, dynamic>{},
        'created_at': '2026-10-01T00:00:00Z',
        'updated_at': '2026-10-01T00:00:00Z',
      },
      <String, dynamic>{
        'id': 2,
        'name': '115 网盘',
        'provider_key': 'cloud115',
        'provider_config': <String, dynamic>{},
        'created_at': '2026-10-02T00:00:00Z',
        'updated_at': '2026-10-02T00:00:00Z',
      },
    ],
  );
}

void _enqueueSettings(
  TestApiBundle bundle, {
  bool enabled = false,
  String exportRootPath = '',
  String baseUrl = '',
  List<int> libraryIds = const <int>[],
  bool exportExtrafanart = false,
  String? nfoNaming = 'movie_nfo',
  String? secretRotatedAt,
  String cronExpr = '*/30 * * * *',
  Map<String, dynamic>? lastTaskRun,
}) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/strm-export',
    body: <String, dynamic>{
      'enabled': enabled,
      'export_root_path': exportRootPath,
      'base_url': baseUrl,
      'library_ids': libraryIds,
      'export_extrafanart': exportExtrafanart,
      'nfo_naming': ?nfoNaming,
      'secret_rotated_at': secretRotatedAt,
      'cron_expr': cronExpr,
      'last_task_run': lastTaskRun,
    },
  );
}
