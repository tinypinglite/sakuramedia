import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/optimistic_patch_mixin.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/videos/presentation/controllers/listing/video_filter_state.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_collection_detail_state.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_collection_sort.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';

/// 视频合集详情：加载合集元信息 + 全量有序成员，支持排序与移除。
///
/// **本仓库第二个 [OptimisticPatchMixin] 采用者**（首个：clip_collection_detail）：
/// removeItem / deleteVideo 两处都用 [withOptimisticPatch]，共用
/// [_mutationKey] 让「同时只允许一个 mutation」（等价原 controller `_isMutating`
/// bool）。removeItem 返回 `Future<String?>` 供调用点直接展示失败文案；
/// deleteVideo 则把异常交给确认弹层处理，以便请求中保持确认按钮的 loading 状态。
///
/// [applySort] 走独立的「保留旧列表 → 拉新排序 → 覆盖」路径，不占 [_mutationKey]，
/// 与批 2 的筛选切换视觉策略一致（现有 controller 也是这么做的：`applySort` 期间
/// items 保留、失败仍保留原列表并写 errorMessage）。
///
/// family(collectionId) + autoDispose：每合集独立实例，离开页面即释放。
final videoCollectionDetailProvider = AsyncNotifierProvider.autoDispose
    .family<VideoCollectionDetail, VideoCollectionDetailState, int>(
      VideoCollectionDetail.new,
      retry: kNoAsyncNotifierRetry,
    );

class VideoCollectionDetail extends AsyncNotifier<VideoCollectionDetailState>
    with
        AsyncNotifierDisposeGuardMixin<VideoCollectionDetailState>,
        OptimisticPatchMixin<VideoCollectionDetailState> {
  VideoCollectionDetail(this.collectionId);

  final int collectionId;

  static const Object _mutationKey = #videoCollectionDetailMutation;
  late final DebouncedLatestRequest _sortRequests = DebouncedLatestRequest();

  @override
  Future<VideoCollectionDetailState> build() async {
    attachDisposeGuard();
    ref.listen(videoMutationEventsProvider, (_, next) {
      final change = next.value;
      final current = state.value;
      if (change == null || current == null) return;
      if (change.kind == VideoMutationKind.coverChanged) {
        if (current.items.any((item) => item.video.id == change.videoId)) {
          unawaited(refresh());
        }
        return;
      }
      if (change.kind != VideoMutationKind.deleted &&
          !(change.removedFromCollection &&
              change.collectionId == collectionId)) {
        return;
      }
      final items = current.items
          .where((item) => item.video.id != change.videoId)
          .toList();
      if (items.length == current.items.length) return;
      _sortRequests.cancel();
      state = AsyncData(
        current.copyWith(
          items: items,
          filterUpdate: const FilterUpdateState.idle(),
        ),
      );
    });
    ref.onDispose(_sortRequests.dispose);
    final api = ref.read(videoCollectionsApiProvider);
    final collection = await api.getCollection(collectionId: collectionId);
    final items = await api.getAllCollectionItems(
      collectionId: collectionId,
      sort: VideoCollectionSort.manual.apiValue,
      // 带上播放地址：成员既供详情列表展示，也可经「交接信箱」直接交给连播页
      // 组装播放列表，省去连播页二次全量拉取。
      includePlayUrl: true,
    );
    return VideoCollectionDetailState(
      collection: collection,
      items: items,
      sort: VideoCollectionSort.manual,
    );
  }

  Future<void> refresh() async {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    _sortRequests.cancel();
    try {
      final api = ref.read(videoCollectionsApiProvider);
      final collection = await api.getCollection(collectionId: collectionId);
      final items = await api.getAllCollectionItems(
        collectionId: collectionId,
        sort: current.sort.apiValue,
        includePlayUrl: true,
      );
      if (isDisposed) return;
      state = AsyncData(
        current.copyWith(
          collection: collection,
          items: items,
          filterUpdate: const FilterUpdateState.idle(),
        ),
      );
    } catch (error, stack) {
      if (isDisposed) return;
      state = AsyncError(error, stack);
    }
  }

  /// 切换排序：保留旧 items 直到新数据回来（对齐原 controller `applySort`
  /// 视觉——不切 AsyncLoading，与「筛选切换保留列表」策略一致）。
  Future<void> applySort({
    required VideoSortField? field,
    SortDirection? direction,
  }) {
    final current = state.value;
    if (current == null) return Future<void>.value();
    final nextSort = VideoCollectionSort(
      field: field,
      direction: direction ?? current.sort.direction,
    );
    if (nextSort == current.sort) return Future<void>.value();
    // 先写 sort（工具条与拖拽开关即时切换），保留旧 items 到新数据回来。
    state = AsyncData(
      current.copyWith(
        sort: nextSort,
        filterUpdate: const FilterUpdateState.waiting(),
      ),
    );
    return _sortRequests.schedule(
      (requestId) => _loadSort(requestId, nextSort),
    );
  }

  Future<void> retrySort() {
    final current = state.value;
    if (current == null) return Future<void>.value();
    state = AsyncData(
      current.copyWith(filterUpdate: const FilterUpdateState.loading()),
    );
    return _sortRequests.runNow(
      (requestId) => _loadSort(requestId, current.sort),
    );
  }

  Future<void> _loadSort(int requestId, VideoCollectionSort sort) async {
    final current = state.value;
    if (current == null) return;
    if (isDisposed || !_sortRequests.isCurrent(requestId)) return;
    state = AsyncData(
      current.copyWith(filterUpdate: const FilterUpdateState.loading()),
    );
    try {
      final items = await ref
          .read(videoCollectionsApiProvider)
          .getAllCollectionItems(
            collectionId: collectionId,
            sort: sort.apiValue,
            includePlayUrl: true,
          );
      if (isDisposed || !_sortRequests.isCurrent(requestId)) return;
      final now = state.value ?? current;
      state = AsyncData(
        now.copyWith(
          items: items,
          filterUpdate: const FilterUpdateState.idle(),
        ),
      );
    } catch (error) {
      if (isDisposed || !_sortRequests.isCurrent(requestId)) return;
      final now = state.value ?? current;
      state = AsyncData(
        now.copyWith(
          filterUpdate: FilterUpdateState.failed(
            ref.apiErrorMessage(
              error,
              fallback: ref
                  .read(appLocalizationsProvider)
                  .errorFilterUpdateFailed,
            ),
          ),
        ),
      );
    }
  }

  /// 从合集移除成员（乐观更新）；失败回滚并返回错误消息。
  Future<String?> removeVideo(int videoItemId) async {
    try {
      return await withOptimisticPatch<String?>(
        key: _mutationKey,
        apply: (s) => s.copyWith(
          items: s.items
              .where((item) => item.video.id != videoItemId)
              .toList(growable: false),
        ),
        action: () async {
          await ref
              .read(videoCollectionsApiProvider)
              .removeVideoFromCollection(
                collectionId: collectionId,
                videoItemId: videoItemId,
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

  /// 彻底删除视频本体（连同文件，不可恢复）；乐观更新，失败回滚并 rethrow。
  /// 与 [removeVideo] 区别：调用 `videosApi.deleteVideo` 删除视频本身而非仅解除
  /// 合集归属，调用方成功后应广播 `reportDeleted`（而非成员变化）。
  Future<void> deleteVideo(int videoId) async {
    await withOptimisticPatch<void>(
      key: _mutationKey,
      apply: (s) => s.copyWith(
        items: s.items
            .where((item) => item.video.id != videoId)
            .toList(growable: false),
      ),
      action: () => ref.read(videosApiProvider).deleteVideo(videoId),
    );
  }
}
