import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/config/app_release_channels.dart';
import 'package:sakuramedia/features/activity/data/status_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late StatusApi statusApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    statusApi = StatusApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test(
    'checks both frontend and backend releases in one request without sending the login token',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: AppReleaseChannels.releaseFeedUrl,
        body: _releaseFeedJson(frontendTag: 'v0.2.4', backendTag: 'v0.2.1'),
      );

      final result = await statusApi.checkAppUpdates(
        frontendVersion: '0.2.3',
        backendVersion: 'v0.2.0',
      );

      expect(result.frontendUpdateVersion, 'v0.2.4');
      expect(result.backendUpdateVersion, 'v0.2.1');
      final request = bundle.adapter.requests.single;
      expect(request.path, AppReleaseChannels.releaseFeedUrl);
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(request.connectTimeout, const Duration(seconds: 10));
      expect(request.receiveTimeout, const Duration(seconds: 10));
    },
  );

  test('parses a text/plain static release feed response', () async {
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: AppReleaseChannels.releaseFeedUrl,
      responder: (_, _) async => ResponseBody.fromString(
        jsonEncode(
          _releaseFeedJson(frontendTag: 'v0.2.4', backendTag: 'v0.2.0'),
        ),
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>['text/plain; charset=utf-8'],
        },
      ),
    );

    final result = await statusApi.checkAppUpdates(
      frontendVersion: '0.2.3',
      backendVersion: 'v0.2.0',
    );

    expect(result.frontendUpdateVersion, 'v0.2.4');
    expect(result.backendUpdateVersion, isNull);
  });

  test('skips the release request when neither version is parsable', () async {
    final result = await statusApi.checkAppUpdates(
      frontendVersion: 'dev',
      backendVersion: 'dev-local',
    );

    expect(result.frontendUpdateVersion, isNull);
    expect(result.backendUpdateVersion, isNull);
    expect(bundle.adapter.requests, isEmpty);
  });

  test(
    'checks the parsable channel while ignoring an unparsable local version',
    () async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: AppReleaseChannels.releaseFeedUrl,
        body: _releaseFeedJson(frontendTag: 'v0.2.4', backendTag: 'v0.2.1'),
      );

      final result = await statusApi.checkAppUpdates(
        frontendVersion: '0.2.3',
        backendVersion: 'dev-local',
      );

      expect(result.frontendUpdateVersion, 'v0.2.4');
      expect(result.backendUpdateVersion, isNull);
      expect(bundle.adapter.requests, hasLength(1));
    },
  );

  test('offers the stable release to a client running a beta', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: AppReleaseChannels.releaseFeedUrl,
      body: _releaseFeedJson(frontendTag: 'v0.10.0', backendTag: 'v0.10.0'),
    );

    final result = await statusApi.checkAppUpdates(
      frontendVersion: '0.10.0-beta.1',
      backendVersion: 'v0.10.0',
    );

    expect(result.frontendUpdateVersion, 'v0.10.0');
    expect(result.backendUpdateVersion, isNull);
  });

  test('treats invalid or missing channel tags as no update', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: AppReleaseChannels.releaseFeedUrl,
      body: <String, dynamic>{
        'schema_version': 1,
        'backend': <String, dynamic>{'tag_name': 'nightly'},
      },
    );

    final result = await statusApi.checkAppUpdates(
      frontendVersion: '0.2.3',
      backendVersion: 'v0.2.0',
    );

    expect(result.frontendUpdateVersion, isNull);
    expect(result.backendUpdateVersion, isNull);
  });

  test(
    'throws FormatException when the feed root is not a JSON object',
    () async {
      bundle.adapter.enqueueResponder(
        method: 'GET',
        path: AppReleaseChannels.releaseFeedUrl,
        responder: (_, _) async => ResponseBody.fromString(
          '[]',
          200,
          headers: const <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        statusApi.checkAppUpdates(
          frontendVersion: '0.2.3',
          backendVersion: 'v0.2.0',
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );
}

Map<String, dynamic> _releaseFeedJson({
  required String frontendTag,
  required String backendTag,
}) {
  return <String, dynamic>{
    'schema_version': 1,
    'updated_at': '2026-12-03T15:00:00Z',
    'frontend': <String, dynamic>{
      'repo': AppReleaseChannels.frontendRepo,
      'tag_name': frontendTag,
      'published_at': '2026-12-01T02:05:38Z',
    },
    'backend': <String, dynamic>{
      'repo': AppReleaseChannels.backendRepo,
      'tag_name': backendTag,
      'published_at': '2026-12-01T02:05:43Z',
    },
  };
}
