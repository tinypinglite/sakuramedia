import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/settings/providers/plugin_market_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';
import '../support/plugin_market_test_data.dart';
import '../support/plugin_test_data.dart';

void main() {
  test('pluginMarketStatus classifies installed, updatable, newer and unparsable versions', () {
    final item = pluginMarketItemDto(version: '1.1.0');
    expect(pluginMarketStatus(item, null), PluginMarketStatus.notInstalled);
    expect(
      pluginMarketStatus(item, pluginSummaryDto(version: '1.1.0')),
      PluginMarketStatus.installed,
    );
    expect(
      pluginMarketStatus(item, pluginSummaryDto(version: '1.0.0')),
      PluginMarketStatus.updateAvailable,
    );
    expect(
      pluginMarketStatus(item, pluginSummaryDto(version: '1.2.0')),
      PluginMarketStatus.installed,
    );
    expect(
      pluginMarketStatus(
        pluginMarketItemDto(version: 'dev'),
        pluginSummaryDto(version: '1.0.0'),
      ),
      PluginMarketStatus.installed,
    );
  });

  group('PluginMarket', () {
    late TestApiBundle bundle;
    late ProviderContainer container;

    setUp(() async {
      bundle = await createTestApiBundle();
      container = ProviderContainer(
        overrides: bundle.riverpodOverrides(),
        retry: (_, __) => null,
      );
    });

    tearDown(() {
      container.dispose();
      bundle.dispose();
    });

    void enqueueCatalog([List<Map<String, dynamic>>? plugins]) {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: kPluginMarketIndexUrl,
        body: pluginMarketIndexJson(plugins: plugins),
      );
    }

    Future<void> primeMarketAndInstalled({
      required List<Map<String, dynamic>> initialInstalled,
      List<Map<String, dynamic>>? updatedInstalled,
    }) async {
      enqueueCatalog();
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: initialInstalled,
      );
      if (updatedInstalled != null) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/system/plugins',
          body: updatedInstalled,
        );
      }
      await container.read(pluginsProvider.future);
      await container.read(pluginMarketProvider.future);
    }

    test('loads catalog, filters across ids and i18n variants, and ignores language switch', () async {
      enqueueCatalog(<Map<String, dynamic>>[
        pluginMarketItemJson(
          pluginId: 'sakuramedia_115_provider',
          displayName: '115 网盘',
        ),
        pluginMarketItemJson(
          pluginId: 'sakuramedia_javbus_metadata',
          displayName: 'JavBus',
          displayNameI18n: const {'zh-CN': 'JavBus', 'en': 'JavBus Metadata'},
          descriptionI18n: const {
            'zh-CN': '按番号补全元数据',
            'en': 'Fills in movie metadata by movie number',
          },
        ),
      ]);
      await container.read(pluginMarketProvider.future);

      final notifier = container.read(pluginMarketProvider.notifier);
      notifier.setKeyword('javbus');
      expect(
        container.read(pluginMarketProvider).requireValue.visiblePlugins.single.pluginId,
        'sakuramedia_javbus_metadata',
      );
      notifier.setKeyword('metadata');
      expect(
        container.read(pluginMarketProvider).requireValue.visiblePlugins.single.pluginId,
        'sakuramedia_javbus_metadata',
      );
      notifier.setKeyword('');
      expect(
        container.read(pluginMarketProvider).requireValue.visiblePlugins,
        hasLength(2),
      );

      await container
          .read(appLanguageControllerProvider.notifier)
          .setLanguage(AppLanguage.en);
      expect(bundle.adapter.hitCount('GET', kPluginMarketIndexUrl), 1);
    });

    test('install and upgrade download zip, upload with sha256 and reload installed list', () async {
      final item = pluginMarketItemDto();
      final downloadUrl = item.latest!.downloadUrl;
      await primeMarketAndInstalled(
        initialInstalled: const [],
        updatedInstalled: [pluginSummaryJson(version: '1.1.0')],
      );
      bundle.adapter.enqueueBytes(
        method: 'GET',
        path: downloadUrl,
        body: Uint8List.fromList(<int>[80, 75, 3, 4]),
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/plugins',
        body: const <String, dynamic>{},
      );

      await container.read(pluginMarketProvider.notifier).install(item);

      final installForm = bundle.adapter.requests
          .firstWhere((r) => r.method == 'POST' && r.path == '/system/plugins')
          .body as FormData;
      expect(installForm.files.single.value.filename, 'demo_plugin-1.1.0.zip');
      expect(
        Map.fromEntries(installForm.fields)['sha256'],
        item.latest!.sha256,
      );
      expect(container.read(pluginMarketProvider).requireValue.busyPluginIds, isEmpty);
      expect(container.read(pluginsProvider).requireValue.plugins.single.version, '1.1.0');

      bundle.adapter.enqueueBytes(
        method: 'GET',
        path: downloadUrl,
        body: Uint8List.fromList(<int>[80, 75, 3, 4]),
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/plugins/demo_plugin/upgrade',
        body: const <String, dynamic>{'version': '1.2.0'},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        body: [pluginSummaryJson(version: '1.2.0')],
      );

      await container.read(pluginMarketProvider.notifier).upgrade(item);

      final upgradeForm = bundle.adapter.requests
          .firstWhere(
            (r) => r.method == 'POST' && r.path == '/system/plugins/demo_plugin/upgrade',
          )
          .body as FormData;
      expect(upgradeForm.files.single.value.filename, 'demo_plugin-1.1.0.zip');
      expect(Map.fromEntries(upgradeForm.fields)['sha256'], item.latest!.sha256);
      expect(container.read(pluginsProvider).requireValue.plugins.single.version, '1.2.0');
    });

    test('failed install rethrows and clears busy state', () async {
      final item = pluginMarketItemDto();
      await primeMarketAndInstalled(initialInstalled: const []);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: item.latest!.downloadUrl,
        statusCode: 500,
        body: const <String, dynamic>{},
      );

      await expectLater(
        container.read(pluginMarketProvider.notifier).install(item),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(pluginMarketProvider).requireValue.busyPluginIds, isEmpty);
    });
  });
}
