import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/moment_collections/data/dto/moment_collection_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/optimistic_patch_mixin.dart';

class MomentCollectionDetailState {
  const MomentCollectionDetailState({
    required this.collection,
    required this.points,
  });

  final MomentCollectionDto collection;
  final List<MomentCollectionPointDto> points;

  MomentCollectionDetailState copyWith({
    MomentCollectionDto? collection,
    List<MomentCollectionPointDto>? points,
  }) => MomentCollectionDetailState(
    collection: collection ?? this.collection,
    points: points ?? this.points,
  );
}

final momentCollectionDetailProvider = AsyncNotifierProvider.autoDispose
    .family<MomentCollectionDetail, MomentCollectionDetailState, int>(
      MomentCollectionDetail.new,
    );

class MomentCollectionDetail extends AsyncNotifier<MomentCollectionDetailState>
    with
        AsyncNotifierDisposeGuardMixin<MomentCollectionDetailState>,
        OptimisticPatchMixin<MomentCollectionDetailState> {
  MomentCollectionDetail(this.collectionId);

  final int collectionId;

  static const Object _mutationKey = #momentCollectionDetailMutation;

  @override
  bool get isOptimisticPatchDisposed => isDisposed;

  bool get isMutating => isInFlight(_mutationKey);

  @override
  Future<MomentCollectionDetailState> build() async {
    attachDisposeGuard();
    final api = ref.read(momentCollectionsApiProvider);
    final results = await Future.wait<Object>([
      api.getCollection(collectionId: collectionId),
      api.getAllCollectionPoints(collectionId: collectionId),
    ]);
    return MomentCollectionDetailState(
      collection: results[0] as MomentCollectionDto,
      points: results[1] as List<MomentCollectionPointDto>,
    );
  }

  Future<void> refresh() async {
    final api = ref.read(momentCollectionsApiProvider);
    try {
      final results = await Future.wait<Object>([
        api.getCollection(collectionId: collectionId),
        api.getAllCollectionPoints(collectionId: collectionId),
      ]);
      if (!isDisposed) {
        state = AsyncData(
          MomentCollectionDetailState(
            collection: results[0] as MomentCollectionDto,
            points: results[1] as List<MomentCollectionPointDto>,
          ),
        );
      }
    } catch (error, stack) {
      if (!isDisposed) state = AsyncError(error, stack);
    }
  }

  Future<void> removePoint(int pointId) async {
    if (state.value == null) return;
    await withOptimisticPatch<void>(
      key: _mutationKey,
      apply: (current) => _dropPoint(current, pointId),
      action: () => ref
          .read(momentCollectionsApiProvider)
          .removePoint(collectionId: collectionId, pointId: pointId),
    );
  }

  /// 删除时刻标记本体（硬删，并由后端从所有合集级联移除）；乐观更新，失败时回滚
  /// 并 rethrow。与 [removePoint]（仅解除本合集关联）语义不同。
  Future<void> deletePoint(int pointId) async {
    if (state.value == null) return;
    await withOptimisticPatch<void>(
      key: _mutationKey,
      apply: (current) => _dropPoint(current, pointId),
      action: () =>
          ref.read(mediaApiProvider).deleteMediaPoint(pointId: pointId),
    );
  }

  void replaceCollection(MomentCollectionDto collection) {
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(collection: collection));
    }
  }

  MomentCollectionDetailState _dropPoint(
    MomentCollectionDetailState current,
    int pointId,
  ) {
    final points = current.points
        .where((point) => point.pointId != pointId)
        .toList(growable: false);
    if (points.length == current.points.length) return current;
    return current.copyWith(
      collection: MomentCollectionDto(
        id: current.collection.id,
        name: current.collection.name,
        description: current.collection.description,
        pointCount: points.length,
        coverImage: current.collection.coverImage,
        createdAt: current.collection.createdAt,
        updatedAt: current.collection.updatedAt,
      ),
      points: points,
    );
  }
}
