import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/session/session_store.dart';

/// 全局 [SessionStore] 的 Riverpod 入口。
///
/// 会话是应用输入：由组合根（`lib/app/app.dart`）用 `overrideWithValue` 注入。
final sessionStoreProvider = Provider<SessionStore>((ref) {
  throw UnimplementedError('Override sessionStoreProvider at the app root');
});

/// 细粒度派生：当前会话的 baseUrl。
///
/// [SessionStore] 是 ChangeNotifier，`ref.watch(sessionStoreProvider)` 拿到的是
/// 稳定实例；这里监听其变更并在 `baseUrl` 变化时 `invalidateSelf`，让只关心
/// baseUrl 的组件（如 `MaskedImage`）精准重建。
final baseUrlProvider = Provider<String>((ref) {
  final store = ref.watch(sessionStoreProvider);
  final current = store.baseUrl;
  void onChanged() {
    if (store.baseUrl != current) {
      ref.invalidateSelf();
    }
  }

  store.addListener(onChanged);
  ref.onDispose(() => store.removeListener(onChanged));
  return current;
});
