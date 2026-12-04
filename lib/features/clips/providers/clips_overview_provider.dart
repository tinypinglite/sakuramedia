import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/shared/data/collection_membership_filter.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';

export 'package:sakuramedia/features/shared/data/collection_membership_filter.dart'
    show CollectionMembershipFilter;

/// 我的切片总览页筛选条件（排序 + 合集归属）。
typedef ClipsFilter = ({
  String sort,
  CollectionMembershipFilter collectionMembership,
});

const ClipsFilter initialClipsFilter = (
  sort: ClipsOverview.defaultSort,
  collectionMembership: CollectionMembershipFilter.all,
);

/// 我的切片首页 State：分页段 + 当前筛选条件。
@immutable
class ClipsOverviewState {
  const ClipsOverviewState({
    this.paged = const PagedListState<MediaClipDto>(),
    this.filter = initialClipsFilter,
  });

  final PagedListState<MediaClipDto> paged;
  final ClipsFilter filter;

  ClipsOverviewState copyWith({
    PagedListState<MediaClipDto>? paged,
    ClipsFilter? filter,
  }) {
    return ClipsOverviewState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
    );
  }
}

/// 我的切片首页分页列表（排序 + 合集归属筛选驱动）。
final clipsOverviewProvider =
    AsyncNotifierProvider.autoDispose<ClipsOverview, ClipsOverviewState>(
      ClipsOverview.new,
      retry: kNoAsyncNotifierRetry,
    );

class ClipsOverview extends AsyncNotifier<ClipsOverviewState>
    with
        PagedAsyncNotifierMixin<ClipsOverviewState, MediaClipDto>,
        FilterablePagedAsyncNotifierMixin<
          ClipsOverviewState,
          MediaClipDto,
          ClipsFilter
        > {
  static const String defaultSort = 'created_at:desc';

  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorClipLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRetry;

  @override
  ClipsFilter get initialFilter => initialClipsFilter;

  @override
  PagedListState<MediaClipDto> pagedOf(ClipsOverviewState s) => s.paged;

  @override
  ClipsOverviewState applyPaged(
    ClipsOverviewState s,
    PagedListState<MediaClipDto> paged,
  ) => s.copyWith(paged: paged);

  @override
  ClipsOverviewState applyFilterToState(
    ClipsOverviewState s,
    ClipsFilter filter,
  ) => s.copyWith(filter: filter);

  @override
  Future<PaginatedResponseDto<MediaClipDto>> fetchPage(
    int page,
    int pageSize,
  ) => ref
      .read(clipsApiProvider)
      .getMyClips(
        page: page,
        pageSize: pageSize,
        sort: activeFilter.sort,
        inCollection: activeFilter.collectionMembership.apiValue,
      );

  @override
  Future<ClipsOverviewState> build() async {
    final paged = await loadInitialPage();
    return ClipsOverviewState(paged: paged, filter: activeFilter);
  }

  /// 应用筛选或排序：Record 值相等短路，避免同值触发无谓请求。
  Future<void> applyFilter(ClipsFilter filter) => applyFilterState(filter);

  /// ClipMutation 广播补丁：从已加载列表中就地移除（同步扣 total / 重算 hasMore）。
  void removeClip(int clipId) {
    final current = state.value;
    if (current == null) return;
    final next = current.paged.removeWhere((c) => c.clipId == clipId);
    if (identical(next, current.paged)) return;
    state = AsyncData(current.copyWith(paged: next));
  }

  /// 重命名成功后就地替换（不动 total / hasMore）。
  void replaceClip(MediaClipDto clip) {
    final current = state.value;
    if (current == null) return;
    final next = current.paged.patchWhere(
      (c) => c.clipId == clip.clipId,
      (_) => clip,
    );
    if (identical(next, current.paged)) return;
    state = AsyncData(current.copyWith(paged: next));
  }
}
