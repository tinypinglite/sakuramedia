import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/core/format/sort_direction.dart'
    show SortDirection, SortDirectionX;

/// 视频列表页的 family 身份，桌面与移动各保留独立的分页与筛选进度。
enum VideoSummaryScope { desktop, mobile }

/// 非 JAV 视频列表的排序字段，对齐后端 `sort=created_at|title|duration|file_size`。
enum VideoSortField { createdAt, title, duration, fileSize }

extension VideoSortFieldX on VideoSortField {
  String get apiValue => switch (this) {
    VideoSortField.createdAt => 'created_at',
    VideoSortField.title => 'title',
    VideoSortField.duration => 'duration',
    VideoSortField.fileSize => 'file_size',
  };

  String labelWith(AppLocalizations l10n) => switch (this) {
    VideoSortField.createdAt => l10n.videoSortCreatedAt,
    VideoSortField.title => l10n.videoSortTitle,
    VideoSortField.duration => l10n.videoSortDuration,
    VideoSortField.fileSize => l10n.videoSortFileSize,
  };
}

const Object _videoFilterUnset = Object();

/// 视频列表的排序、合集归属与媒体库筛选。
@immutable
class VideoFilterState {
  const VideoFilterState({
    this.sortField = VideoSortField.createdAt,
    this.sortDirection = SortDirection.desc,
    this.uncollected = false,
    this.libraryId,
  });

  final VideoSortField sortField;
  final SortDirection sortDirection;

  /// 只保留不属于任何视频合集的条目（后端 `uncollected=true`）。
  final bool uncollected;
  final int? libraryId;

  static const VideoFilterState initial = VideoFilterState();

  /// 是否存在生效的筛选条件（不含排序）。
  bool get hasActiveFilters => uncollected || libraryId != null;

  String get sortExpression =>
      '${sortField.apiValue}:${sortDirection.apiValue}';

  String triggerLabel(AppLocalizations l10n) =>
      uncollected ? l10n.videoFilterUncollected : l10n.videoFilterAll;

  /// 重置筛选条件但保留当前排序。
  VideoFilterState resetFilters() => VideoFilterState.initial.copyWith(
    sortField: sortField,
    sortDirection: sortDirection,
  );

  bool matches(VideoFilterState other) =>
      sortField == other.sortField &&
      sortDirection == other.sortDirection &&
      uncollected == other.uncollected &&
      libraryId == other.libraryId;

  VideoFilterState copyWith({
    VideoSortField? sortField,
    SortDirection? sortDirection,
    bool? uncollected,
    Object? libraryId = _videoFilterUnset,
  }) {
    return VideoFilterState(
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
      uncollected: uncollected ?? this.uncollected,
      libraryId: identical(libraryId, _videoFilterUnset)
          ? this.libraryId
          : libraryId as int?,
    );
  }
}

@immutable
class VideoSummaryState {
  const VideoSummaryState({required this.paged, required this.filter});

  final PagedListState<VideoItemListItemDto> paged;
  final VideoFilterState filter;

  VideoSummaryState copyWith({
    PagedListState<VideoItemListItemDto>? paged,
    VideoFilterState? filter,
  }) {
    return VideoSummaryState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
    );
  }
}

/// 桌面与移动 PornBox 共用的分页列表状态。
final videoSummaryProvider = AsyncNotifierProvider.autoDispose
    .family<VideoSummary, VideoSummaryState, VideoSummaryScope>(
      VideoSummary.new,
      retry: kNoAsyncNotifierRetry,
    );

class VideoSummary extends AsyncNotifier<VideoSummaryState>
    with
        PagedAsyncNotifierMixin<VideoSummaryState, VideoItemListItemDto>,
        FilterablePagedAsyncNotifierMixin<
          VideoSummaryState,
          VideoItemListItemDto,
          VideoFilterState
        > {
  VideoSummary(this.scope);

  final VideoSummaryScope scope;

  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorVideoListLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  @override
  VideoFilterState get initialFilter => VideoFilterState.initial;

  @override
  PagedListState<VideoItemListItemDto> pagedOf(VideoSummaryState state) =>
      state.paged;

  @override
  VideoSummaryState applyPaged(
    VideoSummaryState state,
    PagedListState<VideoItemListItemDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  VideoSummaryState applyFilterToState(
    VideoSummaryState state,
    VideoFilterState filter,
  ) => state.copyWith(filter: filter);

  @override
  Future<VideoSummaryState> build() async {
    ref.listen(videoMutationEventsProvider, (_, next) {
      final change = next.value;
      if (change?.kind == VideoMutationKind.deleted) {
        _removeDeletedVideo(change!.videoId);
      } else if (change?.kind == VideoMutationKind.coverChanged) {
        refresh();
      }
    });
    final paged = await loadInitialPage();
    return VideoSummaryState(paged: paged, filter: activeFilter);
  }

  @override
  Future<PaginatedResponseDto<VideoItemListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    return ref
        .read(videosApiProvider)
        .getVideos(
          page: page,
          pageSize: pageSize,
          sort: activeFilter.sortExpression,
          uncollected: activeFilter.uncollected,
          libraryId: activeFilter.libraryId,
        );
  }

  Future<void> applyFilter(VideoFilterState filter) => applyFilterState(filter);

  void _removeDeletedVideo(int videoId) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final paged = current.paged.removeWhere((video) => video.id == videoId);
    if (identical(paged, current.paged)) {
      return;
    }
    state = AsyncData(current.copyWith(paged: paged));
  }
}
