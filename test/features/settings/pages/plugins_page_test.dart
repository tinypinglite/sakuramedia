import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/settings/pages/plugins_page.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_market_content.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';
import '../support/plugin_test_data.dart';

void main() {
  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop loads installed plugins, toggles state, and switches tab',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: <Map<String, dynamic>>[pluginSummaryJson(enabled: true)],
      );
      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/system/plugins/demo_plugin',
        body: pluginSummaryJson(enabled: false),
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: kPluginMarketIndexUrl,
        body: const <String, dynamic>{
          'schema_version': 1,
          'plugins': <dynamic>[],
        },
      );

      await _pumpPage(tester, bundle, mobile: false);

      expect(find.byKey(const Key('plugins-tab-bar')), findsOneWidget);
      expect(find.byKey(const Key('plugins-list-card')), findsOneWidget);
      expect(find.text('演示插件'), findsOneWidget);
      expect(find.byKey(const Key('plugins-install-button')), findsOneWidget);
      expect(find.byType(AppSettingCreateCell), findsOneWidget);

      await tester.tap(find.byType(AppSwitch));
      await tester.pumpAndSettle();
      final patch = bundle.adapter.requests.singleWhere(
        (r) => r.method == 'PATCH' && r.path == '/system/plugins/demo_plugin',
      );
      expect(patch.uri.queryParameters['enabled'], 'false');

      // 若触发了重启提示弹窗，先关闭后再切标签页。
      final later = find.text('稍后');
      if (later.evaluate().isNotEmpty) {
        await tester.tap(later);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('插件市场'));
      await tester.pumpAndSettle();
      expect(find.byType(PluginMarketContent), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop renders empty state when no plugins installed', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: const <dynamic>[],
    );

    await _pumpPage(tester, bundle, mobile: false);

    expect(find.byKey(const Key('plugins-empty-state')), findsOneWidget);
    expect(find.byKey(const Key('plugins-install-button')), findsOneWidget);
    expect(find.byType(AppSettingCreateCell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mobile renders unified tabs, switch, create cell, and switches to market',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: <Map<String, dynamic>>[pluginSummaryJson(enabled: true)],
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: kPluginMarketIndexUrl,
        body: const <String, dynamic>{
          'schema_version': 1,
          'plugins': <dynamic>[],
        },
      );

      await _pumpPage(tester, bundle, mobile: true);

      expect(find.byKey(const Key('mobile-settings-plugins')), findsOneWidget);
      expect(find.byKey(const Key('plugins-tab-bar')), findsOneWidget);
      expect(find.byKey(const Key('plugins-list-card')), findsOneWidget);
      expect(
        find.byKey(const Key('mobile-plugins-market-button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('mobile-plugins-install-button')),
        findsOneWidget,
      );
      expect(find.byType(AppSettingCreateCell), findsOneWidget);
      expect(find.byType(AppSwitch), findsOneWidget);

      await tester.tap(find.text('插件市场'));
      await tester.pumpAndSettle();
      expect(find.byType(PluginMarketContent), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile initialTabIndex opens market tab directly', (
    tester,
  ) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: const <dynamic>[],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: kPluginMarketIndexUrl,
      body: const <String, dynamic>{
        'schema_version': 1,
        'plugins': <dynamic>[],
      },
    );

    await _pumpPage(tester, bundle, mobile: true, initialTabIndex: 1);

    expect(find.byKey(const Key('plugins-tab-bar')), findsOneWidget);
    expect(find.byType(PluginMarketContent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile renders error state and retries loading', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      statusCode: 500,
      body: const <String, dynamic>{'detail': 'failed'},
    );

    await _pumpPage(tester, bundle, mobile: true);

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
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  TestApiBundle bundle, {
  required bool mobile,
  int initialTabIndex = 0,
}) async {
  await pumpWithProviders(
    tester,
    home: PluginsPage(
      mobile: mobile,
      active: true,
      initialTabIndex: initialTabIndex,
    ),
    bundle: bundle,
    mobile: mobile,
  );
  await tester.pumpAndSettle();
}
