import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/optimistic_patch_mixin.dart';

/// 切片合集详情 State：合集元信息 + 有序切片列表。
///
/// 合集切片量通常不大（后端 `_pageSize=50` 并发翻页拉全），本地始终持有完整
/// 有序列表，拖序 / 移除 / 硬删都对全量列表打补丁。
@immutable
class ClipCollectionDetailState {
  const ClipCollectionDetailState({
    required this.collection,
    required this.clips,
  });

  final ClipCollectionDto collection;
  final List<MediaClipDto> clips;

  bool get isEmpty => clips.isEmpty;

  ClipCollectionDetailState copyWith({
    ClipCollectionDto? collection,
    List<MediaClipDto>? clips,
  }) {
    return ClipCollectionDetailState(
      collection: collection ?? this.collection,
      clips: clips ?? this.clips,
    );
  }
}

/// 切片合集详情：加载合集元信息 + 全量切片，支持移除、删除本体。
///
/// removeClip / deleteClip 两处共用 [_mutationKey] 经 [withOptimisticPatch]
/// 串行乐观更新并自动回滚。family(collectionId) + autoDispose 随页面释放。
final clipCollectionDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ClipCollectionDetail, ClipCollectionDetailState, int>(
      ClipCollectionDetail.new,
      retry: kNoAsyncNotifierRetry,
    );

class ClipCollectionDetail extends AsyncNotifier<ClipCollectionDetailState>
    with
        AsyncNotifierDisposeGuardMixin<ClipCollectionDetailState>,
        OptimisticPatchMixin<ClipCollectionDetailState> {
  ClipCollectionDetail(this.collectionId);

  final int collectionId;

  static const Object _mutationKey = #clipCollectionDetailMutation;
  static const int _pageSize = 50;

  @override
  Future<ClipCollectionDetailState> build() {
    attachDisposeGuard();
    return _load();
  }

  Future<ClipCollectionDetailState> _load() async {
    final api = ref.read(clipCollectionsApiProvider);
    final detail = await api.getCollectionDetail(collectionId: collectionId);
    final clips = await api.getAllCollectionClips(
      collectionId: collectionId,
      pageSize: _pageSize,
    );
    return ClipCollectionDetailState(collection: detail, clips: clips);
  }

  Future<void> refresh() async {
    try {
      final next = await _load();
      if (isDisposed) return;
      state = AsyncData(next);
    } catch (error, stack) {
      if (isDisposed) return;
      state = AsyncError(error, stack);
    }
  }

  /// 从合集移除切片（乐观更新）；失败时回滚并返回错误消息。
  Future<String?> removeClip(int clipId) async {
    try {
      return await withOptimisticPatch<String?>(
        key: _mutationKey,
        apply: (current) => _dropClip(current, clipId),
        action: () async {
          await ref
              .read(clipCollectionsApiProvider)
              .removeClipFromCollection(
                collectionId: collectionId,
                clipId: clipId,
              );
          return null;
        },
      );
    } catch (error) {
      return ref.apiErrorMessage(
        error,
        fallback: ref.read(appLocalizationsProvider).errorRemoveFailed,
      );
    }
  }

  /// 删除切片本体（硬删，连同文件，并由后端从所有合集级联移除）；乐观更新，
  /// 失败时回滚并 rethrow。与 [removeClip]（仅解除本合集关联）语义不同。
  Future<void> deleteClip(int clipId) async {
    await withOptimisticPatch<void>(
      key: _mutationKey,
      apply: (current) => _dropClip(current, clipId),
      action: () => ref.read(clipsApiProvider).deleteClip(clipId: clipId),
    );
  }

  /// 编辑合集名称 / 描述后就地更新头部元信息（不重拉切片列表）。
  ///
  /// 保留 `clipCount = state.clips.length`：编辑响应中的计数可能尚未更新（服务端仅
  /// 在成员变化时更新），本地列表更可靠。
  void applyCollectionMeta(ClipCollectionDto next) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        collection: next.copyWith(clipCount: current.clips.length),
      ),
    );
  }

  ClipCollectionDetailState _dropClip(
    ClipCollectionDetailState current,
    int clipId,
  ) {
    final next = current.clips
        .where((clip) => clip.clipId != clipId)
        .toList(growable: false);
    if (next.length == current.clips.length) {
      return current;
    }
    return current.copyWith(
      clips: next,
      collection: current.collection.copyWith(clipCount: next.length),
    );
  }
}
