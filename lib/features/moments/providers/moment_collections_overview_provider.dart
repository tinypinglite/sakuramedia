import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 时刻合集跨页变更广播；监听方重新读取合集摘要以同步数量和封面。
final momentCollectionMutationEventsProvider =
    StreamNotifierProvider<MomentCollectionMutationEvents, int>(
      MomentCollectionMutationEvents.new,
    );

class MomentCollectionMutationEvents extends BroadcastEventNotifier<int> {
  void reportChanged(int collectionId) => emit(collectionId);
}

final momentCollectionsOverviewProvider =
    AsyncNotifierProvider.autoDispose<
      MomentCollectionsOverview,
      List<MomentCollectionDto>
    >(MomentCollectionsOverview.new, retry: kNoAsyncNotifierRetry);

class MomentCollectionsOverview
    extends CollectionOverviewNotifier<MomentCollectionDto> {
  @override
  Future<List<MomentCollectionDto>> fetchCollections() =>
      ref.read(momentCollectionsApiProvider).getCollections();

  @override
  int idOf(MomentCollectionDto item) => item.id;
}
