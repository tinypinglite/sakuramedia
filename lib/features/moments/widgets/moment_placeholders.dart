import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/providers/moment_collection_detail_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 时刻瀑布流加载态占位时刻：封面为 `null` 不触发网络请求，让真实 `MomentCard`
/// 撑起与数据到位后同形的骨架。
List<MomentListItem> momentListPlaceholders({int count = 8}) {
  return List<MomentListItem>.generate(
    count,
    (index) => MomentListItem(
      pointId: -1 - index,
      mediaId: 100 + index,
      movieNumber: 'ABC-${(index + 1).toString().padLeft(3, '0')}',
      thumbnailId: 0,
      offsetSeconds: 30,
      image: null,
    ),
    growable: false,
  );
}

/// 时刻合集列表加载态占位合集：用真实 [MomentCollectionDto] 撑起真实卡片布局。
List<MomentCollectionDto> momentCollectionPlaceholders({int count = 6}) {
  return List<MomentCollectionDto>.generate(
    count,
    (index) => MomentCollectionDto(
      id: -1 - index,
      name: BoneMock.words(2),
      description: '',
      pointCount: 0,
      coverImage: null,
      createdAt: null,
      updatedAt: null,
    ),
    growable: false,
  );
}

/// 时刻合集详情加载态占位：合集元信息 + [pointCount] 条时刻。
MomentCollectionDetailState momentCollectionDetailPlaceholder({
  int pointCount = 6,
}) {
  return MomentCollectionDetailState(
    collection: MomentCollectionDto(
      id: -1,
      name: BoneMock.words(2),
      description: '',
      pointCount: pointCount,
      coverImage: null,
      createdAt: null,
      updatedAt: null,
    ),
    points: List<MomentCollectionPointDto>.generate(
      pointCount,
      (index) => MomentCollectionPointDto(
        pointId: -1 - index,
        mediaId: 100 + index,
        movieNumber: 'ABC-000',
        videoItemId: null,
        thumbnailId: 0,
        offsetSeconds: 30,
        image: null,
        position: index,
      ),
      growable: false,
    ),
  );
}
