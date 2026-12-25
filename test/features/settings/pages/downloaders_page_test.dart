import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/pages/downloaders_page.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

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
    'desktop editor locks modal cleanly while create request is in flight',
    (tester) async {
      _enqueueDownloaders(bundle);
      final createCompleter = Completer<ResponseBody>();
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/download-clients',
        responder: (_, _) => createCompleter.future,
      );

      await pumpWithProviders(
        tester,
        home: const DownloadersPage(mobile: false),
        bundle: bundle,
        mobile: false,
      );
      await tester.pumpAndSettle();

      expect(find.text('qB'), findsOneWidget);
      expect(bundle.adapter.hitCount('GET', '/download-clients'), 1);
      expect(bundle.adapter.hitCount('GET', '/media-libraries'), 1);
      expect(bundle.adapter.hitCount('GET', '/media-libraries/providers'), 1);

      await tester.tap(
        find.byKey(const Key('configuration-download-client-create-button')),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(AppTextField, '名称'),
        'Transmission',
      );
      await tester.tap(find.text('保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(bundle.adapter.hitCount('POST', '/download-clients'), 1);

      // 请求在途时锁定关闭按钮，避免表单状态与请求脱离。
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(find.widgetWithText(AppTextField, '名称'), findsOneWidget);

      createCompleter.complete(
        ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'id': 2,
            'name': 'Transmission',
            'library_id': 1,
            'provider_config': <String, dynamic>{},
            'created_at': '2026-03-08T09:30:00Z',
            'updated_at': '2026-03-08T10:30:00Z',
          }),
          201,
          headers: const <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppTextField, '名称'), findsNothing);
      dismissAllToast();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile renders unified list without guide tab and opens editor on row tap',
    (tester) async {
      _enqueueDownloaders(bundle);

      await pumpWithProviders(
        tester,
        home: const DownloadersPage(mobile: true),
        bundle: bundle,
        mobile: true,
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('mobile-settings-downloaders')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('mobile-downloaders-tab-guide')),
        findsNothing,
      );
      expect(find.byKey(const Key('download-client-card-1')), findsOneWidget);
      expect(find.byKey(const Key('download-client-delete-1')), findsOneWidget);
      expect(
        find.byKey(const Key('configuration-download-client-create-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('download-client-card-1')));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppTextField, '名称'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

void _enqueueDownloaders(TestApiBundle bundle) {
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/download-clients',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': 'qB',
        'library_id': 1,
        'provider_config': <String, dynamic>{'endpoint': 'http://qb'},
        'created_at': '2026-03-08T09:30:00Z',
        'updated_at': '2026-03-08T10:30:00Z',
      },
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-libraries',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': 'Main library',
        'provider_key': 'demo',
        'provider_config': <String, dynamic>{'root': '/media/main'},
        'created_at': '2026-03-08T09:30:00Z',
        'updated_at': '2026-03-08T10:30:00Z',
      },
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/media-libraries/providers',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{
        'provider_key': 'demo',
        'display_name': 'Demo provider',
        'library_config_fields': <dynamic>[],
        'download_config_fields': <dynamic>[],
      },
    ],
  );
}
