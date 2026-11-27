import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/clips/presentation/controllers/clip_mutation_change.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

export 'package:sakuramedia/features/clips/presentation/controllers/clip_mutation_change.dart';

/// 切片跨页变更广播：删除与合集归属/排序/改名变更均经此广播。
final clipMutationEventsProvider =
    StreamNotifierProvider<ClipMutationEvents, ClipMutationChange>(
      ClipMutationEvents.new,
    );

class ClipMutationEvents extends BroadcastEventNotifier<ClipMutationChange> {
  void reportDeleted(int clipId) {
    emit(ClipMutationChange(kind: ClipMutationKind.deleted, clipId: clipId));
  }

  void reportCollectionMembershipChanged({int? clipId, int? collectionId}) {
    emit(
      ClipMutationChange(
        kind: ClipMutationKind.collectionMembershipChanged,
        clipId: clipId,
        collectionId: collectionId,
      ),
    );
  }
}
