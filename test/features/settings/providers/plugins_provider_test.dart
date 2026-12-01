import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';

import '../../../support/test_api_bundle.dart';
import '../support/plugin_test_data.dart';

const _releaseUrl =
    'https://api.github.com/repos/example/demo_plugin/releases/latest';
const _assetUrl = 'https://github.com/example/demo/download.zip';

void main() {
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

  void enqueueList(List<Map<String, dynamic>> plugins) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/plugins',
      body: plugins,
    );
  }

  test('setEnabled replaces item on success and preserves list on failure', () async {
    enqueueList([pluginSummaryJson(enabled: false)]);
    await container.read(pluginsProvider.future);

    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/system/plugins/demo_plugin',
      body: pluginSummaryJson(enabled: true),
    );
    await container.read(pluginsProvider.notifier).setEnabled('demo_plugin', true);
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
      container.read(pluginsProvider.notifier).setEnabled('demo_plugin', false),
      throwsA(isA<ApiException>()),
    );
    state = container.read(pluginsProvider).requireValue;
    expect(state.plugins.single.enabled, isTrue);
    expect(state.busyPluginIds, isEmpty);
  });

  test('install reloads list on success and keeps old list if refresh fails', () async {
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
          .install(fileBytes: Uint8List.fromList([80, 75]), fileName: 'demo.zip'),
      isTrue,
    );
    expect(container.read(pluginsProvider).requireValue.plugins, hasLength(1));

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
          .install(fileBytes: Uint8List.fromList([80, 75]), fileName: 'demo2.zip'),
      isFalse,
    );
    final state = container.read(pluginsProvider).requireValue;
    expect(state.plugins, hasLength(1));
    expect(state.isInstalling, isFalse);
  });

  test('install can run concurrently with update check without losing refreshed list', () async {
    enqueueList([pluginSummaryJson(releaseApiUrl: _releaseUrl)]);
    await container.read(pluginsProvider.future);

    final checkCompleter = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: _releaseUrl,
      responder: (_, __) => checkCompleter.future,
    );
    final checkFuture = container.read(pluginsProvider.notifier).checkUpdates();

    final installCompleter = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/system/plugins',
      responder: (_, __) => installCompleter.future,
    );
    enqueueList([
      pluginSummaryJson(releaseApiUrl: _releaseUrl),
      <String, dynamic>{...pluginSummaryJson(), 'plugin_id': 'new_plugin'},
    ]);
    final installFuture = container
        .read(pluginsProvider.notifier)
        .install(fileBytes: Uint8List.fromList([80, 75]), fileName: 'new.zip');
    await Future<void>.delayed(Duration.zero);

    var state = container.read(pluginsProvider).requireValue;
    expect(state.isCheckingUpdates, isTrue);
    expect(state.isInstalling, isTrue);

    installCompleter.complete(_jsonResponse(const <String, dynamic>{}));
    expect(await installFuture, isTrue);

    checkCompleter.complete(_jsonResponse(_releaseJson(version: '1.1.0')));
    expect(await checkFuture, isTrue);

    state = container.read(pluginsProvider).requireValue;
    expect(
      state.plugins.map((p) => p.pluginId),
      const <String>['demo_plugin', 'new_plugin'],
    );
    expect(state.updates['demo_plugin']?.version, '1.1.0');
    expect(state.isCheckingUpdates, isFalse);
    expect(state.isInstalling, isFalse);
  });

  test('checks update, preserves known update on failed recheck, and upgrades', () async {
    enqueueList([pluginSummaryJson(releaseApiUrl: _releaseUrl)]);
    await container.read(pluginsProvider.future);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _releaseUrl,
      body: _releaseJson(version: '1.1.0'),
    );
    expect(await container.read(pluginsProvider.notifier).checkUpdates(), isTrue);
    expect(
      container.read(pluginsProvider).requireValue.updates['demo_plugin']?.version,
      '1.1.0',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _releaseUrl,
      statusCode: 500,
      body: const <String, dynamic>{},
    );
    expect(await container.read(pluginsProvider.notifier).checkUpdates(), isFalse);
    expect(
      container.read(pluginsProvider).requireValue.updates['demo_plugin']?.version,
      '1.1.0',
    );

    bundle.adapter.enqueueBytes(
      method: 'GET',
      path: _assetUrl,
      body: Uint8List.fromList([80, 75]),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/demo_plugin/upgrade',
      body: const <String, dynamic>{'version': '1.1.0'},
    );
    await container.read(pluginsProvider.notifier).upgrade('demo_plugin');

    final state = container.read(pluginsProvider).requireValue;
    expect(state.plugins.single.version, '1.1.0');
    expect(state.updates, isEmpty);
    expect(state.busyPluginIds, isEmpty);
  });

  test('remove deletes item locally and language change refetches plugin list', () async {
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
  });
}

Map<String, dynamic> _releaseJson({required String version}) => <String, dynamic>{
  'tag_name': 'v$version',
  'body': '修复下载失败',
  'assets': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'demo_plugin-$version.zip',
      'browser_download_url': _assetUrl,
    },
  ],
};

ResponseBody _jsonResponse(Map<String, dynamic> body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: const {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);
