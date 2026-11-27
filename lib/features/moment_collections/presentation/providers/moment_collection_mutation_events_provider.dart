import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 时刻合集跨页变更广播；监听方重新读取合集摘要以同步数量和封面。
final momentCollectionMutationEventsProvider =
    StreamNotifierProvider<MomentCollectionMutationEvents, int>(
      MomentCollectionMutationEvents.new,
    );

class MomentCollectionMutationEvents extends BroadcastEventNotifier<int> {
  void reportChanged(int collectionId) => emit(collectionId);
}
