import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';

import '../../../support/test_api_bundle.dart';
import '../support/plugin_market_test_data.dart';
import '../support/plugin_test_data.dart';

void main() {
  group('PluginsApi', () {
    late TestApiBundle bundle;
    late PluginsApi api;

    setUp(() async {
      bundle = await createTestApiBundle();
      api = PluginsApi(apiClient: bundle.apiClient);
    });

    tearDown(() => bundle.dispose());

    test(
      'installs a zip with multipart file, enable flag, and sha256',
      () async {
        const digest =
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/system/plugins',
          statusCode: 201,
          body: <String, dynamic>{
            'plugin_id': 'demo_plugin',
            'version': '1.1.0',
            'pending_restart': <String>['api', 'aps'],
          },
        );

        await api.install(
          fileBytes: Uint8List.fromList(<int>[80, 75, 3, 4]),
          fileName: 'demo_plugin-1.1.0.zip',
          sha256: digest,
        );

        final formData = bundle.adapter.requests.single.body as FormData;
        final fields = Map<String, String>.fromEntries(formData.fields);
        expect(formData.files.single.key, 'file');
        expect(formData.files.single.value.filename, 'demo_plugin-1.1.0.zip');
        expect(fields['enable'], 'true');
        expect(fields['sha256'], digest);
      },
    );

    test(
      'checks a GitHub Release without sending the SakuraMedia token',
      () async {
        const releaseUrl =
            'https://api.github.com/repos/example/demo_plugin/releases/latest';
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: releaseUrl,
          body: <String, dynamic>{
            'tag_name': 'v1.1.0',
            'body': '修复下载失败',
            'assets': <Map<String, dynamic>>[
              <String, dynamic>{
                'name': 'demo_plugin-1.1.0.zip',
                'browser_download_url':
                    'https://github.com/example/demo/download.zip',
                'digest':
                    'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
              },
            ],
          },
        );

        final update = await api.checkForUpdate(
          pluginSummaryDto(releaseApiUrl: releaseUrl),
        );

        expect(update, isNotNull);
        expect(update!.version, '1.1.0');
        expect(update.notes, '修复下载失败');
        expect(update.sha256, hasLength(64));
        final request = bundle.adapter.requests.single;
        expect(request.path, releaseUrl);
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(request.connectTimeout, const Duration(seconds: 10));
        expect(request.receiveTimeout, const Duration(seconds: 10));
      },
    );

    test('treats invalid plugin versions as no update', () async {
      const releaseUrl =
          'https://api.github.com/repos/example/demo_plugin/releases/latest';
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: releaseUrl,
        body: <String, dynamic>{'tag_name': 'nightly'},
      );

      final update = await api.checkForUpdate(
        pluginSummaryDto(releaseApiUrl: releaseUrl),
      );

      expect(update, isNull);
    });

    test('skips the release request for an invalid installed version', () async {
      final update = await api.checkForUpdate(
        pluginSummaryDto(
          version: 'nightly',
          releaseApiUrl:
              'https://api.github.com/repos/example/demo_plugin/releases/latest',
        ),
      );

      expect(update, isNull);
      expect(bundle.adapter.requests, isEmpty);
    });

    test(
      'downloads a release zip and uploads it to the upgrade endpoint',
      () async {
        const update = PluginReleaseUpdate(
          version: '1.1.0',
          notes: '',
          assetUrl: 'https://github.com/example/demo/download.zip',
          assetFileName: 'demo_plugin-1.1.0.zip',
          sha256:
              '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        );
        bundle.adapter
          ..enqueueBytes(
            method: 'GET',
            path: update.assetUrl,
            body: Uint8List.fromList(<int>[80, 75, 3, 4]),
          )
          ..enqueueJson(
            method: 'POST',
            path: '/system/plugins/demo_plugin/upgrade',
            body: <String, dynamic>{
              'plugin_id': 'demo_plugin',
              'version': '1.1.0',
              'pending_restart': <String>['api', 'aps'],
            },
          );

        final bytes = await api.downloadUpdate(update);
        final version = await api.upgrade(
          pluginId: 'demo_plugin',
          update: update,
          fileBytes: bytes,
        );

        expect(version, '1.1.0');
        expect(
          bundle.adapter.requests.first.headers.containsKey('Authorization'),
          isFalse,
        );
        final formData = bundle.adapter.requests.last.body as FormData;
        expect(formData.files.single.value.filename, update.assetFileName);
        expect(
          formData.fields.singleWhere((entry) => entry.key == 'sha256').value,
          update.sha256,
        );
      },
    );

    test(
      'fetches the market catalog from GitHub Pages even on text/plain responses without sending the SakuraMedia token',
      () async {
        expect(
          kPluginMarketIndexUrl,
          'https://tinypinglite.github.io/sakuramedia-plugin-market/index.json',
        );
        // 兼容 text/plain（如 raw 或自定义镜像），验证不会退化为类型转换错误。
        bundle.adapter.enqueueResponder(
          method: 'GET',
          path: kPluginMarketIndexUrl,
          responder: (options, _) async {
            return ResponseBody.fromString(
              jsonEncode(pluginMarketIndexJson()),
              200,
              headers: const <String, List<String>>{
                Headers.contentTypeHeader: <String>[
                  'text/plain; charset=utf-8',
                ],
              },
            );
          },
        );

        final catalog = await api.fetchMarketCatalog(kPluginMarketIndexUrl);

        expect(catalog.schemaVersion, 1);
        final item = catalog.plugins.single;
        expect(item.pluginId, 'demo_plugin');
        expect(item.official, isTrue);
        expect(item.latest!.version, '1.1.0');
        expect(item.latest!.hostApiVersion, 10);
        expect(item.latest!.sha256, hasLength(64));
        final request = bundle.adapter.requests.single;
        expect(request.path, kPluginMarketIndexUrl);
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(request.connectTimeout, const Duration(seconds: 15));
        expect(request.receiveTimeout, const Duration(seconds: 15));
      },
    );

    test('downloads a market release zip without the token', () async {
      const release = PluginMarketReleaseDto(
        version: '1.1.0',
        hostApiVersion: 10,
        downloadUrl:
            'https://github.com/example/demo_plugin/releases/download/'
            'v1.1.0/demo_plugin-1.1.0.zip',
      );
      bundle.adapter.enqueueBytes(
        method: 'GET',
        path: release.downloadUrl,
        body: Uint8List.fromList(<int>[80, 75, 3, 4]),
      );

      final bytes = await api.downloadMarketRelease(release);

      expect(bytes, <int>[80, 75, 3, 4]);
      expect(
        bundle.adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });
  });
}
