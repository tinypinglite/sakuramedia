import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/optimistic_patch_mixin.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';

/// 视频合集详情的排序值对象：`field == null` 表手动顺序（后端 `position:asc`）。
@immutable
class VideoCollectionSort {
  const VideoCollectionSort({this.field, this.direction = SortDirection.asc});

  /// 手动顺序（后端 `position:asc`）。
  static const VideoCollectionSort manual = VideoCollectionSort();

  final VideoSortField? field;
  final SortDirection direction;

  /// 传给后端的排序表达式；手动顺序返回 `null`。
  String? get apiValue {
    final f = field;
    return f == null ? null : '${f.apiValue}:${direction.apiValue}';
  }

  /// 当前是否为手动顺序：仅此模式下允许拖拽重排。
  bool get isManual => field == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VideoCollectionSort &&
          other.field == field &&
          other.direction == direction);

  @override
  int get hashCode => Object.hash(field, direction);
}

/// 视频合集详情 State：合集元信息 + 有序成员 + 当前排序。
@immutable
class VideoCollectionDetailState {
  const VideoCollectionDetailState({
    required this.collection,
    required this.items,
    this.sort = VideoCollectionSort.manual,
    this.filterUpdate = const FilterUpdateState.idle(),
  });

  final VideoCollectionDto collection;
  final List<VideoCollectionItemDto> items;
  final VideoCollectionSort sort;
  final FilterUpdateState filterUpdate;

  bool get isEmpty => items.isEmpty;

  VideoCollectionDetailState copyWith({
    VideoCollectionDto? collection,
    List<VideoCollectionItemDto>? items,
    VideoCollectionSort? sort,
    FilterUpdateState? filterUpdate,
  }) {
    return VideoCollectionDetailState(
      collection: collection ?? this.collection,
      items: items ?? this.items,
      sort: sort ?? this.sort,
      filterUpdate: filterUpdate ?? this.filterUpdate,
    );
  }
}

/// 视频合集详情：加载合集元信息 + 全量有序成员，支持排序、移除与删除。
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
    final (collection, items) = await _fetchDetail(VideoCollectionSort.manual);
    return VideoCollectionDetailState(
      collection: collection,
      items: items,
      sort: VideoCollectionSort.manual,
    );
  }

  Future<(VideoCollectionDto, List<VideoCollectionItemDto>)> _fetchDetail(
    VideoCollectionSort sort,
  ) async {
    final api = ref.read(videoCollectionsApiProvider);
    final collection = await api.getCollection(collectionId: collectionId);
    // 带上播放地址：详情列表与「交接信箱」共用，免去连播页二次全量拉取。
    final items = await api.getAllCollectionItems(
      collectionId: collectionId,
      sort: sort.apiValue,
      includePlayUrl: true,
    );
    return (collection, items);
  }

  Future<void> refresh() async {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    _sortRequests.cancel();
    try {
      final (collection, items) = await _fetchDetail(current.sort);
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

  /// 切换排序：保留旧 items 直到新数据回来。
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
    if (current == null || isDisposed || !_sortRequests.isCurrent(requestId)) {
      return;
    }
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

  VideoCollectionDetailState _withoutVideo(
    VideoCollectionDetailState s,
    int videoId,
  ) => s.copyWith(
    items: s.items
        .where((item) => item.video.id != videoId)
        .toList(growable: false),
  );

  /// 从合集移除成员（乐观更新）；失败回滚并返回错误消息。
  Future<String?> removeVideo(int videoItemId) async {
    try {
      return await withOptimisticPatch<String?>(
        key: _mutationKey,
        apply: (s) => _withoutVideo(s, videoItemId),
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
  Future<void> deleteVideo(int videoId) async {
    await withOptimisticPatch<void>(
      key: _mutationKey,
      apply: (s) => _withoutVideo(s, videoId),
      action: () => ref.read(videosApiProvider).deleteVideo(videoId),
    );
  }
}
