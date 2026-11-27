import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collection_detail_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 视频合集列表加载态占位合集。
List<VideoCollectionDto> videoCollectionPlaceholders({int count = 6}) {
  return List<VideoCollectionDto>.generate(
    count,
    (index) => VideoCollectionDto(
      id: -1 - index,
      name: BoneMock.words(2),
      itemCount: 3,
    ),
    growable: false,
  );
}

/// 视频合集详情加载态占位：合集元信息 + [itemCount] 条 16:9 占位视频。
VideoCollectionDetailState videoCollectionDetailPlaceholder({
  int itemCount = 6,
}) {
  return VideoCollectionDetailState(
    collection: VideoCollectionDto(
      id: -1,
      name: BoneMock.words(2),
      description: BoneMock.words(8),
      itemCount: itemCount,
    ),
    items: List<VideoCollectionItemDto>.generate(
      itemCount,
      (index) => VideoCollectionItemDto(
        position: index,
        video: _videoPlaceholder(index),
      ),
      growable: false,
    ),
  );
}

/// 视频瀑布流加载态占位视频：16:9 封面尺寸保证骨架与真实网格比例一致。
List<VideoItemListItemDto> videoSummaryPlaceholders({int count = 8}) {
  return List<VideoItemListItemDto>.generate(
    count,
    _videoPlaceholder,
    growable: false,
  );
}

VideoItemListItemDto _videoPlaceholder(int index) {
  return VideoItemListItemDto(
    id: -1 - index,
    title: BoneMock.words(3),
    mediaCount: 3,
    canPlay: false,
    coverWidth: 1920,
    coverHeight: 1080,
    durationSeconds: 1800,
    releaseDate: DateTime(2026, 1, 1),
  );
}
