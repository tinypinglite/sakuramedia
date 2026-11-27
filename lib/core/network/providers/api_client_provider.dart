import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';

/// 全局 [ApiClient] 的 Riverpod 入口。
///
/// 语言头用回调在每次请求时读取，避免切语言重建 client、中断 SSE/在飞请求。
/// 测试需要替身时用 `overrideWithValue(...)`。
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    sessionStore: ref.watch(sessionStoreProvider),
    languageProvider: () => ref.read(appLanguageControllerProvider).apiTag,
    localizationsProvider: () => ref.read(appLocalizationsProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});
