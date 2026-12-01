import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 切片合集列表（一次性拉全，后端 `/clip-collections` 不分页）。
final clipCollectionsOverviewProvider =
    AsyncNotifierProvider.autoDispose<
      ClipCollectionsOverview,
      List<ClipCollectionDto>
    >(ClipCollectionsOverview.new, retry: kNoAsyncNotifierRetry);

class ClipCollectionsOverview
    extends CollectionOverviewNotifier<ClipCollectionDto> {
  @override
  Future<List<ClipCollectionDto>> fetchCollections() =>
      ref.read(clipCollectionsApiProvider).getCollections();

  @override
  int idOf(ClipCollectionDto item) => item.id;
}
