import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 时刻合集跨页变更广播；监听方重新读取合集摘要以同步数量和封面。
final momentCollectionMutationEventsProvider =
    StreamNotifierProvider<MomentCollectionMutationEvents, int>(
      MomentCollectionMutationEvents.new,
    );

class MomentCollectionMutationEvents extends BroadcastEventNotifier<int> {
  void reportChanged(int collectionId) => emit(collectionId);
}

final momentCollectionsOverviewProvider =
    AsyncNotifierProvider.autoDispose<
      MomentCollectionsOverview,
      List<MomentCollectionDto>
    >(MomentCollectionsOverview.new, retry: kNoAsyncNotifierRetry);

class MomentCollectionsOverview extends AsyncNotifier<List<MomentCollectionDto>>
    with AsyncNotifierDisposeGuardMixin<List<MomentCollectionDto>> {
  @override
  Future<List<MomentCollectionDto>> build() async {
    attachDisposeGuard();
    return ref.read(momentCollectionsApiProvider).getCollections();
  }

  Future<void> refresh() async {
    try {
      final next = await ref
          .read(momentCollectionsApiProvider)
          .getCollections();
      if (!isDisposed) state = AsyncData(next);
    } catch (error, stack) {
      if (!isDisposed) state = AsyncError(error, stack);
    }
  }

  void insertCollection(MomentCollectionDto collection) {
    final current = state.value;
    if (current != null) {
      state = AsyncData(<MomentCollectionDto>[collection, ...current]);
    }
  }

  void replaceCollection(MomentCollectionDto collection) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData([
      for (final item in current)
        if (item.id == collection.id) collection else item,
    ]);
  }

  void removeCollection(int collectionId) {
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        current
            .where((item) => item.id != collectionId)
            .toList(growable: false),
      );
    }
  }
}
