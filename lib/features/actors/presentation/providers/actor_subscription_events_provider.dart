import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 女优订阅变更记录：由单片切换动作广播，供已加载列表就地补丁。
class ActorSubscriptionChange {
  const ActorSubscriptionChange({
    required this.actorId,
    required this.isSubscribed,
  });

  final int actorId;
  final bool isSubscribed;
}

/// 跨页女优订阅变更广播。
final actorSubscriptionEventsProvider =
    StreamNotifierProvider<ActorSubscriptionEvents, ActorSubscriptionChange>(
      ActorSubscriptionEvents.new,
    );

class ActorSubscriptionEvents
    extends BroadcastEventNotifier<ActorSubscriptionChange> {
  void reportChange({required int actorId, required bool isSubscribed}) {
    emit(ActorSubscriptionChange(actorId: actorId, isSubscribed: isSubscribed));
  }
}
