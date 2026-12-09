import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';

import '../../support/fake_http_client_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore sessionStore;
  late FakeHttpClientAdapter adapter;

  setUp(() async {
    sessionStore = SessionStore.inMemory();
    await sessionStore.saveBaseUrl('https://api.example.com');
    await sessionStore.saveTokens(
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
    adapter = FakeHttpClientAdapter();
  });

  test('普通请求、SSE 与 refreshDio 都会附带客户端平台与版本头且只加载一次版本', () async {
    var versionLoadCount = 0;
    final apiClient = ApiClient(
      sessionStore: sessionStore,
      clientPlatformProvider: () => 'macos',
      clientVersionLoader: () async {
        versionLoadCount += 1;
        return ' 0.3.7 ';
      },
    );
    addTearDown(apiClient.dispose);
    apiClient.rawDio.httpClientAdapter = adapter;
    apiClient.rawRefreshDio.httpClientAdapter = adapter;

    adapter.enqueueJson(
      method: 'GET',
      path: '/account',
      body: <String, dynamic>{'username': 'account'},
    );
    await apiClient.get('/account');
    expect(
      adapter.requests.last.headers[ApiClient.clientPlatformHeader],
      'macos',
    );
    expect(
      adapter.requests.last.headers[ApiClient.clientVersionHeader],
      '0.3.7',
    );

    adapter.enqueueSse(
      method: 'POST',
      path: '/movies/metadata-imports',
      chunks: <String>['event: completed\ndata: {}\n\n'],
    );
    await apiClient
        .postSse(
          '/movies/metadata-imports',
          data: <String, dynamic>{'movie_number': 'ABP-123'},
        )
        .toList();
    expect(
      adapter.requests.last.headers[ApiClient.clientPlatformHeader],
      'macos',
    );
    expect(
      adapter.requests.last.headers[ApiClient.clientVersionHeader],
      '0.3.7',
    );

    adapter.enqueueJson(
      method: 'POST',
      path: '/auth/token-refreshes',
      body: <String, dynamic>{'access_token': 'next'},
    );
    await apiClient.rawRefreshDio.post<dynamic>('/auth/token-refreshes');
    expect(
      adapter.requests.last.headers[ApiClient.clientPlatformHeader],
      'macos',
    );
    expect(
      adapter.requests.last.headers[ApiClient.clientVersionHeader],
      '0.3.7',
    );
    expect(versionLoadCount, 1);
  });

  test('版本加载失败或为空时省略版本头且不影响正常请求', () async {
    final apiClient = ApiClient(
      sessionStore: sessionStore,
      clientPlatformProvider: () => 'ios',
      clientVersionLoader: () async => throw StateError('missing plugin'),
    );
    addTearDown(apiClient.dispose);
    apiClient.rawDio.httpClientAdapter = adapter;

    adapter.enqueueJson(
      method: 'GET',
      path: '/account',
      body: <String, dynamic>{'username': 'account'},
    );
    await apiClient.get('/account');
    expect(
      adapter.requests.last.headers[ApiClient.clientPlatformHeader],
      'ios',
    );
    expect(
      adapter.requests.last.headers.containsKey(ApiClient.clientVersionHeader),
      isFalse,
    );
  });

  test('直连外部 URL 不发送客户端标识头，同源绝对 URL 正常发送', () async {
    final apiClient = ApiClient(
      sessionStore: sessionStore,
      clientPlatformProvider: () => 'windows',
      clientVersionLoader: () async => '0.3.7',
    );
    addTearDown(apiClient.dispose);
    apiClient.rawDio.httpClientAdapter = adapter;

    adapter.enqueueJson(
      method: 'GET',
      path:
          'https://api.github.com/repos/tinypinglite/sakuramedia/releases/latest',
      body: <String, dynamic>{'tag_name': 'v0.3.7'},
    );
    await apiClient.get(
      'https://api.github.com/repos/tinypinglite/sakuramedia/releases/latest',
      requiresAuth: false,
    );
    expect(
      adapter.requests.last.headers.containsKey(ApiClient.clientPlatformHeader),
      isFalse,
    );
    expect(
      adapter.requests.last.headers.containsKey(ApiClient.clientVersionHeader),
      isFalse,
    );

    adapter.enqueueJson(
      method: 'GET',
      path: 'https://api.example.com/status',
      body: <String, dynamic>{'backend_version': 'v0.5.0'},
    );
    await apiClient.get('https://api.example.com/status');
    expect(
      adapter.requests.last.headers[ApiClient.clientPlatformHeader],
      'windows',
    );
    expect(
      adapter.requests.last.headers[ApiClient.clientVersionHeader],
      '0.3.7',
    );
  });

  test('未配置后端 baseUrl 时不附带客户端标识头且不触发版本加载', () async {
    final emptySessionStore = SessionStore.inMemory();
    var versionLoadCount = 0;
    final apiClient = ApiClient(
      sessionStore: emptySessionStore,
      clientPlatformProvider: () => 'macos',
      clientVersionLoader: () async {
        versionLoadCount += 1;
        return '0.3.7';
      },
    );
    addTearDown(apiClient.dispose);
    apiClient.rawDio.httpClientAdapter = adapter;

    adapter.enqueueJson(
      method: 'GET',
      path: '/account',
      body: <String, dynamic>{'username': 'account'},
    );
    await apiClient.get('/account');
    expect(
      adapter.requests.last.headers.containsKey(ApiClient.clientPlatformHeader),
      isFalse,
    );
    expect(
      adapter.requests.last.headers.containsKey(ApiClient.clientVersionHeader),
      isFalse,
    );
    expect(versionLoadCount, 0);
  });

  test('resolveClientPlatformName 映射各平台到规范小写标识', () {
    expect(resolveClientPlatformName(isWeb: true), 'web');
    expect(
      resolveClientPlatformName(
        isWeb: false,
        targetPlatform: TargetPlatform.macOS,
      ),
      'macos',
    );
    expect(
      resolveClientPlatformName(
        isWeb: false,
        targetPlatform: TargetPlatform.windows,
      ),
      'windows',
    );
    expect(
      resolveClientPlatformName(
        isWeb: false,
        targetPlatform: TargetPlatform.linux,
      ),
      'linux',
    );
    expect(
      resolveClientPlatformName(
        isWeb: false,
        targetPlatform: TargetPlatform.iOS,
      ),
      'ios',
    );
    expect(
      resolveClientPlatformName(
        isWeb: false,
        targetPlatform: TargetPlatform.android,
      ),
      'android',
    );
  });
}
