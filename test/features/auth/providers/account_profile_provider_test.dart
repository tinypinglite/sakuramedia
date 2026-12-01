import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/auth/providers/account_profile_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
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

  Future<void> pumpUntilLoaded() async {
    while (container.read(accountProfileProvider).account == null) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('build triggers first load via microtask', () async {
    _enqueueAccount(bundle, username: 'account');

    expect(container.read(accountProfileProvider).isLoading, isTrue);
    expect(container.read(accountProfileProvider).account, isNull);

    await pumpUntilLoaded();
    expect(container.read(accountProfileProvider).account?.username, 'account');
    expect(container.read(accountProfileProvider).isLoading, isFalse);
  });

  test('saveUsername trims request body and updates account', () async {
    _enqueueAccount(bundle, username: 'account');
    _enqueueAccount(bundle, method: 'PATCH', username: 'renamed-account');

    await pumpUntilLoaded();
    final saved = await container
        .read(accountProfileProvider.notifier)
        .saveUsername('  renamed-account  ');

    expect(saved, isTrue);
    expect(
      container.read(accountProfileProvider).account?.username,
      'renamed-account',
    );
    expect(
      bundle.adapter.requests.firstWhere((r) => r.method == 'PATCH').body,
      <String, dynamic>{'username': 'renamed-account'},
    );
  });

  test('username conflict maps to localized message', () async {
    _enqueueAccount(bundle, username: 'account');
    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/account',
      statusCode: 409,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'username_conflict',
          'message': 'Username already exists',
          'details': null,
        },
      },
    );

    await pumpUntilLoaded();
    final saved = await container
        .read(accountProfileProvider.notifier)
        .saveUsername('taken');

    expect(saved, isFalse);
    expect(
      container.read(accountProfileProvider).errorMessage,
      '用户名已存在，请换一个名称',
    );
  });

  test('changePassword updates password and refreshes token silently', () async {
    _enqueueAccount(bundle, username: 'account');
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/account/password',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/auth/tokens',
      body: const <String, dynamic>{
        'access_token': 'new-access',
        'refresh_token': 'new-refresh',
        'expires_at': '2026-03-11T12:00:00Z',
        'user': <String, dynamic>{'username': 'account'},
      },
    );

    await pumpUntilLoaded();
    final result = await container
        .read(accountProfileProvider.notifier)
        .changePassword(currentPassword: 'old-pwd', newPassword: 'new-pwd');

    expect(result.ok, isTrue);
    expect(bundle.sessionStore.accessToken, 'new-access');
    expect(await bundle.credentialStore.readPassword(), 'new-pwd');
  });

  test('changePassword reports relogin failure without throwing', () async {
    _enqueueAccount(bundle, username: 'account');
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/account/password',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/auth/tokens',
      statusCode: 401,
      body: const <String, dynamic>{
        'error': <String, dynamic>{'code': 'invalid', 'message': 'failed'},
      },
    );

    await pumpUntilLoaded();
    final result = await container
        .read(accountProfileProvider.notifier)
        .changePassword(currentPassword: 'old-pwd', newPassword: 'new-pwd');

    expect(result.ok, isFalse);
    expect(result.message, '密码已修改，但新密码登录校验失败，请重新登录确认');
  });
}

void _enqueueAccount(
  TestApiBundle bundle, {
  String method = 'GET',
  required String username,
}) {
  bundle.adapter.enqueueJson(
    method: method,
    path: '/account',
    body: <String, dynamic>{
      'username': username,
      'created_at': '2026-03-08T09:00:00Z',
      'last_login_at': '2026-03-08T10:00:00Z',
    },
  );
}
