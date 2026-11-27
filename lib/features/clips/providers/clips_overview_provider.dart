import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';

/// 我的切片列表的筛选值对象。目前只有排序字段，值对象化是为了套用
/// `FilterablePagedAsyncNotifierMixin`（`F` 必须是不可变可 `==` 值对象）。
@immutable
class ClipsFilter {
  const ClipsFilter({this.sort = defaultSort});

  static const String defaultSort = 'created_at:desc';

  final String sort;

  bool get isDefault => sort == defaultSort;

  ClipsFilter copyWith({String? sort}) => ClipsFilter(sort: sort ?? this.sort);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ClipsFilter && other.sort == sort);

  @override
  int get hashCode => sort.hashCode;
}

/// 我的切片首页 State：分页段 + 当前筛选。
@immutable
class ClipsOverviewState {
  const ClipsOverviewState({
    this.paged = const PagedListState<MediaClipDto>(),
    this.filter = const ClipsFilter(),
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

/// 我的切片首页分页列表（排序筛选驱动）。
///
/// 切排序时先更新控件并保留旧列表，防抖拉取的新结果成功后再原子替换。
/// autoDispose：离开页面即释放。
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
  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorClipLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreRetry;

  @override
  ClipsFilter get initialFilter => const ClipsFilter();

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
      .getMyClips(page: page, pageSize: pageSize, sort: activeFilter.sort);

  @override
  Future<ClipsOverviewState> build() async {
    attachDisposeGuard();
    final paged = await loadInitialPage();
    return ClipsOverviewState(paged: paged, filter: activeFilter);
  }

  /// 顶栏按钮切排序：值对象 `==` 短路，避免同值触发无谓请求。
  Future<void> applySort(String sort) =>
      applyFilterState(activeFilter.copyWith(sort: sort));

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
