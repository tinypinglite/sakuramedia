import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_list_item_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 演员资料跨页变更广播。
final actorMutationEventsProvider =
    StreamNotifierProvider<ActorMutationEvents, ActorListItemDto>(
      ActorMutationEvents.new,
    );

class ActorMutationEvents extends BroadcastEventNotifier<ActorListItemDto> {
  void reportUpdated(ActorListItemDto actor) => emit(actor);
}
