import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 视频跨页变更的类别。
enum VideoMutationKind {
  /// 视频被删除（全局删除，影响所有展示该视频的列表）。
  deleted,

  /// 视频的合集归属发生变化（加入 / 移出合集，影响合集封面与计数）。
  collectionMembershipChanged,

  /// 视频封面发生变化。
  coverChanged,
}

/// 一次视频变更事件的载荷。
@immutable
class VideoMutationChange {
  const VideoMutationChange({
    required this.kind,
    required this.videoId,
    this.collectionId,
    this.removedFromCollection = false,
  });

  final VideoMutationKind kind;
  final int videoId;

  /// 仅 [VideoMutationKind.collectionMembershipChanged] 时有意义，可能为空。
  final int? collectionId;
  final bool removedFromCollection;
}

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
