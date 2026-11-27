import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
