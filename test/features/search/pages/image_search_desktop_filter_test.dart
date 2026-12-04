import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/search/pages/image_search_page.dart';
import 'package:sakuramedia/features/search/widgets/image_search_filter_panel.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore session;
  late TestApiBundle bundle;

  setUp(() async {
    session = SessionStore.inMemory();
    await session.saveBaseUrl('https://api.example.com');
    await session.saveTokens(
      accessToken: 'test',
      refreshToken: 'test',
      expiresAt: DateTime(2099),
    );
    bundle = await createTestApiBundle(session);
    _enqueueSession(bundle, '/image-search/sessions');
  });

  tearDown(() {
    bundle.dispose();
    session.dispose();
  });

  testWidgets('desktop filter edits are applied and reset explicitly', (
    tester,
  ) async {
    await _pumpImageSearch(tester, bundle);
    expect(
      bundle.adapter.hitCount('POST', '/image-search/sessions'),
      1,
      reason: bundle.adapter.requests
          .map((request) => '${request.method} ${request.path}')
          .join(', '),
    );

    await tester.tap(
      find.byKey(const Key('desktop-image-search-toggle-filter')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ImageSearchFilterPanel), findsOneWidget);

    await tester.tap(find.text('剧情图'));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/image-search/sessions'), 1);
    expect(bundle.adapter.hitCount('POST', '/image-search/plot-sessions'), 0);

    await tester.tap(find.byKey(const Key('image-search-filter-apply')));
    await tester.pumpAndSettle();
    expect(find.byType(ImageSearchFilterPanel), findsNothing);
    expect(bundle.adapter.hitCount('POST', '/image-search/plot-sessions'), 1);
    expect(bundle.adapter.hitCount('POST', '/image-search/sessions'), 1);

    await tester.tap(
      find.byKey(const Key('desktop-image-search-toggle-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('image-search-filter-reset')));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/image-search/plot-sessions'), 1);

    await tester.tap(find.byKey(const Key('image-search-filter-apply')));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/image-search/sessions'), 2);
    expect(bundle.adapter.hitCount('POST', '/image-search/plot-sessions'), 1);

    _enqueueSession(bundle, '/image-search/cover-sessions');
    await tester.tap(
      find.byKey(const Key('desktop-image-search-toggle-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('封面图'));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/image-search/cover-sessions'), 0);

    await tester.tap(find.byKey(const Key('image-search-filter-apply')));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('POST', '/image-search/cover-sessions'), 1);
  });

  testWidgets('actor selection stays in the draft until apply', (tester) async {
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/actors',
      responder: (_, _) async => _jsonResponse(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': '演员 A',
            'alias_name': '演员 A',
            'profile_image': null,
            'is_subscribed': true,
          },
        ],
        'page': 1,
        'page_size': 200,
        'total': 1,
      }),
    );
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/actors/1/movie-ids',
      responder: (_, _) async => _jsonResponse(<int>[789]),
    );
    _enqueueSession(bundle, '/image-search/sessions');

    await _pumpImageSearch(tester, bundle);
    expect(
      bundle.adapter.hitCount('POST', '/image-search/sessions'),
      1,
      reason: bundle.adapter.requests
          .map((request) => '${request.method} ${request.path}')
          .join(', '),
    );

    await tester.tap(
      find.byKey(const Key('desktop-image-search-toggle-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅包含所选'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('image-search-filter-select-actors')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppDesktopDialog), findsOneWidget);
    await tester.tap(find.widgetWithText(AppPickerIosRow, '演员 A'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppDesktopDialog),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(bundle.adapter.hitCount('POST', '/image-search/sessions'), 1);
    expect(find.byKey(const Key('image-search-filter-apply')), findsOneWidget);

    await tester.tap(find.byKey(const Key('image-search-filter-apply')));
    await tester.pumpAndSettle();
    expect(bundle.adapter.hitCount('GET', '/actors/1/movie-ids'), 1);
    expect(bundle.adapter.hitCount('POST', '/image-search/sessions'), 2);
    expect(find.byType(ImageSearchFilterPanel), findsNothing);
  });

  testWidgets('pending_thumbnails > 0 时展示后台建立索引轻提示', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      body: const <String, dynamic>{
        'enabled': true,
        'healthy': true,
        'embedding_service': <String, dynamic>{'healthy': true},
        'indexing': <String, dynamic>{
          'pending_thumbnails': 12,
          'failed_thumbnails': 0,
        },
        'index_space': <String, dynamic>{
          'state': 'ready',
          'is_rebuilding': false,
        },
      },
    );

    await _pumpImageSearch(tester, bundle);

    expect(
      find.text('当前还有 12 张图片正在后台建立索引，新入库影片稍后才能被搜到，可在「任务中心」查看进度。'),
      findsOneWidget,
    );
  });

  testWidgets('is_rebuilding 为 true 时展示重建中提示且优先于待索引提示', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      body: const <String, dynamic>{
        'enabled': true,
        'healthy': true,
        'embedding_service': <String, dynamic>{'healthy': true},
        'indexing': <String, dynamic>{
          'pending_thumbnails': 12,
          'failed_thumbnails': 0,
        },
        'index_space': <String, dynamic>{
          'state': 'rebuild_required',
          'is_rebuilding': true,
        },
      },
    );

    await _pumpImageSearch(tester, bundle);

    expect(find.text('图搜索索引正在后台重建，期间搜索结果可能暂不完整，请稍候。'), findsOneWidget);
  });

  testWidgets('index_space 为 rebuild_required 时展示暂停并引导去系统维护重建', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      body: const <String, dynamic>{
        'enabled': true,
        'healthy': true,
        'embedding_service': <String, dynamic>{'healthy': true},
        'indexing': <String, dynamic>{
          'pending_thumbnails': 5,
          'failed_thumbnails': 0,
        },
        'index_space': <String, dynamic>{
          'state': 'rebuild_required',
          'is_rebuilding': false,
        },
      },
    );

    await _pumpImageSearch(tester, bundle);

    expect(
      find.text('嵌入空间已变更，图搜索已暂停。请前往「系统设置 → 系统维护」重建图搜索索引。'),
      findsOneWidget,
    );
  });
}

Future<void> _pumpImageSearch(WidgetTester tester, TestApiBundle bundle) async {
  await pumpWithProviders(
    tester,
    home: ImageSearchContent(
      surfaceColor: Colors.transparent,
      fallbackPath: '/desktop/image-search',
      initialFileName: 'query.png',
      initialFileBytes: Uint8List.fromList(const <int>[1, 2, 3]),
      initialMimeType: 'image/png',
      imagePicker: (_) async => null,
    ),
    bundle: bundle,
    theme: buildSakuraDesktopThemeData(),
    physicalSize: const Size(1100, 760),
  );
  await tester.pumpAndSettle();
}

void _enqueueSession(TestApiBundle bundle, String path) {
  bundle.adapter.enqueueResponder(
    method: 'POST',
    path: path,
    responder: (_, _) async => _jsonResponse(<String, dynamic>{
      'session_id': 'session-${bundle.adapter.hitCount('POST', path)}',
      'status': 'ready',
      'page_size': 20,
      'next_cursor': null,
      'expires_at': '2099-01-01T00:00:00Z',
      'items': <dynamic>[],
    }),
  );
}

ResponseBody _jsonResponse(Object body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    200,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}
