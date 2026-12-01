import 'package:flutter_test/flutter_test.dart';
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
    'checks the latest backend release without sending the login token',
    () async {
      const releaseUrl =
          'https://api.github.com/repos/tinypinglite/sakuramediabe/releases/latest';
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: releaseUrl,
        body: <String, dynamic>{'tag_name': 'v0.2.1'},
      );

      final updateVersion = await statusApi.checkBackendUpdate('v0.2.0');

      expect(updateVersion, 'v0.2.1');
      final request = bundle.adapter.requests.single;
      expect(request.path, releaseUrl);
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(request.connectTimeout, const Duration(seconds: 10));
      expect(request.receiveTimeout, const Duration(seconds: 10));
    },
  );

  test(
    'checks the latest frontend release without sending the login token',
    () async {
      const releaseUrl =
          'https://api.github.com/repos/tinypinglite/sakuramedia/releases/latest';
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: releaseUrl,
        body: <String, dynamic>{'tag_name': 'v0.2.4'},
      );

      final updateVersion = await statusApi.checkFrontendUpdate('0.2.3');

      expect(updateVersion, 'v0.2.4');
      final request = bundle.adapter.requests.single;
      expect(request.path, releaseUrl);
      expect(request.headers.containsKey('Authorization'), isFalse);
    },
  );

  test('skips the release request for a local backend version', () async {
    final updateVersion = await statusApi.checkBackendUpdate('dev-local');

    expect(updateVersion, isNull);
    expect(bundle.adapter.requests, isEmpty);
  });

  test('offers the stable release to a client running a beta', () async {
    const releaseUrl =
        'https://api.github.com/repos/tinypinglite/sakuramedia/releases/latest';
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: releaseUrl,
      body: <String, dynamic>{'tag_name': 'v0.10.0'},
    );

    final updateVersion = await statusApi.checkFrontendUpdate('0.10.0-beta.1');

    expect(updateVersion, 'v0.10.0');
  });

  test('treats an invalid release tag as no update', () async {
    const releaseUrl =
        'https://api.github.com/repos/tinypinglite/sakuramediabe/releases/latest';
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: releaseUrl,
      body: <String, dynamic>{'tag_name': 'nightly'},
    );

    final updateVersion = await statusApi.checkBackendUpdate('v0.2.0');

    expect(updateVersion, isNull);
  });
}
