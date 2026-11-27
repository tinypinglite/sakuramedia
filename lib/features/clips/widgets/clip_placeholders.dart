import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collection_detail_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 切片列表 / 详情加载态占位切片：真实 [MediaClipDto] + [BoneMock] 文案，
/// 封面为 `null` 不触发网络请求；时长给非零值让副信息骨块宽度接近真实。
List<MediaClipDto> clipPlaceholders({int count = 6}) {
  return List<MediaClipDto>.generate(
    count,
    (index) => MediaClipDto(
      clipId: -1 - index,
      mediaId: null,
      movieNumber: 'ABC-000',
      startOffsetSeconds: 0,
      endOffsetSeconds: 30,
      title: BoneMock.words(3),
      durationSeconds: 30,
      fileSizeBytes: 0,
      coverImage: null,
      streamUrl: '',
      createdAt: null,
    ),
    growable: false,
  );
}

/// 切片合集列表加载态占位合集：用真实 [ClipCollectionDto] 撑起真实卡片布局，
/// 文案取 [BoneMock]，封面为 `null` 不触发网络请求。
List<ClipCollectionDto> clipCollectionPlaceholders({int count = 6}) {
  return List<ClipCollectionDto>.generate(
    count,
    (index) => ClipCollectionDto(
      id: -1 - index,
      name: BoneMock.words(2),
      description: '',
      clipCount: 0,
      coverImage: null,
      createdAt: null,
      updatedAt: null,
    ),
    growable: false,
  );
}

/// 切片合集详情加载态占位：合集元信息 + [clipCount] 条切片，供详情页在
/// loading 分支渲染与真实内容同形的骨架。
ClipCollectionDetailState clipCollectionDetailPlaceholder({int clipCount = 6}) {
  return ClipCollectionDetailState(
    collection: ClipCollectionDto(
      id: -1,
      name: BoneMock.words(2),
      description: '',
      clipCount: clipCount,
      coverImage: null,
      createdAt: null,
      updatedAt: null,
    ),
    clips: clipPlaceholders(count: clipCount),
  );
}
