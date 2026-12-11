import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_wizard.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

import '../../../support/logged_in_session_store.dart';
import '../../../support/preview_helpers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore sessionStore;
  late TestApiBundle bundle;

  setUp(() async {
    sessionStore = await buildLoggedInSessionStore();
    bundle = await createTestApiBundle(sessionStore);
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <dynamic>[],
    );
  });

  tearDown(() {
    bundle.dispose();
    sessionStore.dispose();
  });

  List<StorageProviderCatalogDto> buildProviders() => const [
    StorageProviderCatalogDto(
      providerKey: 'cloud115',
      displayName: '115 网盘',
      supportsExternalScan: true,
      supportsExternalScanSidecars: false,
      supportsConnectionBrowse: true,
    ),
    StorageProviderCatalogDto(
      providerKey: 'local',
      displayName: '本地存储',
      supportsExternalScan: true,
      supportsExternalScanSidecars: true,
      supportsConnectionBrowse: true,
    ),
  ];

  StorageConnectionDto buildCloudConnection({int id = 1}) =>
      StorageConnectionDto(
        id: id,
        name: '115主账号',
        providerKey: 'cloud115',
        providerDisplayName: '115 网盘',
        supportsExternalScan: true,
        supportsExternalScanSidecars: false,
        supportsConnectionBrowse: true,
      );

  StorageConnectionDto buildLocalConnection({int id = 2}) =>
      StorageConnectionDto(
        id: id,
        name: '本地磁盘',
        providerKey: 'local',
        providerDisplayName: '本地存储',
        supportsExternalScan: true,
        supportsExternalScanSidecars: true,
        supportsConnectionBrowse: true,
      );

  testWidgets('不支持侧车的网盘连接编辑外部扫描 JAV 库时隐藏侧车开关并清零提交值', (tester) async {
    final cloudConn = buildCloudConnection();
    final initialLibrary = MediaLibraryDto(
      id: 10,
      name: '115 JAV 库',
      connectionId: cloudConn.id,
      connectionName: cloudConn.name,
      providerKey: 'cloud115',
      libraryMode: 'external_scan',
      contentKind: 'jav',
      libraryConfig: const <String, dynamic>{
        'scan_roots': <Map<String, dynamic>>[
          <String, dynamic>{
            'root_key': 'r1',
            'root_ref': <String, dynamic>{'cid': '100'},
            'display_path': '/jav',
          },
        ],
      },
      scanSettings: const <String, dynamic>{
        'auto_scan_enabled': true,
        'scan_interval_minutes': 1440,
        'prefer_local_nfo': true,
        'fallback_online_scrape': true,
        'lock_nfo_metadata': true,
        'import_sidecar_extrafanart': true,
        'import_sidecar_subtitles': true,
      },
      createdAt: null,
      updatedAt: null,
    );

    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/media-libraries/10',
      body: <String, dynamic>{
        'id': 10,
        'name': '115 JAV 库',
        'connection_id': cloudConn.id,
        'connection_name': cloudConn.name,
        'provider_key': 'cloud115',
        'library_mode': 'external_scan',
        'content_kind': 'jav',
        'library_config': initialLibrary.libraryConfig,
        'scan_settings': <String, dynamic>{
          'auto_scan_enabled': true,
          'scan_interval_minutes': 1440,
          'prefer_local_nfo': false,
          'fallback_online_scrape': true,
          'lock_nfo_metadata': false,
          'import_sidecar_extrafanart': false,
          'import_sidecar_subtitles': false,
        },
      },
    );

    await pumpPreviewApp(
      tester,
      home: _WizardHost(
        connections: [cloudConn],
        providers: buildProviders(),
        initialLibrary: initialLibrary,
      ),
      size: const Size(1100, 960),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
    );

    await tester.tap(find.byKey(const Key('open-media-library-wizard')));
    await tester.pumpAndSettle();

    expect(
      find.text('识别文件名中的番号并通过在线元数据刮削入库（当前存储不支持读取同目录 NFO、封面与外挂字幕）。'),
      findsOneWidget,
    );
    expect(find.text('识别番号，优先读取同目录 NFO 与封面，无 NFO 时可回退在线刮削。'), findsNothing);
    expect(find.text('优先读取同目录 NFO 与本地封面'), findsNothing);
    expect(find.text('锁定 NFO 元数据不被自动刷新覆盖'), findsNothing);
    expect(find.text('同步导入 extrafanart 剧照'), findsNothing);
    expect(find.text('自动导入同目录外挂字幕'), findsNothing);
    expect(find.text('扫描时自动在线刮削元数据'), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));

    final patchRequest = bundle.adapter.requests.firstWhere(
      (req) => req.method == 'PATCH' && req.path == '/media-libraries/10',
    );
    final scanSettings =
        patchRequest.body['scan_settings'] as Map<String, dynamic>;
    expect(scanSettings['prefer_local_nfo'], isFalse);
    expect(scanSettings['fallback_online_scrape'], isTrue);
    expect(scanSettings['lock_nfo_metadata'], isFalse);
    expect(scanSettings['import_sidecar_extrafanart'], isFalse);
    expect(scanSettings['import_sidecar_subtitles'], isFalse);
  });

  testWidgets('新建向导在不支持侧车与支持侧车连接间切换时联动显示开关与默认值', (tester) async {
    final cloudConn = buildCloudConnection(id: 1);
    final localConn = buildLocalConnection(id: 2);

    await pumpPreviewApp(
      tester,
      home: _WizardHost(
        connections: [cloudConn, localConn],
        providers: buildProviders(),
      ),
      size: const Size(1100, 960),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
    );

    await tester.tap(find.byKey(const Key('open-media-library-wizard')));
    await tester.pumpAndSettle();

    // 默认是托管库，先切换到扫描媒体库。
    await tester.tap(find.text('托管媒体库'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('扫描媒体库'));
    await tester.pumpAndSettle();

    // 当前选中的是 115 连接（不支持侧车）。
    expect(find.text('扫描时自动在线刮削元数据'), findsOneWidget);
    expect(find.text('优先读取同目录 NFO 与本地封面'), findsNothing);

    // 切换到本地连接（支持侧车）。
    await tester.tap(find.text('115主账号 (115 网盘)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本地磁盘 (本地存储)'));
    await tester.pumpAndSettle();

    expect(find.text('识别番号，优先读取同目录 NFO 与封面，无 NFO 时可回退在线刮削。'), findsOneWidget);
    expect(find.text('优先读取同目录 NFO 与本地封面'), findsOneWidget);
    expect(find.text('无 NFO 时自动回退在线刮削'), findsOneWidget);
    expect(find.text('锁定 NFO 元数据不被自动刷新覆盖'), findsOneWidget);
    expect(find.text('同步导入 extrafanart 剧照'), findsOneWidget);
    expect(find.text('自动导入同目录外挂字幕'), findsOneWidget);

    bool switchValue(String label) {
      final cell = find.ancestor(
        of: find.text(label),
        matching: find.byType(AppSettingCell),
      );
      final toggle = tester.widget<AppSwitch>(
        find.descendant(of: cell, matching: find.byType(AppSwitch)),
      );
      return toggle.value;
    }

    expect(switchValue('优先读取同目录 NFO 与本地封面'), isTrue);
    expect(switchValue('无 NFO 时自动回退在线刮削'), isTrue);
    expect(switchValue('锁定 NFO 元数据不被自动刷新覆盖'), isTrue);
    expect(switchValue('同步导入 extrafanart 剧照'), isFalse);
    expect(switchValue('自动导入同目录外挂字幕'), isTrue);
  });
}

class _WizardHost extends StatelessWidget {
  const _WizardHost({
    required this.connections,
    required this.providers,
    this.initialLibrary,
  });

  final List<StorageConnectionDto> connections;
  final List<StorageProviderCatalogDto> providers;
  final MediaLibraryDto? initialLibrary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AppButton(
        key: const Key('open-media-library-wizard'),
        label: 'open',
        onPressed: () => showMediaLibraryWizard(
          context,
          mobile: false,
          connections: connections,
          providers: providers,
          initialLibrary: initialLibrary,
        ),
      ),
    );
  }
}
