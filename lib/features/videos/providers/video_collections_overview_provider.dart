import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

/// 视频合集列表（一次性拉全，后端 `/video-collections` 不分页）。
final videoCollectionsOverviewProvider =
    AsyncNotifierProvider.autoDispose<
      VideoCollectionsOverview,
      List<VideoCollectionDto>
    >(VideoCollectionsOverview.new, retry: kNoAsyncNotifierRetry);

class VideoCollectionsOverview
    extends CollectionOverviewNotifier<VideoCollectionDto> {
  @override
  Future<List<VideoCollectionDto>> fetchCollections() =>
      ref.read(videoCollectionsApiProvider).getCollections();

  @override
  int idOf(VideoCollectionDto item) => item.id;
}
