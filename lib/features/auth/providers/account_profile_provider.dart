import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/core/session/providers/credential_store_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/auth/data/account_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 账号资料（用户名/创建时间/上次登录）+ 修改用户名。
///
/// keepAlive：跨页保留，登出/换账号走 [invalidateOnSessionChange] 失效。
final accountProfileProvider =
    AsyncNotifierProvider<AccountProfile, AccountDto>(
      AccountProfile.new,
      retry: kNoAsyncNotifierRetry,
    );

class AccountProfile extends AsyncNotifier<AccountDto> {
  @override
  Future<AccountDto> build() {
    invalidateOnSessionChange(ref);
    return ref.read(accountApiProvider).getAccount();
  }

  Future<void> reload() async {
    state = const AsyncLoading<AccountDto>();
    final next = await AsyncValue.guard(
      () => ref.read(accountApiProvider).getAccount(),
    );
    if (ref.mounted) state = next;
  }

  /// 刷新资料时保留已展示内容；失败返回错误文案供调用方提示。
  Future<String?> refresh() async {
    final l10n = ref.read(appLocalizationsProvider);
    final fallback = l10n.errorAccountProfileLoadFailed;
    if (!state.hasValue) {
      await reload();
      if (!ref.mounted) return null;
      return state.hasError
          ? apiErrorMessage(state.error!, fallback: fallback, l10n: l10n)
          : null;
    }
    try {
      final account = await ref.read(accountApiProvider).getAccount();
      if (ref.mounted) state = AsyncData(account);
      return null;
    } catch (error) {
      if (!ref.mounted) return null;
      return apiErrorMessage(error, fallback: fallback, l10n: l10n);
    }
  }

  /// 修改用户名；空值或未变化直接返回错误文案，不发请求。
  Future<({bool ok, String? errorMessage})> saveUsername(
    String username,
  ) async {
    final normalized = username.trim();
    final l10n = ref.read(appLocalizationsProvider);
    if (normalized.isEmpty) {
      return (ok: false, errorMessage: l10n.errorUsernameRequired);
    }
    if (normalized == (state.value?.username.trim() ?? '')) {
      return (ok: false, errorMessage: l10n.errorUsernameUnchanged);
    }

    try {
      final updated = await ref
          .read(accountApiProvider)
          .updateUsername(normalized);
      if (ref.mounted) state = AsyncData(updated);
      return (ok: true, errorMessage: null);
    } catch (error) {
      return (
        ok: false,
        errorMessage: accountProfileErrorMessage(
          l10n,
          error,
          fallback: l10n.errorChangeUsernameFailed,
        ),
      );
    }
  }

  /// 修改密码并用新密码静默校验重登；失败时返回错误文案供 UI 提示。
  Future<({bool ok, String message})> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final l10n = ref.read(appLocalizationsProvider);
    final accountApi = ref.read(accountApiProvider);
    try {
      final cachedName = state.value?.username.trim() ?? '';
      final username = cachedName.isNotEmpty
          ? cachedName
          : (await accountApi.getAccount()).username.trim();
      await accountApi.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      try {
        await ref
            .read(authApiProvider)
            .createToken(username: username, password: newPassword);
      } catch (_) {
        // 密码已修改成功，仅静默换取新凭据失败，提示用户手动重新登录。
        return (ok: false, message: l10n.accountPasswordChangedReloginFailed);
      }
      return (ok: true, message: l10n.accountPasswordChangedRelogin);
    } catch (error) {
      return (
        ok: false,
        message: apiErrorMessage(
          error,
          fallback: l10n.errorChangePasswordFailed,
          l10n: l10n,
        ),
      );
    }
  }
}

/// 把账号资料相关的错误翻译成用户可读文案，特化 `username_conflict`。
String accountProfileErrorMessage(
  AppLocalizations l10n,
  Object error, {
  required String fallback,
}) {
  if (error is ApiException && error.error?.code == 'username_conflict') {
    return l10n.errorUsernameExists;
  }
  return apiErrorMessage(error, fallback: fallback, l10n: l10n);
}

/// API 密钥列表：生成/删除后就地更新状态，不整表重拉。
final apiKeysProvider =
    AsyncNotifierProvider.autoDispose<ApiKeys, List<ApiKeyDto>>(ApiKeys.new);

class ApiKeys extends AsyncNotifier<List<ApiKeyDto>> {
  @override
  Future<List<ApiKeyDto>> build() {
    return ref.read(accountApiProvider).listApiKeys();
  }

  /// 生成密钥并返回明文（仅此一次）；失败抛出给调用方展示。
  Future<ApiKeyCreatedDto> create({String name = ''}) async {
    final created = await ref.read(accountApiProvider).createApiKey(name: name);
    if (!ref.mounted) return created;
    final current = state.value ?? const <ApiKeyDto>[];
    state = AsyncData(<ApiKeyDto>[created, ...current]);
    return created;
  }

  /// 删除（吊销）密钥；失败抛出给调用方展示。
  Future<void> delete(int keyId) async {
    await ref.read(accountApiProvider).deleteApiKey(keyId);
    if (!ref.mounted) return;
    final current = state.value ?? const <ApiKeyDto>[];
    state = AsyncData(<ApiKeyDto>[
      for (final item in current)
        if (item.id != keyId) item,
    ]);
  }
}

extension AuthActions on BuildContext {
  /// 统一登出出口：先清空会话触发 GoRouter 重定向，再清除已保存的凭据。
  Future<void> logOut() async {
    final container = ProviderScope.containerOf(this, listen: false);
    final credentialStore = container.read(credentialStoreProvider);
    final sessionStore = container.read(sessionStoreProvider);
    await sessionStore.clearSession();
    await credentialStore.clearCredentials();
  }
}
