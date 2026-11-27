import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/session/credential_store.dart';

/// 全局 [CredentialStore] 的 Riverpod 入口；测试需要替身时用 `overrideWithValue(...)`。
final credentialStoreProvider = Provider<CredentialStore>(
  (ref) => CredentialStore(),
);
