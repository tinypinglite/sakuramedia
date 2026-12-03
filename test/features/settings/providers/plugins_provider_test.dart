import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';
import '../support/plugin_market_test_data.dart';
import '../support/plugin_test_data.dart';

const _customReleaseUrl =
    'https://api.github.com/repos/example/custom_plugin/releases/latest';
const _marketReleaseUrl = '$kPluginMarketBaseUrl/releases/demo_plugin.json';
const _assetUrl = 'https://github.com/example/demo/download.zip';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  void enqueueList(List<Map<String, dynamic>> plugins) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: plugins,
    );
  }

  void enqueueMarketIndex(List<Map<String, dynamic>> plugins) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: kPluginMarketIndexUrl,
      body: pluginMarketIndexJson(plugins: plugins),
    );
  }

  test(
    'setEnabled replaces item on success and preserves list on failure',
    () async {
      enqueueList([pluginSummaryJson(enabled: false)]);
      await container.read(pluginsProvider.future);

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/system/plugins/demo_plugin',
        body: pluginSummaryJson(enabled: true),
      );
      await container
          .read(pluginsProvider.notifier)
          .setEnabled('demo_plugin', true);
      var state = container.read(pluginsProvider).requireValue;
      expect(state.plugins.single.enabled, isTrue);
      expect(state.busyPluginIds, isEmpty);

      bundle.adapter.enqueueJson(
        method: 'PATCH',
        path: '/system/plugins/demo_plugin',
        statusCode: 500,
        body: const <String, dynamic>{},
      );
      await expectLater(
        container
            .read(pluginsProvider.notifier)
            .setEnabled('demo_plugin', false),
        throwsA(isA<ApiException>()),
      );
      state = container.read(pluginsProvider).requireValue;
      expect(state.plugins.single.enabled, isTrue);
      expect(state.busyPluginIds, isEmpty);
    },
  );

  test(
    'install reloads list on success and keeps old list if refresh fails',
    () async {
      enqueueList(const []);
      await container.read(pluginsProvider.future);

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/plugins',
        body: const <String, dynamic>{},
      );
      enqueueList([pluginSummaryJson()]);
      expect(
        await container
            .read(pluginsProvider.notifier)
            .install(
              fileBytes: Uint8List.fromList([80, 75]),
              fileName: 'demo.zip',
            ),
        isTrue,
      );
      expect(
        container.read(pluginsProvider).requireValue.plugins,
        hasLength(1),
      );

      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/plugins',
        body: const <String, dynamic>{},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/system/plugins',
        statusCode: 500,
        body: const <String, dynamic>{},
      );
      expect(
        await container
            .read(pluginsProvider.notifier)
            .install(
              fileBytes: Uint8List.fromList([80, 75]),
              fileName: 'demo2.zip',
            ),
        isFalse,
      );
      final state = container.read(pluginsProvider).requireValue;
      expect(state.plugins, hasLength(1));
      expect(state.isInstalling, isFalse);
    },
  );

  test(
    'checkUpdates makes no requests when no plugins are installed',
    () async {
      enqueueList(const []);
      await container.read(pluginsProvider.future);

      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isTrue,
      );
      expect(bundle.adapter.hitCount('GET', kPluginMarketIndexUrl), 0);
    },
  );

  test(
    'checkUpdates compares market plugins via one index request and fetches notes only for updates',
    () async {
      const upToDateReleaseUrl =
          '$kPluginMarketBaseUrl/releases/plugin_up_to_date.json';
      const outdatedReleaseUrl =
          '$kPluginMarketBaseUrl/releases/plugin_outdated.json';
      enqueueList([
        pluginSummaryJson(
          pluginId: 'plugin_up_to_date',
          version: '1.2.0',
          releaseApiUrl: upToDateReleaseUrl,
        ),
        pluginSummaryJson(
          pluginId: 'plugin_outdated',
          version: '1.0.0',
          releaseApiUrl: outdatedReleaseUrl,
        ),
        pluginSummaryJson(pluginId: 'plugin_no_release_url', version: '1.0.0'),
      ]);
      await container.read(pluginsProvider.future);

      enqueueMarketIndex([
        pluginMarketItemJson(pluginId: 'plugin_up_to_date', version: '1.2.0'),
        pluginMarketItemJson(pluginId: 'plugin_outdated', version: '1.1.0'),
        pluginMarketItemJson(
          pluginId: 'plugin_no_release_url',
          version: '1.3.0',
        ),
      ]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: outdatedReleaseUrl,
        body: _releaseJson(version: '1.1.0', notes: '修复播放限速'),
      );

      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isTrue,
      );

      final updates = container.read(pluginsProvider).requireValue.updates;
      expect(
        updates.keys,
        unorderedEquals(['plugin_outdated', 'plugin_no_release_url']),
      );
      expect(updates['plugin_outdated']?.version, '1.1.0');
      expect(updates['plugin_outdated']?.notes, '修复播放限速');
      expect(updates['plugin_no_release_url']?.version, '1.3.0');
      expect(updates['plugin_no_release_url']?.notes, '');
      expect(updates['plugin_no_release_url']?.sha256, hasLength(64));

      // 已是最新版本的市场插件不应发起逐个 releases/*.json 请求。
      expect(bundle.adapter.hitCount('GET', kPluginMarketIndexUrl), 1);
      expect(bundle.adapter.hitCount('GET', upToDateReleaseUrl), 0);
      expect(bundle.adapter.hitCount('GET', outdatedReleaseUrl), 1);
    },
  );

  test(
    'checkUpdates falls back to market index metadata when notes enrichment fails',
    () async {
      enqueueList([
        pluginSummaryJson(
          pluginId: 'demo_plugin',
          version: '1.0.0',
          releaseApiUrl: _marketReleaseUrl,
        ),
      ]);
      await container.read(pluginsProvider.future);

      enqueueMarketIndex([
        pluginMarketItemJson(pluginId: 'demo_plugin', version: '1.1.0'),
      ]);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: _marketReleaseUrl,
        statusCode: 500,
        body: const <String, dynamic>{},
      );

      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isTrue,
      );

      final update = container
          .read(pluginsProvider)
          .requireValue
          .updates['demo_plugin'];
      expect(update, isNotNull);
      expect(update!.version, '1.1.0');
      expect(update.notes, '');
      expect(update.assetFileName, 'demo_plugin-1.1.0.zip');
      expect(update.sha256, hasLength(64));
    },
  );

  test(
    'install can run concurrently with update check without losing refreshed list',
    () async {
      enqueueList([pluginSummaryJson(releaseApiUrl: _marketReleaseUrl)]);
      await container.read(pluginsProvider.future);

      final checkCompleter = Completer<ResponseBody>();
      bundle.adapter.enqueueResponder(
        method: 'GET',
        path: kPluginMarketIndexUrl,
        responder: (_, _) => checkCompleter.future,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: _marketReleaseUrl,
        body: _releaseJson(version: '1.1.0'),
      );
      final checkFuture = container
          .read(pluginsProvider.notifier)
          .checkUpdates();

      final installCompleter = Completer<ResponseBody>();
      bundle.adapter.enqueueResponder(
        method: 'POST',
        path: '/system/plugins',
        responder: (_, _) => installCompleter.future,
      );
      enqueueList([
        pluginSummaryJson(releaseApiUrl: _marketReleaseUrl),
        <String, dynamic>{...pluginSummaryJson(), 'plugin_id': 'new_plugin'},
      ]);
      final installFuture = container
          .read(pluginsProvider.notifier)
          .install(
            fileBytes: Uint8List.fromList([80, 75]),
            fileName: 'new.zip',
          );
      await Future<void>.delayed(Duration.zero);

      var state = container.read(pluginsProvider).requireValue;
      expect(state.isCheckingUpdates, isTrue);
      expect(state.isInstalling, isTrue);

      installCompleter.complete(_jsonResponse(const <String, dynamic>{}));
      expect(await installFuture, isTrue);

      checkCompleter.complete(
        _jsonResponse(
          pluginMarketIndexJson(
            plugins: [pluginMarketItemJson(version: '1.1.0')],
          ),
        ),
      );
      expect(await checkFuture, isTrue);

      state = container.read(pluginsProvider).requireValue;
      expect(state.plugins.map((p) => p.pluginId), const <String>[
        'demo_plugin',
        'new_plugin',
      ]);
      expect(state.updates['demo_plugin']?.version, '1.1.0');
      expect(state.isCheckingUpdates, isFalse);
      expect(state.isInstalling, isFalse);
    },
  );

  test(
    'checks non-market plugin via releaseApiUrl, preserves known update on failed recheck, and upgrades',
    () async {
      enqueueList([
        pluginSummaryJson(
          pluginId: 'custom_plugin',
          releaseApiUrl: _customReleaseUrl,
        ),
      ]);
      await container.read(pluginsProvider.future);

      enqueueMarketIndex(const []);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: _customReleaseUrl,
        body: _releaseJson(version: '1.1.0'),
      );
      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isTrue,
      );
      expect(
        container
            .read(pluginsProvider)
            .requireValue
            .updates['custom_plugin']
            ?.version,
        '1.1.0',
      );

      enqueueMarketIndex(const []);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: _customReleaseUrl,
        statusCode: 500,
        body: const <String, dynamic>{},
      );
      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isFalse,
      );
      expect(
        container
            .read(pluginsProvider)
            .requireValue
            .updates['custom_plugin']
            ?.version,
        '1.1.0',
      );

      bundle.adapter.enqueueBytes(
        method: 'GET',
        path: _assetUrl,
        body: Uint8List.fromList([80, 75]),
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/system/plugins/custom_plugin/upgrade',
        body: const <String, dynamic>{'version': '1.1.0'},
      );
      await container.read(pluginsProvider.notifier).upgrade('custom_plugin');

      final state = container.read(pluginsProvider).requireValue;
      expect(state.plugins.single.version, '1.1.0');
      expect(state.updates, isEmpty);
      expect(state.busyPluginIds, isEmpty);
    },
  );

  test(
    'when market index fails, skips market-hosted release URLs but still checks third-party plugins',
    () async {
      enqueueList([
        pluginSummaryJson(
          pluginId: 'demo_plugin',
          version: '1.0.0',
          releaseApiUrl: _marketReleaseUrl,
        ),
        pluginSummaryJson(
          pluginId: 'custom_plugin',
          version: '1.0.0',
          releaseApiUrl: _customReleaseUrl,
        ),
      ]);
      await container.read(pluginsProvider.future);

      bundle.adapter.enqueueJson(
        method: 'GET',
        path: kPluginMarketIndexUrl,
        statusCode: 503,
        body: const <String, dynamic>{},
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: _customReleaseUrl,
        body: _releaseJson(version: '1.2.0'),
      );

      expect(
        await container.read(pluginsProvider.notifier).checkUpdates(),
        isFalse,
      );
      expect(bundle.adapter.hitCount('GET', _marketReleaseUrl), 0);
      expect(bundle.adapter.hitCount('GET', _customReleaseUrl), 1);
      expect(
        container
            .read(pluginsProvider)
            .requireValue
            .updates['custom_plugin']
            ?.version,
        '1.2.0',
      );
    },
  );

  test(
    'remove deletes item locally and language change refetches plugin list',
    () async {
      enqueueList([pluginSummaryJson()]);
      await container.read(pluginsProvider.future);

      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/system/plugins/demo_plugin',
        body: const <String, dynamic>{},
      );
      await container.read(pluginsProvider.notifier).remove('demo_plugin');
      expect(container.read(pluginsProvider).requireValue.plugins, isEmpty);

      enqueueList([pluginSummaryJson()]);
      await container
          .read(appLanguageControllerProvider.notifier)
          .setLanguage(AppLanguage.en);
      await container.read(pluginsProvider.future);
      expect(bundle.adapter.hitCount('GET', '/system/plugins'), 2);
    },
  );
}

Map<String, dynamic> _releaseJson({
  required String version,
  String notes = '修复下载失败',
}) => <String, dynamic>{
  'tag_name': 'v$version',
  'body': notes,
  'assets': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'demo_plugin-$version.zip',
      'browser_download_url': _assetUrl,
    },
  ],
};

ResponseBody _jsonResponse(Map<String, dynamic> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: const {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
