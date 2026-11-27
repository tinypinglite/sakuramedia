import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

/// 媒体文件标签指派发生变更的广播。
class MediaTagAssignmentChange {
  const MediaTagAssignmentChange();
}

final mediaTagAssignmentEventsProvider =
    StreamNotifierProvider<MediaTagAssignmentEvents, MediaTagAssignmentChange>(
      MediaTagAssignmentEvents.new,
    );

class MediaTagAssignmentEvents
    extends BroadcastEventNotifier<MediaTagAssignmentChange> {
  void reportChange(MediaTagAssignmentChange change) => emit(change);
}
