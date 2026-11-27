import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/playlists/data/dto/playlist_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

enum PlaylistMutationKind { created, updated, deleted }

/// 一次播放列表变更事件的载荷。
@immutable
class PlaylistMutationChange {
  const PlaylistMutationChange({
    required this.kind,
    this.playlist,
    this.deletedId,
  });

  final PlaylistMutationKind kind;

  /// 仅 [PlaylistMutationKind.created] / [PlaylistMutationKind.updated] 时有意义。
  final PlaylistDto? playlist;

  /// 仅 [PlaylistMutationKind.deleted] 时有意义。
  final int? deletedId;
}

/// 播放列表跨页变更广播。
final playlistMutationEventsProvider =
    StreamNotifierProvider<PlaylistMutationEvents, PlaylistMutationChange>(
      PlaylistMutationEvents.new,
    );

class PlaylistMutationEvents
    extends BroadcastEventNotifier<PlaylistMutationChange> {
  void reportCreated(PlaylistDto playlist) {
    emit(
      PlaylistMutationChange(
        kind: PlaylistMutationKind.created,
        playlist: playlist,
      ),
    );
  }

  void reportUpdated(PlaylistDto playlist) {
    emit(
      PlaylistMutationChange(
        kind: PlaylistMutationKind.updated,
        playlist: playlist,
      ),
    );
  }

  void reportDeleted(int playlistId) {
    emit(
      PlaylistMutationChange(
        kind: PlaylistMutationKind.deleted,
        deletedId: playlistId,
      ),
    );
  }
}
