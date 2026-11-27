import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

/// 视频合集列表（一次性拉全，后端 `/video-collections` 不分页）。
final videoCollectionsOverviewProvider =
    AsyncNotifierProvider.autoDispose<
      VideoCollectionsOverview,
      List<VideoCollectionDto>
    >(VideoCollectionsOverview.new, retry: kNoAsyncNotifierRetry);

class VideoCollectionsOverview extends AsyncNotifier<List<VideoCollectionDto>>
    with AsyncNotifierDisposeGuardMixin<List<VideoCollectionDto>> {
  @override
  Future<List<VideoCollectionDto>> build() async {
    attachDisposeGuard();
    return ref.read(videoCollectionsApiProvider).getCollections();
  }

  /// 保留态刷新：不切 loading；失败置 [AsyncError] 由 UI 兜底展示。
  Future<void> refresh() async {
    try {
      final next = await ref.read(videoCollectionsApiProvider).getCollections();
      if (isDisposed) return;
      state = AsyncData(next);
    } catch (error, stack) {
      if (isDisposed) return;
      state = AsyncError(error, stack);
    }
  }
}
