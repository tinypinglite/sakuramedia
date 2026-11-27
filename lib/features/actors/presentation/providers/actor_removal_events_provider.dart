import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 女优合并后跨页移除广播：通知列表把被合并掉的卡片摘掉。
final actorRemovalEventsProvider =
    StreamNotifierProvider<ActorRemovalEvents, List<int>>(
      ActorRemovalEvents.new,
    );

class ActorRemovalEvents extends BroadcastEventNotifier<List<int>> {
  void reportRemoved(List<int> actorIds) {
    if (actorIds.isEmpty) return;
    emit(List<int>.unmodifiable(actorIds));
  }
}
