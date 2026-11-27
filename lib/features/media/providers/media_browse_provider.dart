import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/data/media_tag_dto.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/providers/session_scoped_invalidation.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 「媒体管理」可选的排序字段。`null` 表示不显式指定排序——由后端隐式使用
/// `created_at:desc`（入库时间倒序）作为默认视图。
enum MediaBrowseSortField { fileSize, heat }

List<MediaBrowseSortField> visibleMediaBrowseSortFields({
  required bool statsEnabled,
}) {
  return <MediaBrowseSortField>[
    for (final field in MediaBrowseSortField.values)
      if (statsEnabled || field != MediaBrowseSortField.heat) field,
  ];
}

extension MediaBrowseSortFieldX on MediaBrowseSortField {
  String get apiValue => switch (this) {
    MediaBrowseSortField.fileSize => 'file_size_bytes',
    MediaBrowseSortField.heat => 'heat',
  };

  /// 当前语言的排序字段名。
  String labelWith({required AppLocalizations l10n}) => switch (this) {
    MediaBrowseSortField.fileSize => l10n.mediaListSortFileSize,
    MediaBrowseSortField.heat => l10n.mediaListSortHeat,
  };
}

/// 归属筛选值：`null` 表示不限，即后端 `kind=all`。
/// 使用 [MediaListItemKind.jav] / [MediaListItemKind.video]，`unknown` 视为不限。
typedef MediaBrowseKindFilter = MediaListItemKind?;

enum MediaBrowseThumbnailGenerationFilter {
  pending,
  retryWait,
  terminal,
  succeeded,
}

extension MediaBrowseThumbnailGenerationFilterX
    on MediaBrowseThumbnailGenerationFilter {
  String get apiValue => switch (this) {
    MediaBrowseThumbnailGenerationFilter.pending => 'pending',
    MediaBrowseThumbnailGenerationFilter.retryWait => 'retry_wait',
    MediaBrowseThumbnailGenerationFilter.terminal => 'terminal',
    MediaBrowseThumbnailGenerationFilter.succeeded => 'succeeded',
  };

  /// 缩略图状态名（语言包）。
  String labelWith({required AppLocalizations l10n}) => switch (this) {
    MediaBrowseThumbnailGenerationFilter.pending =>
      l10n.mediaListThumbnailPending,
    MediaBrowseThumbnailGenerationFilter.retryWait =>
      l10n.mediaListThumbnailRetryWait,
    MediaBrowseThumbnailGenerationFilter.terminal =>
      l10n.mediaListThumbnailFailed,
    MediaBrowseThumbnailGenerationFilter.succeeded =>
      l10n.mediaListThumbnailCompleted,
  };
}

/// 后端 `kind` 查询参数：`jav` / `video` 明确下发，其它一律不加参数（后端默认 `all`）。
String? mediaBrowseKindWire(MediaBrowseKindFilter kind) => switch (kind) {
  MediaListItemKind.jav => 'jav',
  MediaListItemKind.video => 'video',
  MediaListItemKind.unknown || null => null,
};

/// 「媒体管理」筛选状态：不可变值对象，UI 改后调
/// `ref.read(mediaBrowseProvider.notifier).applyFilterState(next)` 生效。
@immutable
class MediaBrowseFilterState {
  const MediaBrowseFilterState({
    this.kind,
    this.libraryId,
    this.thumbnailGenerationState,
    this.search = '',
    this.sortField,
    this.sortDirection = SortDirection.desc,
  });

  final MediaBrowseKindFilter kind;
  final int? libraryId;
  final String search;
  final MediaBrowseThumbnailGenerationFilter? thumbnailGenerationState;

  /// `null` = 使用后端默认（入库时间倒序）；非 null 明确按选中字段+方向排序。
  final MediaBrowseSortField? sortField;
  final SortDirection sortDirection;

  static const MediaBrowseFilterState initial = MediaBrowseFilterState();

  String get trimmedSearch => search.trim();
  bool get hasSearch => trimmedSearch.isNotEmpty;

  /// 是否存在生效的筛选条件。**不含排序**。
  bool get hasActiveFilters =>
      kind != null ||
      libraryId != null ||
      thumbnailGenerationState != null ||
      hasSearch;

  /// 重置筛选条件但保留当前排序。
  MediaBrowseFilterState resetFilters() => MediaBrowseFilterState.initial
      .copyWith(sortField: sortField, sortDirection: sortDirection);

  /// 后端 `sort` 查询参数：未指定字段时不下发，让后端使用 `created_at:desc`；
  /// 选中字段后明确下发 `field:dir`。
  String? get sortWire {
    final field = sortField;
    return field == null ? null : '${field.apiValue}:${sortDirection.apiValue}';
  }

  MediaBrowseFilterState withoutStatsFeatures() =>
      sortField == MediaBrowseSortField.heat ? copyWith(sortField: null) : this;

  /// 触发按钮上显示的当前筛选摘要。只反映「归属」维度——库和排序有独立分节，
  /// 不再堆在 trigger 上避免文字变长。归属为 null 时用「全部媒体」占位。
  String triggerLabel(AppLocalizations l10n) {
    final kindValue = kind;
    if (kindValue == null || kindValue == MediaListItemKind.unknown) {
      return l10n.mediaListFilterAllMedia;
    }
    return kindValue.labelWith(l10n: l10n);
  }

  /// 可选筛选使用哨兵：省略 = 保持；传 `null` = 清空。
  MediaBrowseFilterState copyWith({
    MediaBrowseKindFilter? kind,
    Object? libraryId = _kSentinel,
    Object? thumbnailGenerationState = _kSentinel,
    String? search,
    Object? sortField = _kSentinel,
    SortDirection? sortDirection,
    bool resetKind = false,
  }) {
    return MediaBrowseFilterState(
      kind: resetKind ? null : (kind ?? this.kind),
      libraryId: identical(libraryId, _kSentinel)
          ? this.libraryId
          : libraryId as int?,
      thumbnailGenerationState: identical(thumbnailGenerationState, _kSentinel)
          ? this.thumbnailGenerationState
          : thumbnailGenerationState as MediaBrowseThumbnailGenerationFilter?,
      search: search ?? this.search,
      sortField: identical(sortField, _kSentinel)
          ? this.sortField
          : sortField as MediaBrowseSortField?,
      sortDirection: sortDirection ?? this.sortDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaBrowseFilterState &&
          other.kind == kind &&
          other.libraryId == libraryId &&
          other.thumbnailGenerationState == thumbnailGenerationState &&
          other.search == search &&
          other.sortField == sortField &&
          other.sortDirection == sortDirection;

  @override
  int get hashCode => Object.hash(
    kind,
    libraryId,
    thumbnailGenerationState,
    search,
    sortField,
    sortDirection,
  );
}

const Object _kSentinel = Object();

/// 「媒体管理」列表的远端数据 State：分页段 + 筛选。
@immutable
class MediaBrowseState {
  const MediaBrowseState({
    this.paged = const PagedListState<MediaListItemDto>(),
    this.filter = MediaBrowseFilterState.initial,
  });

  static const MediaBrowseState initial = MediaBrowseState();

  final PagedListState<MediaListItemDto> paged;
  final MediaBrowseFilterState filter;

  MediaBrowseState copyWith({
    PagedListState<MediaListItemDto>? paged,
    MediaBrowseFilterState? filter,
  }) {
    return MediaBrowseState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
    );
  }
}

/// 「媒体管理」列表控制器（Riverpod）：分页拉取全局 `/media`，持有筛选。
final mediaBrowseProvider =
    AsyncNotifierProvider<MediaBrowse, MediaBrowseState>(
      MediaBrowse.new,
      retry: kNoAsyncNotifierRetry,
    );

class MediaBrowse extends AsyncNotifier<MediaBrowseState>
    with
        PagedAsyncNotifierMixin<MediaBrowseState, MediaListItemDto>,
        FilterablePagedAsyncNotifierMixin<
          MediaBrowseState,
          MediaListItemDto,
          MediaBrowseFilterState
        > {
  @override
  MediaBrowseFilterState get initialFilter => MediaBrowseFilterState.initial;

  @override
  int get pageSize => 30;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorMediaListLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreMediaFailed;

  @override
  PagedListState<MediaListItemDto> pagedOf(MediaBrowseState s) => s.paged;

  @override
  MediaBrowseState applyPaged(
    MediaBrowseState s,
    PagedListState<MediaListItemDto> paged,
  ) => s.copyWith(paged: paged);

  @override
  Future<PaginatedResponseDto<MediaListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    final filter = ref.read(statsFeaturesEnabledProvider)
        ? activeFilter
        : activeFilter.withoutStatsFeatures();
    return ref
        .read(mediaApiProvider)
        .getMediaList(
          page: page,
          pageSize: pageSize,
          kind: mediaBrowseKindWire(filter.kind),
          libraryId: filter.libraryId,
          search: filter.trimmedSearch,
          thumbnailGenerationState: filter.thumbnailGenerationState?.apiValue,
          sort: filter.sortWire,
        );
  }

  @override
  Future<MediaBrowseState> build() async {
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    ref.listen(statsFeaturesEnabledProvider, (_, enabled) {
      if (enabled) return;
      final sanitized = activeFilter.withoutStatsFeatures();
      if (identical(sanitized, activeFilter)) return;
      unawaited(applyFilterState(sanitized));
    });
    final paged = await loadInitialPage();
    return MediaBrowseState(paged: paged, filter: activeFilter);
  }

  @override
  Future<void> applyFilterState(MediaBrowseFilterState next) {
    final effective = ref.read(statsFeaturesEnabledProvider)
        ? next
        : next.withoutStatsFeatures();
    return super.applyFilterState(effective);
  }

  @override
  MediaBrowseState applyFilterToState(
    MediaBrowseState state,
    MediaBrowseFilterState filter,
  ) => state.copyWith(filter: filter);

  /// 删除成功后，把已从服务端移除的条目从本地列表移除。
  void removeItemsByIds(Iterable<int> ids) {
    final current = state.value;
    if (current == null) return;
    final targets = ids.toSet();
    if (targets.isEmpty) return;
    invalidateInFlightLoadMore();
    final hadTransientState =
        current.paged.isLoadingMore ||
        current.paged.loadMoreErrorMessage != null;
    final basePaged = current.paged.copyWith(
      isLoadingMore: false,
      loadMoreErrorMessage: null,
    );
    final nextPaged = basePaged.removeWhere(
      (item) => targets.contains(item.id),
    );
    if (identical(nextPaged, basePaged) && !hadTransientState) return;
    state = AsyncData(current.copyWith(paged: nextPaged));
  }

  Future<void> deleteMediaFile(MediaListItemDto item) async {
    await ref.read(mediaApiProvider).deleteMedia(mediaId: item.id);
    if (isDisposed) return;
    removeItemsByIds([item.id]);
    await refresh();
  }

  void applyTagAssignment({
    required int mediaId,
    required List<MediaTagRefDto> tags,
    required bool isManuallyManaged,
  }) {
    final current = state.value;
    if (current == null) return;
    final index = current.paged.items.indexWhere((item) => item.id == mediaId);
    if (index < 0) return;
    final items = List<MediaListItemDto>.from(current.paged.items);
    items[index] = items[index].copyWithTags(
      tags: tags,
      isMediaTagsManuallyManaged: isManuallyManaged,
    );
    state = AsyncData(
      current.copyWith(
        paged: current.paged.copyWith(
          items: List<MediaListItemDto>.unmodifiable(items),
        ),
      ),
    );
  }
}
