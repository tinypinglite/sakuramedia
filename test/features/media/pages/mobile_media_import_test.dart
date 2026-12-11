import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/pages/media_import_page.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_picker_field.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  testWidgets('mobile JAV import browses and submits', (tester) async {
    final bundle = await _pumpPage(tester);
    _enqueueLibrary(bundle);
    _browse(bundle, [_entry('folder', '待导入影片目录', 'directory')]);
    _browse(bundle, []);
    final accepted = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/imports',
      responder: (_, _) => accepted.future,
    );

    await _tap(tester, 'media-import-create-button');
    expect(_submitButton(tester).onPressed, isNull);
    await _tap(tester, 'media-import-entry-0');
    await _tap(tester, 'media-import-picker-select-current-directory-button');
    await tester.tap(find.widgetWithText(AppButton, '开始导入'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_button(tester, 'media-import-create-button').onPressed, isNull);
    expect(bundle.adapter.hitCount('POST', '/imports'), 1);
    expect(bundle.adapter.requests.last.body, {
      'media_kind': 'jav',
      'library_id': 1,
      'source_ref': {'id': 'folder'},
      'source_label': '待导入影片目录',
      'source_disposition': 'keep',
    });

    accepted.complete(
      ResponseBody.fromString(
        jsonEncode({'task_run_id': 42, 'state': 'pending'}),
        202,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(_button(tester, 'media-import-create-button').onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
    'mobile video imports a file with a collection and source disposition',
    (tester) async {
      final bundle = await _pumpPage(tester);
      _enqueueLibrary(bundle);
      _browse(bundle, [_entry('file', '旅行记录与家庭影像的长文件名称.mp4', 'file')]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/video-collections',
        body: [
          {'id': 7, 'name': '旅行记录'},
        ],
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/imports',
        statusCode: 202,
        body: {'task_run_id': 43, 'state': 'pending'},
      );

      await _tap(tester, 'media-import-tab-video');
      await _tap(tester, 'media-import-create-button');
      expect(_submitButton(tester).onPressed, isNull);
      await _tap(tester, 'media-import-entry-0');
      await tester.ensureVisible(
        find.byKey(const Key('media-import-picker-source-disposition-select')),
      );
      await _tap(tester, 'media-import-picker-source-disposition-select');
      await tester.tap(find.text('导入成功后删除源文件').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(VideoCollectionPickerField));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppPickerIosRow, '旅行记录'));
      await tester.pumpAndSettle();
      await _tapSubmit(tester);

      final importRequest = bundle.adapter.requests.lastWhere(
        (request) => request.method == 'POST' && request.path == '/imports',
      );
      expect(importRequest.body, {
        'media_kind': 'video',
        'library_id': 1,
        'source_ref': {'id': 'file'},
        'source_label': '旅行记录与家庭影像的长文件名称.mp4',
        'source_disposition': 'delete_after_commit',
        'collection_id': 7,
      });
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'mobile import retries library and browse errors and can cancel',
    (tester) async {
      final bundle = await _pumpPage(tester);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/media-libraries',
        statusCode: 500,
      );
      _enqueueLibrary(bundle);
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/import-sources/browse',
        statusCode: 500,
      );
      _browse(bundle, []);

      await _tap(tester, 'media-import-create-button');
      await _tap(tester, 'media-import-library-retry-button');
      await _tap(tester, 'media-import-picker-browse-retry-button');
      expect(_submitButton(tester).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('POST', '/imports'), 0);
      expect(
        _button(tester, 'media-import-create-button').onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('failed mobile import shows feedback and allows a new attempt', (
    tester,
  ) async {
    final bundle = await _pumpPage(tester);
    _enqueueLibrary(bundle);
    _browse(bundle, [_entry('folder', '待导入目录', 'directory')]);
    _browse(bundle, []);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/imports',
      statusCode: 400,
      body: {
        'error': {'code': 'import_failed', 'message': '来源暂不可用，请重试'},
      },
    );

    await _tap(tester, 'media-import-create-button');
    await _tap(tester, 'media-import-entry-0');
    await _tap(tester, 'media-import-picker-select-current-directory-button');
    await _tapSubmit(tester);

    expect(_button(tester, 'media-import-create-button').onPressed, isNotNull);
    expect(_button(tester, 'media-import-create-button').isLoading, isFalse);
    expect(bundle.adapter.hitCount('POST', '/imports'), 1);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('displays philosophy notice and empty history state', (
    tester,
  ) async {
    await _pumpPage(tester, mobile: false);

    expect(
      find.byKey(const Key('media-import-create-jav-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('media-import-create-video-button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('media-import-tab-jav')), findsNothing);
    expect(
      find.byKey(const Key('media-import-philosophy-notice')),
      findsOneWidget,
    );
    expect(find.text('资源导入仅用于「托管媒体库」'), findsOneWidget);
    expect(find.textContaining('扫描媒体库'), findsOneWidget);
    expect(find.textContaining('不会持续监听或自动扫描原目录'), findsOneWidget);
    expect(find.byKey(const Key('media-import-active-section')), findsNothing);
    expect(find.byKey(const Key('media-import-history-empty')), findsOneWidget);
    expect(find.text('还没有手动导入记录'), findsOneWidget);
  });

  testWidgets(
    'desktop renders active and history import sections with metadata and summaries',
    (tester) async {
      await _pumpPage(
        tester,
        mobile: false,
        initialImports: _importsPage([
          _importRun(
            id: 101,
            mediaKind: 'jav',
            libraryName: '主媒体库',
            sourceLabel: '待整理 / 2026',
            sourceDisposition: 'keep',
            state: 'running',
            progressCurrent: 4,
            progressTotal: 10,
            progressText: '正在扫描文件 (4/10)',
          ),
          _importRun(
            id: 99,
            mediaKind: 'jav',
            libraryName: '主媒体库',
            sourceLabel: '旧盘 / 2025合集',
            sourceDisposition: 'keep',
            state: 'completed',
            importedCount: 5,
            skippedCount: 1,
            failedCount: 2,
            unresolvedFailedFileCount: 1,
            skippedFileCount: 1,
            hasWarning: true,
          ),
          _importRun(
            id: 98,
            mediaKind: 'video',
            libraryName: '视频媒体库',
            sourceLabel: '家庭录像',
            sourceDisposition: 'in_place',
            state: 'failed',
            errorMessage: '存储不可用',
          ),
        ], total: 3),
      );

      expect(
        find.byKey(const Key('media-import-active-section')),
        findsOneWidget,
      );
      expect(find.text('正在进行的导入'), findsOneWidget);
      expect(find.text('4/10 · 40%'), findsOneWidget);
      expect(find.text('正在扫描文件'), findsOneWidget);

      expect(
        find.byKey(const Key('media-import-history-list')),
        findsOneWidget,
      );
      expect(find.text('共 2 次'), findsOneWidget);
      expect(find.text('主媒体库 · 旧盘 / 2025合集 · 保留源文件'), findsOneWidget);
      expect(find.text('已导入 5 个 · 跳过 1 个 · 失败 2 个'), findsOneWidget);
      expect(find.text('视频媒体库 · 家庭录像 · 原地导入（不复制文件）'), findsOneWidget);
      expect(find.text('存储不可用'), findsOneWidget);
      expect(find.text('处理失败文件（1）'), findsOneWidget);

      // 已有导入记录时导入说明默认收起，可点击展开。
      expect(
        find.byKey(const Key('media-import-philosophy-notice')),
        findsNothing,
      );
      await _tap(tester, 'media-import-philosophy-toggle');
      expect(
        find.byKey(const Key('media-import-philosophy-notice')),
        findsOneWidget,
      );

      // Clean up active polling timer before ending test.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'submitting import refreshes active tasks and polls until terminal state',
    (tester) async {
      final bundle = await _pumpPage(tester);
      _enqueueLibrary(bundle);
      _browse(bundle, [_entry('folder', '新入库目录', 'directory')]);
      _browse(bundle, []);
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/imports',
        statusCode: 202,
        body: {
          'task_run_id': 55,
          'task_key': 'library_import',
          'state': 'pending',
        },
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/imports',
        body: _importsPage([
          _importRun(
            id: 55,
            mediaKind: 'jav',
            libraryName: '主媒体库',
            sourceLabel: '新入库目录',
            state: 'running',
            progressCurrent: 1,
            progressTotal: 2,
            progressText: '正在处理',
          ),
        ]),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/imports',
        body: _importsPage([
          _importRun(
            id: 55,
            mediaKind: 'jav',
            libraryName: '主媒体库',
            sourceLabel: '新入库目录',
            state: 'completed',
            importedCount: 3,
          ),
        ]),
      );

      await _tap(tester, 'media-import-create-button');
      await _tap(tester, 'media-import-entry-0');
      await _tap(tester, 'media-import-picker-select-current-directory-button');
      await _tapSubmit(tester);

      expect(
        find.byKey(const Key('media-import-active-section')),
        findsOneWidget,
      );
      expect(find.text('主媒体库 · 新入库目录 · 保留源文件'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('media-import-active-section')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('media-import-history-list')),
        findsOneWidget,
      );
      expect(find.text('已导入 3 个'), findsOneWidget);

      final hitsAfterTerminal = bundle.adapter.hitCount('GET', '/imports');
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      expect(bundle.adapter.hitCount('GET', '/imports'), hitsAfterTerminal);
    },
  );

  testWidgets('closing failed items dialog refreshes import history', (
    tester,
  ) async {
    final bundle = await _pumpPage(
      tester,
      mobile: false,
      initialImports: _importsPage([
        _importRun(
          id: 77,
          mediaKind: 'jav',
          libraryName: '主媒体库',
          sourceLabel: '失败目录',
          state: 'completed',
          importedCount: 1,
          failedCount: 1,
          unresolvedFailedFileCount: 1,
          hasWarning: true,
        ),
      ]),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports/77/failed-items',
      body: [
        {
          'id': 'f-1',
          'relative_path': 'bad.mp4',
          'size_bytes': 2048,
          'reason': 'movie_number_not_found',
          'kind': 'file',
          'state': 'pending',
          'last_retry_error': null,
          'can_manual_search': true,
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports',
      body: _importsPage([
        _importRun(
          id: 77,
          mediaKind: 'jav',
          libraryName: '主媒体库',
          sourceLabel: '失败目录',
          state: 'completed',
          importedCount: 2,
          failedCount: 1,
          unresolvedFailedFileCount: 0,
          hasWarning: true,
        ),
      ]),
    );

    await _tap(tester, 'media-import-task-failed-items-77');
    expect(find.byKey(const Key('import-failed-items-modal')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('media-import-task-failed-items-77')),
      findsNothing,
    );
    expect(find.text('已导入 2 个 · 失败 1 个'), findsOneWidget);
  });

  testWidgets('retries initial history load failure and loads more pages', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports',
      statusCode: 500,
      body: {
        'error': {'code': 'internal_error', 'message': '导入任务暂时不可用'},
      },
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports',
      body: _importsPage([
        for (var i = 1; i <= 20; i++)
          _importRun(
            id: 200 - i,
            mediaKind: 'jav',
            libraryName: '主媒体库',
            sourceLabel: '目录 $i',
            state: 'completed',
            importedCount: 1,
          ),
      ], total: 22),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports',
      body: _importsPage(
        [
          for (var i = 21; i <= 22; i++)
            _importRun(
              id: 200 - i,
              mediaKind: 'jav',
              libraryName: '主媒体库',
              sourceLabel: '目录 $i',
              state: 'completed',
              importedCount: 1,
            ),
        ],
        page: 2,
        total: 22,
      ),
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const MediaImportPage(),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('media-import-history-error')), findsOneWidget);
    expect(find.text('导入任务暂时不可用'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(AppButton, '重试'));
    await tester.tap(find.widgetWithText(AppButton, '重试'));
    await tester.pumpAndSettle();

    expect(find.text('主媒体库 · 目录 1 · 保留源文件'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('主媒体库 · 目录 22 · 保留源文件'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const Key('media-import-page')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('主媒体库 · 目录 22 · 保留源文件'), findsOneWidget);
    final importRequests = bundle.adapter.requests
        .where((r) => r.method == 'GET' && r.path == '/imports')
        .toList();
    expect(importRequests.length, 3);
    expect(importRequests.last.uri.queryParameters['page'], '2');
  });
}

AppButton _button(WidgetTester tester, String key) =>
    tester.widget<AppButton>(find.byKey(Key(key)));

AppButton _submitButton(WidgetTester tester) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, '开始导入'));

Future<void> _tapSubmit(WidgetTester tester) async {
  final finder = find.widgetWithText(AppButton, '开始导入');
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<TestApiBundle> _pumpPage(
  WidgetTester tester, {
  bool mobile = true,
  Map<String, dynamic>? initialImports,
}) async {
  final bundle = await createTestApiBundle();
  addTearDown(bundle.dispose);
  bundle.adapter.setFallbackJson(
    method: 'GET',
    path: '/imports',
    body: _importsPage(const []),
  );
  if (initialImports != null) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/imports',
      body: initialImports,
    );
  }
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: mobile,
    wrap: mobile
        ? (child) => Scaffold(
            body: SafeArea(
              child: Padding(
                padding: AppPageInsets.compactStandard,
                child: child,
              ),
            ),
          )
        : null,
    home: const MediaImportPage(),
  );
  await tester.pumpAndSettle();
  return bundle;
}

Map<String, dynamic> _importsPage(
  List<Map<String, dynamic>> items, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) => {
  'items': items,
  'page': page,
  'page_size': pageSize,
  'total': total ?? items.length,
};

Map<String, dynamic> _importRun({
  required int id,
  required String mediaKind,
  String? libraryName,
  String? sourceLabel,
  String sourceDisposition = 'keep',
  required String state,
  int? progressCurrent,
  int? progressTotal,
  String? progressText,
  int importedCount = 0,
  int skippedCount = 0,
  int failedCount = 0,
  int unresolvedFailedFileCount = 0,
  int skippedFileCount = 0,
  bool hasWarning = false,
  String? errorMessage,
}) => {
  'id': id,
  'task_name': mediaKind == 'jav' ? 'JAV媒体库导入' : '视频媒体库导入',
  'media_kind': mediaKind,
  'library_id': 1,
  'library_name': libraryName,
  'source_label': sourceLabel,
  'source_disposition': sourceDisposition,
  'state': state,
  'progress_current': progressCurrent,
  'progress_total': progressTotal,
  'progress_text': progressText,
  'result_text': null,
  'imported_count': importedCount,
  'skipped_count': skippedCount,
  'failed_count': failedCount,
  'unresolved_failed_file_count': unresolvedFailedFileCount,
  'skipped_file_count': skippedFileCount,
  'has_warning': hasWarning,
  'error_message': errorMessage,
  'started_at': '2026-12-06T10:00:00+08:00',
  'finished_at': state == 'running' || state == 'pending'
      ? null
      : '2026-12-06T10:01:05+08:00',
  'created_at': '2026-12-06T10:00:00+08:00',
  'updated_at': '2026-12-06T10:01:05+08:00',
};

void _enqueueLibrary(TestApiBundle bundle) => bundle.adapter.enqueueJson(
  method: 'GET',
  path: '/media-libraries',
  body: [
    {
      'id': 1,
      'name': '主媒体库',
      'provider_key': 'provider-a',
      'provider_config': {},
    },
  ],
);

void _browse(TestApiBundle bundle, List<Map<String, dynamic>> entries) =>
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/import-sources/browse',
      body: {'library_id': 1, 'entries': entries, 'next_cursor': null},
    );

Map<String, dynamic> _entry(String id, String name, String type) => {
  'source_ref': {'id': id},
  'name': name,
  'entry_type': type,
  'is_video': type == 'file',
  'size_bytes': type == 'file' ? 1024 : null,
};
