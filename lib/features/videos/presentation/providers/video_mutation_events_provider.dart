import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';
import 'package:sakuramedia/features/videos/presentation/controllers/notifiers/video_mutation_change.dart';

export 'package:sakuramedia/features/videos/presentation/controllers/notifiers/video_mutation_change.dart';

/// videos 域跨页变更广播。
final videoMutationEventsProvider =
    StreamNotifierProvider<VideoMutationEvents, VideoMutationChange>(
      VideoMutationEvents.new,
    );

class VideoMutationEvents extends BroadcastEventNotifier<VideoMutationChange> {
  void reportDeleted(int videoId) {
    emit(
      VideoMutationChange(kind: VideoMutationKind.deleted, videoId: videoId),
    );
  }

  void reportCollectionMembershipChanged({
    required int videoId,
    int? collectionId,
    bool removedFromCollection = false,
  }) {
    emit(
      VideoMutationChange(
        kind: VideoMutationKind.collectionMembershipChanged,
        videoId: videoId,
        collectionId: collectionId,
        removedFromCollection: removedFromCollection,
      ),
    );
  }

  void reportCoverChanged({required int videoId}) {
    emit(
      VideoMutationChange(
        kind: VideoMutationKind.coverChanged,
        videoId: videoId,
      ),
    );
  }
}
