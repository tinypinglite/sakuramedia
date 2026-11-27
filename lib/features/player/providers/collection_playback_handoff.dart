import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

/// 合集详情页 → 连播页的一次性成员交接信箱。
final collectionPlaybackHandoffProvider = Provider<CollectionPlaybackHandoff>(
  (ref) => CollectionPlaybackHandoff(),
);

/// 合集详情页 → 连播页 的一次性「交接信箱」。
///
/// 详情页在跳转连播页前暂存已排序、可直接播放的成员列表；连播页打开时取走即清，
/// 避免重复全量拉取；深链 / 刷新等取不到时回退到自行拉取。
class CollectionPlaybackHandoff {
  ({int collectionId, String? sort, List<VideoCollectionItemDto> items})?
  _video;
  ({int collectionId, List<MediaClipDto> clips})? _clip;

  void offerVideoItems({
    required int collectionId,
    required String? sort,
    required List<VideoCollectionItemDto> items,
  }) {
    _video = (collectionId: collectionId, sort: sort, items: items);
  }

  List<VideoCollectionItemDto>? takeVideoItems({
    required int collectionId,
    required String? sort,
  }) {
    final cached = _video;
    if (cached == null ||
        cached.collectionId != collectionId ||
        cached.sort != sort) {
      return null;
    }
    _video = null;
    return cached.items;
  }

  void offerClips({
    required int collectionId,
    required List<MediaClipDto> clips,
  }) {
    _clip = (collectionId: collectionId, clips: clips);
  }

  List<MediaClipDto>? takeClips({required int collectionId}) {
    final cached = _clip;
    if (cached == null || cached.collectionId != collectionId) {
      return null;
    }
    _clip = null;
    return cached.clips;
  }
}
