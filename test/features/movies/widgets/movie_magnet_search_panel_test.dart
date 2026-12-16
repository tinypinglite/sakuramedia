import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/widgets/movie_magnet_search_panel.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'MovieMagnetSearchPanel renders eD2k protocol, hides seeders, and blocks incompatible candidates',
    (tester) async {
      final l10n = AppLocalizationsZh();
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/download-candidates',
        body: <Map<String, dynamic>>[
          <String, dynamic>{
            'source_uri':
                'ed2k://|file|DASS-151.mp4|6442450944|0123456789abcdef0123456789abcdef|/',
            'source_kind': 'ed2k',
            'has_compatible_client': true,
            'indexer_name': 'ltxlib',
            'indexer_kind': 'bt',
            'resolved_client_id': 2,
            'resolved_client_name': '115',
            'download_clients': const <Map<String, dynamic>>[
              <String, dynamic>{'id': 2, 'name': '115'},
            ],
            'movie_number': 'DASS-151',
            'title': 'DASS-151-LTX',
            'size_bytes': 6442450944,
            'seeders': 0,
            'selection_evaluation': const <String, dynamic>{
              'eligible': true,
              'rejection_reasons': <Map<String, dynamic>>[],
              'selection_rank': 1,
              'within_attempt_limit': true,
            },
          },
          <String, dynamic>{
            'source_uri':
                'ed2k://|file|DASS-151-alt.mp4|6442450944|abcdef0123456789abcdef0123456789|/',
            'source_kind': 'ed2k',
            'has_compatible_client': false,
            'indexer_name': 'bt-only',
            'indexer_kind': 'bt',
            'resolved_client_id': 1,
            'resolved_client_name': 'qB',
            'download_clients': const <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'qB'},
            ],
            'movie_number': 'DASS-151',
            'title': 'DASS-151-INCOMPAT',
            'size_bytes': 6442450944,
            'seeders': 0,
            'selection_evaluation': const <String, dynamic>{
              'eligible': false,
              'rejection_reasons': <Map<String, dynamic>>[
                <String, dynamic>{
                  'code': 'download_client_unsupported_source',
                  'message': '绑定的下载器不支持 eD2k 链接',
                  'field': 'source_kind',
                  'actual': 'ed2k',
                },
              ],
            },
          },
          <String, dynamic>{
            'source_uri': '',
            'source_kind': 'magnet',
            'has_compatible_client': true,
            'indexer_name': 'mteam',
            'indexer_kind': 'pt',
            'resolved_client_id': 1,
            'resolved_client_name': 'qB',
            'download_clients': const <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'qB'},
            ],
            'movie_number': 'DASS-151',
            'title': 'DASS-151-MISSING-URI',
            'size_bytes': 6442450944,
            'seeders': 5,
            'selection_evaluation': const <String, dynamic>{
              'eligible': false,
              'rejection_reasons': <Map<String, dynamic>>[
                <String, dynamic>{
                  'code': 'unsupported_download_source',
                  'message': '下载链接协议不受支持',
                },
              ],
            },
          },
        ],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const SizedBox(
          width: 720,
          height: 1200,
          child: MovieMagnetSearchPanel(movieNumber: 'DASS-151'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.widgetMovieMagnetSearchResources));
      await tester.pumpAndSettle();

      expect(
        find.text(
          '${l10n.widgetMovieMagnetProtocolLabel}: ${l10n.downloadResourceProtocolEd2k}',
        ),
        findsNWidgets(2),
      );
      expect(
        find.text(
          '${l10n.widgetMovieMagnetProtocolLabel}: ${l10n.downloadResourceProtocolMagnet}',
        ),
        findsOneWidget,
      );
      expect(
        find.text('${l10n.widgetMovieMagnetSeedersLabel}: 5'),
        findsOneWidget,
      );

      expect(find.text(l10n.widgetMovieMagnetSubmitDownload), findsOneWidget);
      expect(
        find.text(l10n.widgetMovieMagnetNoCompatibleClient),
        findsOneWidget,
      );
      expect(find.text(l10n.widgetMovieMagnetUriMissing), findsOneWidget);
      expect(
        find.text(l10n.downloadSelectionCandidateManualHint),
        findsNothing,
      );

      final disabledButton = tester.widget<AppButton>(
        find.widgetWithText(
          AppButton,
          l10n.widgetMovieMagnetNoCompatibleClient,
        ),
      );
      expect(disabledButton.onPressed, isNull);

      final missingUriButton = tester.widget<AppButton>(
        find.widgetWithText(AppButton, l10n.widgetMovieMagnetUriMissing),
      );
      expect(missingUriButton.onPressed, isNull);

      // 仅第一张可提交卡片的下载器下拉框保持启用；无兼容下载器与缺地址卡片均禁用。
      final clientSelects = tester
          .widgetList<AppSelectField<int>>(find.byType(AppSelectField<int>))
          .toList();
      expect(clientSelects, hasLength(3));
      expect(clientSelects[0].onChanged, isNotNull);
      expect(clientSelects[1].onChanged, isNull);
      expect(clientSelects[2].onChanged, isNull);
    },
  );
}
