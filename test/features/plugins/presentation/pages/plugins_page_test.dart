import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/settings/pages/plugins_page.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/theme.dart';

import '../../../../support/logged_in_session_store.dart';
import '../../../../support/preview_helpers.dart';
import '../../../../support/test_api_bundle.dart';
import '../../support/plugin_test_data.dart';

void main() {
  late SessionStore sessionStore;
  late TestApiBundle bundle;

  setUp(() async {
    sessionStore = await buildLoggedInSessionStore();
    bundle = await createTestApiBundle(sessionStore);
  });

  tearDown(() {
    bundle.dispose();
    sessionStore.dispose();
  });

  List<Override> pluginsApiOverride() => <Override>[
    pluginsApiProvider.overrideWithValue(
      PluginsApi(apiClient: bundle.apiClient),
    ),
  ];

  testWidgets('desktop plugin with capabilities opens the test dialog', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: <Map<String, dynamic>>[
        pluginSummaryJson(
          enabled: true,
          testCapabilities: <String>['metadata'],
          testMovieNumber: 'SSIS-001',
        ),
      ],
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: false, active: true),
      size: const Size(1100, 760),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
    );

    expect(find.byKey(const Key('plugins-tab-bar')), findsOneWidget);
    expect(find.byKey(const Key('plugins-list-card')), findsOneWidget);

    await tester.tap(find.byKey(const Key('plugin-test-button-demo_plugin')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plugin-test-dialog')), findsOneWidget);
  });

  testWidgets('desktop plugin settings save shows restart notice', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: <Map<String, dynamic>>[pluginSummaryJson(enabled: true)],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins/demo_plugin/settings',
      body: <String, dynamic>{
        'settings': <String, dynamic>{},
        'defaults': <String, dynamic>{},
      },
    );
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/plugins/demo_plugin/settings',
      body: <String, dynamic>{'settings': <String, dynamic>{}},
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: false, active: true),
      size: const Size(1100, 760),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
      extraOverrides: pluginsApiOverride(),
    );

    await tester.tap(find.byKey(const Key('plugin-row-demo_plugin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plugin-settings-dialog')), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('plugin-settings-dialog')),
        matching: find.text('保存'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('plugin-restart-notice-dialog')),
      findsOneWidget,
    );
  });

  testWidgets('desktop renders empty state when no plugins installed', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: const <dynamic>[],
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: false, active: true),
      size: const Size(1100, 760),
      theme: buildSakuraDesktopThemeData(),
      platform: TargetPlatform.macOS,
      bundle: bundle,
    );

    expect(find.byKey(const Key('plugins-empty-state')), findsOneWidget);
  });

  testWidgets('mobile plugin settings save shows restart notice', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: <Map<String, dynamic>>[pluginSummaryJson(enabled: true)],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins/demo_plugin/settings',
      body: <String, dynamic>{
        'settings': <String, dynamic>{},
        'defaults': <String, dynamic>{},
      },
    );
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/plugins/demo_plugin/settings',
      body: <String, dynamic>{'settings': <String, dynamic>{}},
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: true),
      size: const Size(390, 844),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      extraOverrides: pluginsApiOverride(),
    );

    expect(find.byKey(const Key('mobile-settings-plugins')), findsOneWidget);
    await tester.tap(find.widgetWithText(MobileEntityListCard, '演示插件'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('mobile-plugin-settings-drawer-demo_plugin')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('mobile-plugin-settings-drawer-demo_plugin')),
        matching: find.text('保存'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('plugin-restart-notice-dialog')),
      findsOneWidget,
    );
  });

  testWidgets('mobile plugin with capabilities opens the test drawer', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: <Map<String, dynamic>>[
        pluginSummaryJson(
          enabled: true,
          testCapabilities: <String>['metadata'],
          testMovieNumber: 'SSIS-001',
        ),
      ],
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: true),
      size: const Size(390, 844),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      extraOverrides: pluginsApiOverride(),
    );

    await tester.tap(find.byKey(const Key('mobile-plugin-more-demo_plugin')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('mobile-plugin-actions-drawer-demo_plugin')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('mobile-plugin-test-demo_plugin')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('plugin-test-drawer-demo_plugin')),
      findsOneWidget,
    );
  });

  testWidgets('mobile renders error state and retries loading', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      statusCode: 500,
      body: <String, dynamic>{'detail': 'failed'},
    );

    await pumpPreviewApp(
      tester,
      home: const PluginsPage(mobile: true),
      size: const Size(390, 844),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      extraOverrides: pluginsApiOverride(),
    );

    expect(find.byKey(const Key('mobile-plugins-error-state')), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: const <dynamic>[],
    );
    final retryButton = find.byKey(const Key('mobile-plugins-retry-button'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('mobile-plugins-empty-state')), findsOneWidget);
  });
}
