import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

const Object _browseSentinel = Object();

/// 媒体库卡片墙总览列表（含条目数、未匹配数、代表封面与扫描状态）。
final mediaLibraryOverviewListProvider =
    FutureProvider.autoDispose<List<MediaLibraryDto>>((ref) {
      invalidateOnSessionChange(ref);
      return ref.read(mediaLibrariesApiProvider).getLibraries(includeStats: true);
    });

/// 单个媒体库详情（含统计和活动扫描任务）。
final mediaLibraryDetailProvider = FutureProvider.autoDispose
    .family<MediaLibraryDto, int>((ref, libraryId) {
      invalidateOnSessionChange(ref);
      return ref
          .read(mediaLibrariesApiProvider)
          .getLibrary(libraryId, includeStats: true);
    });

/// 单个媒体库「全部平铺」视频分页列表。
final libraryVideosProvider = AsyncNotifierProvider.autoDispose
    .family<LibraryVideosNotifier, PagedListState<VideoItemListItemDto>, int>(
      LibraryVideosNotifier.new,
      retry: kNoAsyncNotifierRetry,
    );

class LibraryVideosNotifier
    extends AsyncNotifier<PagedListState<VideoItemListItemDto>>
    with
        PagedAsyncNotifierMixin<
          PagedListState<VideoItemListItemDto>,
          VideoItemListItemDto
        > {
  LibraryVideosNotifier(this.libraryId);

  final int libraryId;

  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorVideoListLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  @override
  PagedListState<VideoItemListItemDto> pagedOf(
    PagedListState<VideoItemListItemDto> state,
  ) => state;

  @override
  PagedListState<VideoItemListItemDto> applyPaged(
    PagedListState<VideoItemListItemDto> state,
    PagedListState<VideoItemListItemDto> paged,
  ) => paged;

  @override
  Object? itemKeyOf(VideoItemListItemDto item) => item.id;

  @override
  Future<PaginatedResponseDto<VideoItemListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    return ref
        .read(videosApiProvider)
        .getVideos(libraryId: libraryId, page: page, pageSize: pageSize);
  }

  @override
  Future<PagedListState<VideoItemListItemDto>> build() {
    invalidateOnSessionChange(ref);
    return loadInitialPage();
  }
}

@immutable
class LibraryFolderBrowseState {
  const LibraryFolderBrowseState({
    required this.browse,
    required this.paged,
    this.path = '',
    this.includeDescendants,
    this.subfolder,
  });

  final LibraryFolderBrowseDto browse;
  final PagedListState<LibraryFolderMediaItemDto> paged;
  final String path;
  final bool? includeDescendants;
  final String? subfolder;

  LibraryFolderBrowseState copyWith({
    LibraryFolderBrowseDto? browse,
    PagedListState<LibraryFolderMediaItemDto>? paged,
    String? path,
    Object? includeDescendants = _browseSentinel,
    Object? subfolder = _browseSentinel,
  }) {
    return LibraryFolderBrowseState(
      browse: browse ?? this.browse,
      paged: paged ?? this.paged,
      path: path ?? this.path,
      includeDescendants: identical(includeDescendants, _browseSentinel)
          ? this.includeDescendants
          : includeDescendants as bool?,
      subfolder: identical(subfolder, _browseSentinel)
          ? this.subfolder
          : subfolder as String?,
    );
  }
}

/// 外部扫描媒体库文件夹与分季分页浏览状态。
final libraryFolderBrowseProvider = AsyncNotifierProvider.autoDispose
    .family<LibraryFolderBrowseNotifier, LibraryFolderBrowseState, int>(
      LibraryFolderBrowseNotifier.new,
      retry: kNoAsyncNotifierRetry,
    );

class LibraryFolderBrowseNotifier
    extends AsyncNotifier<LibraryFolderBrowseState>
    with
        PagedAsyncNotifierMixin<
          LibraryFolderBrowseState,
          LibraryFolderMediaItemDto
        > {
  LibraryFolderBrowseNotifier(this.libraryId);

  final int libraryId;

  String _path = '';
  bool? _includeDescendants;
  String? _subfolder;
  int _reloadGeneration = 0;

  @override
  int get pageSize => 40;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).mediaLibraryLoadFailedFallback;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreMediaFailed;

  @override
  PagedListState<LibraryFolderMediaItemDto> pagedOf(
    LibraryFolderBrowseState state,
  ) => state.paged;

  @override
  LibraryFolderBrowseState applyPaged(
    LibraryFolderBrowseState state,
    PagedListState<LibraryFolderMediaItemDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  Object? itemKeyOf(LibraryFolderMediaItemDto item) => item.mediaId;

  Future<LibraryFolderBrowseDto> _fetchBrowsePage(int page, int pageSize) {
    return ref
        .read(mediaLibraryBrowseApiProvider)
        .browseFolders(
          libraryId: libraryId,
          path: _path,
          includeDescendantItems: _includeDescendants,
          subfolder: _subfolder,
          sort: 'name:asc',
          page: page,
          pageSize: pageSize,
        );
  }

  @override
  Future<PaginatedResponseDto<LibraryFolderMediaItemDto>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final res = await _fetchBrowsePage(page, pageSize);
    return res.items;
  }

  @override
  Future<LibraryFolderBrowseState> build() async {
    invalidateOnSessionChange(ref);
    final res = await _fetchBrowsePage(initialPage, pageSize);
    return LibraryFolderBrowseState(
      browse: res,
      paged: PagedListState<LibraryFolderMediaItemDto>.fromFirstPage(res.items),
      path: _path,
      includeDescendants: _includeDescendants,
      subfolder: _subfolder,
    );
  }

  Future<void> enterFolder(String targetPath) async {
    _path = targetPath;
    _includeDescendants = null;
    _subfolder = null;
    await _reloadCurrentQuery();
  }

  Future<void> selectSeasonFilter({
    required bool? includeDescendants,
    required String? subfolder,
  }) async {
    _includeDescendants = includeDescendants;
    _subfolder = subfolder;
    await _reloadCurrentQuery();
  }

  @override
  Future<void> reload({
    LibraryFolderBrowseState Function(LibraryFolderBrowseState current)?
    updateBaseState,
  }) {
    return _reloadCurrentQuery();
  }

  @override
  Future<String?> refresh() async {
    final current = state.value;
    if (current == null) {
      await _reloadCurrentQuery();
      return null;
    }
    if (isLoadingAll || pagedOf(current).isLoadingMore) {
      return null;
    }
    final gen = _reloadGeneration;
    invalidateInFlightLoadMore();
    try {
      final res = await _fetchBrowsePage(initialPage, pageSize);
      if (!ref.mounted || gen != _reloadGeneration) return null;
      final currentAfter = state.value ?? current;
      state = AsyncData(
        currentAfter.copyWith(
          browse: res,
          paged: PagedListState<LibraryFolderMediaItemDto>.fromFirstPage(
            res.items,
          ),
          path: _path,
          includeDescendants: _includeDescendants,
          subfolder: _subfolder,
        ),
      );
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: initialLoadErrorText);
    }
  }

  Future<void> _reloadCurrentQuery() async {
    final gen = ++_reloadGeneration;
    invalidateInFlightLoadMore();
    state = const AsyncLoading<LibraryFolderBrowseState>();
    final next = await AsyncValue.guard<LibraryFolderBrowseState>(() async {
      final res = await _fetchBrowsePage(initialPage, pageSize);
      return LibraryFolderBrowseState(
        browse: res,
        paged: PagedListState<LibraryFolderMediaItemDto>.fromFirstPage(
          res.items,
        ),
        path: _path,
        includeDescendants: _includeDescendants,
        subfolder: _subfolder,
      );
    });
    if (!ref.mounted || gen != _reloadGeneration) return;
    state = next;
  }
}

@immutable
class LibraryUnmatchedState {
  const LibraryUnmatchedState({required this.paged, this.status = 'unmatched'});

  final PagedListState<UnmatchedMediaDto> paged;
  final String status;

  LibraryUnmatchedState copyWith({
    PagedListState<UnmatchedMediaDto>? paged,
    String? status,
  }) => LibraryUnmatchedState(
    paged: paged ?? this.paged,
    status: status ?? this.status,
  );
}

/// 单个媒体库未匹配池分页列表状态（支持待处理 / 已忽略筛选切换）。
final libraryUnmatchedProvider = AsyncNotifierProvider.autoDispose
    .family<LibraryUnmatchedNotifier, LibraryUnmatchedState, int>(
      LibraryUnmatchedNotifier.new,
      retry: kNoAsyncNotifierRetry,
    );

class LibraryUnmatchedNotifier extends AsyncNotifier<LibraryUnmatchedState>
    with
        PagedAsyncNotifierMixin<LibraryUnmatchedState, UnmatchedMediaDto>,
        FilterablePagedAsyncNotifierMixin<
          LibraryUnmatchedState,
          UnmatchedMediaDto,
          String
        > {
  LibraryUnmatchedNotifier(this.libraryId);

  final int libraryId;

  @override
  int get pageSize => 20;

  @override
  Duration get filterDebounceDuration => Duration.zero;

  @override
  String get initialFilter => 'unmatched';

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).mediaLibraryLoadFailedFallback;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreMediaFailed;

  @override
  PagedListState<UnmatchedMediaDto> pagedOf(LibraryUnmatchedState state) =>
      state.paged;

  @override
  LibraryUnmatchedState applyPaged(
    LibraryUnmatchedState state,
    PagedListState<UnmatchedMediaDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  LibraryUnmatchedState applyFilterToState(
    LibraryUnmatchedState state,
    String filter,
  ) => state.copyWith(status: filter);

  @override
  Object? itemKeyOf(UnmatchedMediaDto item) => item.mediaId;

  @override
  Future<PaginatedResponseDto<UnmatchedMediaDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    return ref
        .read(mediaLibraryBrowseApiProvider)
        .getUnmatched(
          libraryId: libraryId,
          status: activeFilter,
          page: page,
          pageSize: pageSize,
        );
  }

  @override
  Future<LibraryUnmatchedState> build() async {
    invalidateOnSessionChange(ref);
    final paged = await loadInitialPage();
    return LibraryUnmatchedState(paged: paged, status: activeFilter);
  }

  Future<void> setStatus(String status) => applyFilterState(status);

  void removeMediaItem(int mediaId) {
    final current = state.value;
    if (current == null) return;
    final nextPaged = current.paged.removeWhere(
      (item) => item.mediaId == mediaId,
    );
    if (!identical(nextPaged, current.paged)) {
      state = AsyncData(current.copyWith(paged: nextPaged));
    }
  }
}
