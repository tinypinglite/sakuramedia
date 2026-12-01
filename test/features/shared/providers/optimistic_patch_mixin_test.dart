import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/shared/providers/optimistic_patch_mixin.dart';

class _ToggleState {
  const _ToggleState(this.flags);

  final Map<int, bool> flags;

  bool onOf(int id) => flags[id] ?? false;

  _ToggleState flip(Iterable<int> ids) {
    final next = Map<int, bool>.of(flags);
    for (final id in ids) {
      next[id] = !(next[id] ?? false);
    }
    return _ToggleState(next);
  }

  _ToggleState restoreFrom(_ToggleState original, Set<int> keys) {
    final next = Map<int, bool>.of(flags);
    for (final key in keys) {
      next[key] = original.onOf(key);
    }
    return _ToggleState(next);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _ToggleState || flags.length != other.flags.length) {
      return false;
    }
    return flags.entries.every((e) => other.flags[e.key] == e.value);
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    flags.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

class _ToggleNotifier extends AsyncNotifier<_ToggleState>
    with OptimisticPatchMixin<_ToggleState> {
  @override
  Future<_ToggleState> build() async =>
      const _ToggleState(<int, bool>{1: false, 2: false, 3: false});
}

final _toggleProvider = AsyncNotifierProvider<_ToggleNotifier, _ToggleState>(
  _ToggleNotifier.new,
);

void main() {
  Future<({ProviderContainer container, _ToggleNotifier notifier})> create() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(_toggleProvider.future);
    return (container: container, notifier: container.read(_toggleProvider.notifier));
  }

  test('单条成功立即打补丁，失败恢复原态、清 in-flight 并 rethrow', () async {
    final (:container, :notifier) = await create();

    final result = await notifier.withOptimisticPatch<int>(
      key: 1,
      apply: (s) => s.flip(const [1]),
      action: () async {
        expect(container.read(_toggleProvider).requireValue.onOf(1), isTrue);
        return 42;
      },
    );
    expect(result, 42);
    expect(container.read(_toggleProvider).requireValue.onOf(1), isTrue);

    final beforeFail = container.read(_toggleProvider);
    await expectLater(
      notifier.withOptimisticPatch<int>(
        key: 2,
        apply: (s) => s.flip(const [2]),
        action: () async => throw Exception('boom'),
      ),
      throwsA(isA<Exception>()),
    );
    expect(container.read(_toggleProvider), beforeFail);
    expect(notifier.isInFlight(2), isFalse);
  });

  test('单条同 key 在途时短路返回 duplicateResult', () async {
    final (:container, :notifier) = await create();
    final gate = Completer<void>();
    var calls = 0;

    final first = notifier.withOptimisticPatch<int>(
      key: 1,
      apply: (s) => s.flip(const [1]),
      action: () async {
        calls++;
        await gate.future;
        return 1;
      },
    );
    final second = await notifier.withOptimisticPatch<int>(
      key: 1,
      apply: (s) => s.flip(const [1]),
      action: () async {
        calls++;
        return 2;
      },
      duplicateResult: 99,
    );

    expect(second, 99);
    expect(calls, 1);
    expect(notifier.isInFlight(1), isTrue);

    gate.complete();
    await first;
    expect(notifier.isInFlight(1), isFalse);
    expect(calls, 1);
  });

  test('批量乐观生效、重复 key 去重且空 key 短路', () async {
    final (:container, :notifier) = await create();
    final gate = Completer<Set<int>>();
    Set<int>? received;

    final pending = notifier.withBatchOptimisticPatch<int, Set<int>>(
      keys: const [1, 1, 2, 2],
      apply: (s, keys) => s.flip(keys),
      action: (keys) {
        received = keys;
        return gate.future;
      },
      skippedFromResult: (_) => const <int>{},
      rollback: (current, original, keys) => current.restoreFrom(original, keys),
    );
    expect(container.read(_toggleProvider).requireValue.onOf(1), isTrue);
    expect(container.read(_toggleProvider).requireValue.onOf(2), isTrue);

    gate.complete(const <int>{1, 2});
    final result = await pending;
    expect(received, {1, 2});
    expect(result.accepted, {1, 2});
    expect(result.skipped, isEmpty);
    expect(result.errorMessage, isNull);

    var emptyActionCalls = 0;
    final empty = await notifier.withBatchOptimisticPatch<int, Set<int>>(
      keys: const <int>[],
      apply: (s, _) => s,
      action: (keys) async {
        emptyActionCalls++;
        return keys;
      },
      skippedFromResult: (_) => const <int>{},
      rollback: (current, _, __) => current,
    );
    expect(emptyActionCalls, 0);
    expect(empty.accepted, isEmpty);
    expect(empty.skipped, isEmpty);
    expect(empty.errorMessage, isNull);
  });

  test('批量部分 skipped 精准回滚，整体失败全回滚且不抛异常', () async {
    final (:container, :notifier) = await create();

    final partial = await notifier.withBatchOptimisticPatch<int, Set<int>>(
      keys: const [1, 2, 3],
      apply: (s, keys) => s.flip(keys),
      action: (keys) async => keys,
      skippedFromResult: (_) => const <int>{2},
      rollback: (current, original, keys) => current.restoreFrom(original, keys),
    );
    expect(partial.accepted, {1, 3});
    expect(partial.skipped, {2});
    expect(partial.errorMessage, isNull);
    final afterPartial = container.read(_toggleProvider).requireValue;
    expect(afterPartial.onOf(1), isTrue);
    expect(afterPartial.onOf(2), isFalse);
    expect(afterPartial.onOf(3), isTrue);

    final beforeFailure = container.read(_toggleProvider);
    final failed = await notifier.withBatchOptimisticPatch<int, Set<int>>(
      keys: const [1, 2],
      apply: (s, keys) => s.flip(keys),
      action: (_) async => throw Exception('net down'),
      skippedFromResult: (_) => const <int>{},
      rollback: (current, original, keys) => current.restoreFrom(original, keys),
      errorMessageOf: (_) => '网络错误',
    );
    expect(failed.errorMessage, '网络错误');
    expect(failed.accepted, isEmpty);
    expect(failed.skipped, isEmpty);
    expect(container.read(_toggleProvider), beforeFailure);
  });
}
