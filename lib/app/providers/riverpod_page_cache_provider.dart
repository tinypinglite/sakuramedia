import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/riverpod_page_cache.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';

/// 全局 [RiverpodPageCache] 的 Riverpod 入口。
///
/// 构造即 `bindSessionStore`（登出自动全清）。cache 本身常驻——它只持有
/// `KeepAliveLink` 句柄，业务 provider 的释放由 link close 触发。
final riverpodPageCacheProvider = Provider<RiverpodPageCache>((ref) {
  final cache = RiverpodPageCache()
    ..bindSessionStore(ref.watch(sessionStoreProvider));
  ref.onDispose(cache.dispose);
  return cache;
});
