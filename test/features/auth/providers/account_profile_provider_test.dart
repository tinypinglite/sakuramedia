import 'dart:async';

import 'package:dio/dio.dart';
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
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test('build loads account profile asynchronously', () async {
    _enqueueAccount(bundle, username: 'account');

    final initial = container.read(accountProfileProvider);
    expect(initial.isLoading, isTrue);
    expect(initial.value, isNull);

    final account = await container.read(accountProfileProvider.future);
    expect(account.username, 'account');
    expect(container.read(accountProfileProvider).isLoading, isFalse);
  });

  test('saveUsername trims request body and updates account', () async {
    _enqueueAccount(bundle, username: 'account');
    _enqueueAccount(bundle, method: 'PATCH', username: 'renamed-account');

    await container.read(accountProfileProvider.future);
    final result = await container
        .read(accountProfileProvider.notifier)
        .saveUsername('  renamed-account  ');

    expect(result.ok, isTrue);
    expect(result.errorMessage, isNull);
    expect(
      container.read(accountProfileProvider).value?.username,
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

    await container.read(accountProfileProvider.future);
    final result = await container
        .read(accountProfileProvider.notifier)
        .saveUsername('taken');

    expect(result.ok, isFalse);
    expect(result.errorMessage, '用户名已存在，请换一个名称');
  });

  test(
    'changePassword updates password and refreshes token silently',
    () async {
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

      await container.read(accountProfileProvider.future);
      final result = await container
          .read(accountProfileProvider.notifier)
          .changePassword(currentPassword: 'old-pwd', newPassword: 'new-pwd');

      expect(result.ok, isTrue);
      expect(bundle.sessionStore.accessToken, 'new-access');
      expect(await bundle.credentialStore.readPassword(), 'new-pwd');
    },
  );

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

    await container.read(accountProfileProvider.future);
    final result = await container
        .read(accountProfileProvider.notifier)
        .changePassword(currentPassword: 'old-pwd', newPassword: 'new-pwd');

    expect(result.ok, isFalse);
    expect(result.message, '密码已修改，但新密码登录校验失败，请重新登录确认');
  });

  test('refresh returns null safely when disposed while failing', () async {
    _enqueueAccount(bundle, username: 'account');
    await container.read(accountProfileProvider.future);

    final started = Completer<void>();
    final finishError = Completer<void>();
    bundle.adapter.enqueueResponder(
      method: 'GET',
      path: '/account',
      responder: (_, _) async {
        started.complete();
        await finishError.future;
        return ResponseBody.fromString('{"detail":"boom"}', 500);
      },
    );

    final pending = container.read(accountProfileProvider.notifier).refresh();
    await started.future;
    container.dispose();
    finishError.complete();

    expect(await pending, isNull);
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
