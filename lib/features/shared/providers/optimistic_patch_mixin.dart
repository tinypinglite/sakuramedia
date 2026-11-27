import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 批量乐观更新 + 回滚的结果，业务侧决定广播与文案：
/// - [accepted]：请求发出且后端接受（未在 skipped 里）的 key 集。
/// - [skipped]：后端拒绝、已被精准回滚的 key 集。
/// - [errorMessage]：请求整体失败（网络/5xx/…）时的中文错误消息；非空时
///   全部乐观改动已整体回滚，[accepted] / [skipped] 均为空集。
class BatchOptimisticResult<K> {
  const BatchOptimisticResult({
    required this.accepted,
    required this.skipped,
    this.errorMessage,
  });

  factory BatchOptimisticResult.empty() =>
      BatchOptimisticResult<K>(accepted: <K>{}, skipped: <K>{});

  final Set<K> accepted;
  final Set<K> skipped;
  final String? errorMessage;

  bool get isFullSuccess => errorMessage == null && skipped.isEmpty;
  bool get isPartialSuccess => errorMessage == null && skipped.isNotEmpty;
  bool get isTotalFailure => errorMessage != null;
}

/// 乐观更新 + 回滚 mixin：单条走 [withOptimisticPatch]（失败整体回滚并
/// rethrow），批量走 [withBatchOptimisticPatch]（支持 skipped 精准回滚与异常
/// 收敛到 [BatchOptimisticResult.errorMessage]）。
///
/// `_inFlight` 仅追踪单条操作；state 尚未就绪时跳过本地补丁但照常发请求。
mixin OptimisticPatchMixin<S extends Object> on AsyncNotifier<S> {
  final Set<Object> _inFlight = <Object>{};

  bool isInFlight(Object key) => _inFlight.contains(key);

  /// 单条乐观更新：同一 key 在途时短路返回 [duplicateResult]；失败回滚并 rethrow。
  Future<R?> withOptimisticPatch<R>({
    required Object key,
    required S Function(S current) apply,
    required Future<R> Function() action,
    R? duplicateResult,
  }) async {
    if (!_inFlight.add(key)) {
      return duplicateResult;
    }
    final original = state.value;
    try {
      if (original != null) {
        state = AsyncData(apply(original));
      }
      return await action();
    } catch (error) {
      if (ref.mounted && original != null && state.value != null) {
        state = AsyncData(original);
      }
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  /// 批量乐观更新：去重后应用 [apply] → await [action] → 按
  /// [skippedFromResult] 精准回滚；整体失败则全部回滚并返回错误结果。
  Future<BatchOptimisticResult<K>> withBatchOptimisticPatch<K, R>({
    required Iterable<K> keys,
    required S Function(S current, Set<K> applyingKeys) apply,
    required Future<R> Function(Set<K> keys) action,
    required Set<K> Function(R result) skippedFromResult,
    required S Function(S current, S original, Set<K> rollbackKeys) rollback,
    String? Function(Object error)? errorMessageOf,
  }) async {
    final applyingKeys = keys.toSet();
    if (applyingKeys.isEmpty) {
      return BatchOptimisticResult<K>.empty();
    }

    final original = state.value;
    final R result;
    try {
      if (original != null) {
        state = AsyncData(apply(original, applyingKeys));
      }
      result = await action(applyingKeys);
    } catch (error) {
      if (ref.mounted && original != null && state.value != null) {
        state = AsyncData(rollback(original, original, applyingKeys));
      }
      return BatchOptimisticResult<K>(
        accepted: <K>{},
        skipped: <K>{},
        errorMessage: errorMessageOf?.call(error) ?? error.toString(),
      );
    }

    final skipped = skippedFromResult(result);
    if (ref.mounted &&
        skipped.isNotEmpty &&
        original != null &&
        state.value != null) {
      state = AsyncData(rollback(state.value!, original, skipped));
    }
    return BatchOptimisticResult<K>(
      accepted: applyingKeys.difference(skipped),
      skipped: skipped,
    );
  }
}
