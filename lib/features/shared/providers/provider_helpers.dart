import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';

/// 请求型业务 AsyncNotifier 的默认重试策略：一律不自动重试。
///
/// 失败语义交给 UI 的重试按钮 / `refresh()` 的「用户显式重试」，不让框架在
/// 失败态里静默重放 `build()`。
Duration? kNoAsyncNotifierRetry(int retryCount, Object error) => null;

/// 非分页 `AsyncNotifier<S>` 的 dispose 守卫样板。
///
/// 在 `build()` 首行调 [attachDisposeGuard]，await 回写 State 前用 [isDisposed]
/// 判断，避免 provider 已 dispose 后 `state = ...` 静默失败或抛错。
/// 分页宿主请用 `PagedAsyncNotifierMixin` 自带的同款守卫。
mixin AsyncNotifierDisposeGuardMixin<S> on AsyncNotifier<S> {
  bool _disposed = false;

  /// 必须在 `build()` 首行调用；防 dispose 后 `state = ...` 静默失败或抛错。
  @protected
  void attachDisposeGuard() {
    ref.onDispose(() => _disposed = true);
  }

  @protected
  bool get isDisposed => _disposed;
}

/// 跨页同步广播事件的公共 Riverpod [StreamNotifier] 基类。
///
/// 使用 `StreamController.broadcast(sync: true)` 承载事件流，在 provider 销毁时
/// 自动关闭；消费方走 `ref.listen(provider, ...)`，发起方经 `provider.notifier` 发布。
abstract class BroadcastEventNotifier<T> extends StreamNotifier<T> {
  final StreamController<T> _controller = StreamController<T>.broadcast(
    sync: true,
  );

  @override
  Stream<T> build() {
    ref.onDispose(_controller.close);
    return _controller.stream;
  }

  /// 直接暴露底层 broadcast stream；非 Riverpod 上下文或测试需要 `listen` 时使用。
  Stream<T> get stream => _controller.stream;

  @protected
  void emit(T event) {
    if (_controller.isClosed) return;
    _controller.add(event);
  }
}

/// 会话/服务器级 provider 的统一失效样板。
///
/// 账号级保活状态在 `build()` 首行调用一次：登出（`hasSession` true→false）和
/// 重新登录 / 换服务器（false→true 或已登录时 baseUrl 变化）时自动失效重取；
/// 未登录时仅改服务器地址不失效。
void invalidateOnSessionChange(Ref ref) {
  final sessionStore = ref.watch(sessionStoreProvider);
  var lastIdentity = (sessionStore.baseUrl, sessionStore.hasSession);

  void handleSessionChanged() {
    final hasSession = sessionStore.hasSession;
    final identity = (sessionStore.baseUrl, hasSession);
    if (identity == lastIdentity) return;
    final previousHasSession = lastIdentity.$2;
    lastIdentity = identity;
    if (!previousHasSession && !hasSession) return;
    ref.invalidateSelf();
  }

  sessionStore.addListener(handleSessionChanged);
  ref.onDispose(() => sessionStore.removeListener(handleSessionChanged));
}

/// A set wrapper with value equality for Riverpod `select` snapshots.
@immutable
class StableSetSelection<T> {
  const StableSetSelection(this.values);

  final Set<T> values;

  bool contains(T value) => values.contains(value);

  @override
  bool operator ==(Object other) =>
      other is StableSetSelection<T> && setEquals(values, other.values);

  @override
  int get hashCode => Object.hashAllUnordered(values);
}
