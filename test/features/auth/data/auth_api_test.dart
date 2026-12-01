import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/auth/data/auth_api.dart';
import 'package:sakuramedia/l10n/app_localizations_en.dart';

import '../../../support/in_memory_credential_store.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late InMemoryCredentialStore credentialStore;
  late AuthApi authApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    credentialStore = bundle.credentialStore as InMemoryCredentialStore;
    authApi = AuthApi(
      apiClient: bundle.apiClient,
      sessionStore: bundle.sessionStore,
      credentialStore: credentialStore,
      l10n: () => AppLocalizationsEn(),
    );
  });

  tearDown(() => bundle.dispose());

  test(
    'createToken sends request without auth header and persists tokens',
    () async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/auth/tokens',
        body: <String, dynamic>{
          'access_token': 'access-1',
          'refresh_token': 'refresh-1',
          'token_type': 'Bearer',
          'expires_in': 3600,
          'expires_at': '2026-03-08T11:00:00Z',
          'refresh_expires_at': '2026-03-15T11:00:00Z',
          'user': <String, dynamic>{'username': 'account'},
        },
      );

      final dto = await authApi.createToken(
        username: 'account',
        password: 'pwd',
      );

      expect(dto.accessToken, 'access-1');
      expect(dto.refreshToken, 'refresh-1');
      expect(bundle.sessionStore.accessToken, 'access-1');
      expect(bundle.sessionStore.refreshToken, 'refresh-1');
      final request = bundle.adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/tokens');
      expect(request.body, <String, dynamic>{
        'username': 'account',
        'password': 'pwd',
      });
      expect(request.headers['Authorization'], isNull);
      // 登录成功后凭据已持久化，供登录页自动回填。
      expect(credentialStore.username, 'account');
      expect(credentialStore.password, 'pwd');
    },
  );

  test(
    'createToken rejects malformed token payload without replacing session',
    () async {
      await bundle.sessionStore.saveTokens(
        accessToken: 'old-access',
        refreshToken: 'old-refresh',
        expiresAt: DateTime.parse('2026-03-08T10:00:00Z'),
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/auth/tokens',
        body: <String, dynamic>{
          'access_token': '',
          'refresh_token': 'new-refresh',
          'expires_at': '2026-03-08T11:00:00Z',
          'user': <String, dynamic>{'username': 'account'},
        },
      );

      await expectLater(
        () => authApi.createToken(username: 'account', password: 'pwd'),
        throwsA(
          isA<ApiException>()
              .having(
                (ApiException error) => error.message,
                'message',
                AppLocalizationsEn().coreSessionInvalidAuthResponse,
              )
              .having(
                (ApiException error) => error.error?.code,
                'error.code',
                'invalid_auth_response',
              ),
        ),
      );

      expect(bundle.sessionStore.accessToken, 'old-access');
      expect(bundle.sessionStore.refreshToken, 'old-refresh');
      expect(
        bundle.sessionStore.expiresAt,
        DateTime.parse('2026-03-08T10:00:00Z'),
      );
      expect(credentialStore.username, isNull);
      expect(credentialStore.password, isNull);
    },
  );

  test(
    'createToken rejects an unparseable expires_at without replacing session',
    () async {
      await bundle.sessionStore.saveTokens(
        accessToken: 'old-access',
        refreshToken: 'old-refresh',
        expiresAt: DateTime.parse('2026-03-08T10:00:00Z'),
      );
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/auth/tokens',
        body: <String, dynamic>{
          'access_token': 'new-access',
          'refresh_token': 'new-refresh',
          'expires_at': 'not-a-date',
        },
      );

      await expectLater(
        () => authApi.createToken(username: 'account', password: 'pwd'),
        throwsA(
          isA<ApiException>().having(
            (ApiException error) => error.message,
            'message',
            AppLocalizationsEn().coreSessionInvalidAuthResponse,
          ),
        ),
      );

      expect(bundle.sessionStore.accessToken, 'old-access');
      expect(bundle.sessionStore.refreshToken, 'old-refresh');
      expect(
        bundle.sessionStore.expiresAt,
        DateTime.parse('2026-03-08T10:00:00Z'),
      );
      expect(credentialStore.username, isNull);
      expect(credentialStore.password, isNull);
    },
  );
}
