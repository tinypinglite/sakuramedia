import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/features/search/data/image_search_dto.dart'
    show ImageSearchTarget;

enum ImageSearchInputKind { image, text }

enum ImageSearchActorFilterMode { none, includeSelected, excludeSelected }

enum ImageSearchCurrentMovieScope { all, onlyCurrent, excludeCurrent }

extension ImageSearchActorFilterModeLabel on ImageSearchActorFilterMode {
  String label(AppLocalizations l10n) => switch (this) {
    ImageSearchActorFilterMode.none => l10n.imageSearchActorFilterNone,
    ImageSearchActorFilterMode.includeSelected =>
      l10n.imageSearchActorFilterInclude,
    ImageSearchActorFilterMode.excludeSelected =>
      l10n.imageSearchActorFilterExclude,
  };
}

extension ImageSearchCurrentMovieScopeLabel on ImageSearchCurrentMovieScope {
  String label(AppLocalizations l10n) => switch (this) {
    ImageSearchCurrentMovieScope.all => l10n.imageSearchMovieScopeAll,
    ImageSearchCurrentMovieScope.onlyCurrent =>
      l10n.imageSearchMovieScopeOnlyCurrent,
    ImageSearchCurrentMovieScope.excludeCurrent =>
      l10n.imageSearchMovieScopeExcludeCurrent,
  };
}

extension ImageSearchTargetLabel on ImageSearchTarget {
  String label(AppLocalizations l10n) => switch (this) {
    ImageSearchTarget.thumbnail => l10n.imageSearchTargetThumbnail,
    ImageSearchTarget.plot => l10n.imageSearchTargetPlot,
  };
}

class ImageSearchFilterState {
  const ImageSearchFilterState({
    this.searchTarget = ImageSearchTarget.thumbnail,
    this.currentMovieScope = ImageSearchCurrentMovieScope.all,
    this.actorFilterMode = ImageSearchActorFilterMode.none,
    this.selectedActors = const <ActorListItemDto>[],
    this.scoreThreshold,
  });

  final ImageSearchTarget searchTarget;
  final ImageSearchCurrentMovieScope currentMovieScope;
  final ImageSearchActorFilterMode actorFilterMode;
  final List<ActorListItemDto> selectedActors;
  final double? scoreThreshold;

  bool get isDefault =>
      searchTarget == ImageSearchTarget.thumbnail &&
      currentMovieScope == ImageSearchCurrentMovieScope.all &&
      actorFilterMode == ImageSearchActorFilterMode.none &&
      scoreThreshold == null;

  int get selectedActorCount => selectedActors.length;

  bool get requiresActorSelection =>
      actorFilterMode != ImageSearchActorFilterMode.none;

  ImageSearchFilterState copyWith({
    ImageSearchTarget? searchTarget,
    ImageSearchCurrentMovieScope? currentMovieScope,
    ImageSearchActorFilterMode? actorFilterMode,
    List<ActorListItemDto>? selectedActors,
  }) {
    return ImageSearchFilterState(
      searchTarget: searchTarget ?? this.searchTarget,
      currentMovieScope: currentMovieScope ?? this.currentMovieScope,
      actorFilterMode: actorFilterMode ?? this.actorFilterMode,
      selectedActors: selectedActors ?? this.selectedActors,
    );
  }
}

/// 图搜草稿仓 [ImageSearchDraftStore] 的 Riverpod 入口；测试用 `overrideWithValue` 替换。
final imageSearchDraftStoreProvider = Provider<ImageSearchDraftStore>(
  (ref) => ImageSearchDraftStore(),
);

@immutable
class ImageSearchDraft {
  const ImageSearchDraft({
    required this.id,
    required this.fileName,
    required this.bytes,
    this.mimeType,
  });

  final String id;
  final String fileName;
  final Uint8List bytes;
  final String? mimeType;
}

class ImageSearchDraftStore {
  ImageSearchDraftStore({this.maxEntries = 16});

  final int maxEntries;
  final LinkedHashMap<String, ImageSearchDraft> _entries =
      LinkedHashMap<String, ImageSearchDraft>();
  final Random _random = Random();

  String save({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) {
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final nonce = _random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    final id = '$timestamp$nonce';
    _entries[id] = ImageSearchDraft(
      id: id,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    return id;
  }

  ImageSearchDraft? get(String? id) {
    if (id == null || id.isEmpty) return null;
    final draft = _entries.remove(id);
    if (draft == null) return null;
    _entries[id] = draft;
    return draft;
  }

  void clear() => _entries.clear();
}

/// 以完整路由 location 区分图搜页面实例。
@immutable
class ImageSearchScope {
  const ImageSearchScope(this.key);

  final String key;

  @override
  bool operator ==(Object other) =>
      other is ImageSearchScope && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

const Object _unsetImageSearchValue = Object();

/// 图搜页面可跨导航保留的不可变业务状态。
@immutable
class ImageSearchState {
  ImageSearchState({
    this.fileBytes,
    this.fileName,
    this.mimeType,
    this.inputKind = ImageSearchInputKind.image,
    this.textQuery,
    this.sessionId,
    this.nextCursor,
    this.expiresAt,
    List<ImageSearchResultItemDto> items = const <ImageSearchResultItemDto>[],
    this.filterState = const ImageSearchFilterState(),
    this.activeFilter = const ImageSearchFilterState(),
    this.activeCurrentMovieNumber,
    List<ActorListItemDto> subscribedActors = const <ActorListItemDto>[],
    this.isSearching = false,
    this.isLoadingMore = false,
    this.isLoadingSubscribedActors = false,
    this.isResolvingActorMovieIds = false,
    this.isPreviewExpanded = false,
    this.isLoadMoreFailed = false,
    this.errorMessage,
    this.subscribedActorsErrorMessage,
    this.bootstrappedSourceSignature,
    this.hasInitialized = false,
  }) : items = List<ImageSearchResultItemDto>.unmodifiable(items),
       subscribedActors = List<ActorListItemDto>.unmodifiable(subscribedActors);

  final Uint8List? fileBytes;
  final String? fileName;
  final String? mimeType;
  final ImageSearchInputKind inputKind;
  final String? textQuery;
  final String? sessionId;
  final String? nextCursor;
  final DateTime? expiresAt;
  final List<ImageSearchResultItemDto> items;
  final ImageSearchFilterState filterState;
  final ImageSearchFilterState activeFilter;
  final String? activeCurrentMovieNumber;
  final List<ActorListItemDto> subscribedActors;
  final bool isSearching;
  final bool isLoadingMore;
  final bool isLoadingSubscribedActors;
  final bool isResolvingActorMovieIds;
  final bool isPreviewExpanded;
  final bool isLoadMoreFailed;
  final String? errorMessage;
  final String? subscribedActorsErrorMessage;
  final Object? bootstrappedSourceSignature;
  final bool hasInitialized;

  bool get hasMore => nextCursor != null;

  bool get hasSource => switch (inputKind) {
    ImageSearchInputKind.image =>
      fileBytes != null &&
          fileBytes!.isNotEmpty &&
          (fileName?.isNotEmpty ?? false),
    ImageSearchInputKind.text =>
      textQuery != null && textQuery!.trim().isNotEmpty,
  };

  ImageSearchState copyWith({
    Object? fileBytes = _unsetImageSearchValue,
    Object? fileName = _unsetImageSearchValue,
    Object? mimeType = _unsetImageSearchValue,
    ImageSearchInputKind? inputKind,
    Object? textQuery = _unsetImageSearchValue,
    Object? sessionId = _unsetImageSearchValue,
    Object? nextCursor = _unsetImageSearchValue,
    Object? expiresAt = _unsetImageSearchValue,
    List<ImageSearchResultItemDto>? items,
    ImageSearchFilterState? filterState,
    ImageSearchFilterState? activeFilter,
    Object? activeCurrentMovieNumber = _unsetImageSearchValue,
    List<ActorListItemDto>? subscribedActors,
    bool? isSearching,
    bool? isLoadingMore,
    bool? isLoadingSubscribedActors,
    bool? isResolvingActorMovieIds,
    bool? isPreviewExpanded,
    bool? isLoadMoreFailed,
    Object? errorMessage = _unsetImageSearchValue,
    Object? subscribedActorsErrorMessage = _unsetImageSearchValue,
    Object? bootstrappedSourceSignature = _unsetImageSearchValue,
    bool? hasInitialized,
  }) {
    return ImageSearchState(
      fileBytes: identical(fileBytes, _unsetImageSearchValue)
          ? this.fileBytes
          : fileBytes as Uint8List?,
      fileName: identical(fileName, _unsetImageSearchValue)
          ? this.fileName
          : fileName as String?,
      mimeType: identical(mimeType, _unsetImageSearchValue)
          ? this.mimeType
          : mimeType as String?,
      inputKind: inputKind ?? this.inputKind,
      textQuery: identical(textQuery, _unsetImageSearchValue)
          ? this.textQuery
          : textQuery as String?,
      sessionId: identical(sessionId, _unsetImageSearchValue)
          ? this.sessionId
          : sessionId as String?,
      nextCursor: identical(nextCursor, _unsetImageSearchValue)
          ? this.nextCursor
          : nextCursor as String?,
      expiresAt: identical(expiresAt, _unsetImageSearchValue)
          ? this.expiresAt
          : expiresAt as DateTime?,
      items: items ?? this.items,
      filterState: filterState ?? this.filterState,
      activeFilter: activeFilter ?? this.activeFilter,
      activeCurrentMovieNumber:
          identical(activeCurrentMovieNumber, _unsetImageSearchValue)
          ? this.activeCurrentMovieNumber
          : activeCurrentMovieNumber as String?,
      subscribedActors: subscribedActors ?? this.subscribedActors,
      isSearching: isSearching ?? this.isSearching,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingSubscribedActors:
          isLoadingSubscribedActors ?? this.isLoadingSubscribedActors,
      isResolvingActorMovieIds:
          isResolvingActorMovieIds ?? this.isResolvingActorMovieIds,
      isPreviewExpanded: isPreviewExpanded ?? this.isPreviewExpanded,
      isLoadMoreFailed: isLoadMoreFailed ?? this.isLoadMoreFailed,
      errorMessage: identical(errorMessage, _unsetImageSearchValue)
          ? this.errorMessage
          : errorMessage as String?,
      subscribedActorsErrorMessage:
          identical(subscribedActorsErrorMessage, _unsetImageSearchValue)
          ? this.subscribedActorsErrorMessage
          : subscribedActorsErrorMessage as String?,
      bootstrappedSourceSignature:
          identical(bootstrappedSourceSignature, _unsetImageSearchValue)
          ? this.bootstrappedSourceSignature
          : bootstrappedSourceSignature,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}

/// 按完整路由 location 隔离的图搜状态源。
final imageSearchProvider = NotifierProvider.autoDispose
    .family<ImageSearch, ImageSearchState, ImageSearchScope>(ImageSearch.new);

class ImageSearch extends Notifier<ImageSearchState> {
  ImageSearch(this.scope);

  final ImageSearchScope scope;

  int _searchVersion = 0;
  int _actorsVersion = 0;
  bool _isDisposed = false;

  @override
  ImageSearchState build() {
    ref.onDispose(() {
      _isDisposed = true;
      _searchVersion += 1;
      _actorsVersion += 1;
    });
    return ImageSearchState();
  }

  void initialize(
    ImageSearchCurrentMovieScope initialCurrentMovieScope, {
    ImageSearchInputKind initialInputKind = ImageSearchInputKind.image,
  }) {
    if (state.hasInitialized) return;
    state = state.copyWith(
      filterState: state.filterState.copyWith(
        currentMovieScope: initialCurrentMovieScope,
      ),
      inputKind: initialInputKind,
      hasInitialized: true,
    );
  }

  void selectInputKind(ImageSearchInputKind inputKind) {
    if (state.inputKind == inputKind) return;
    _resetSourceState(inputKind: inputKind);
  }

  void updateFilter(ImageSearchFilterState filter) {
    state = state.copyWith(filterState: filter);
  }

  void setSource({
    required Uint8List fileBytes,
    required String fileName,
    String? mimeType,
    Object? bootstrappedSourceSignature,
  }) {
    _resetSourceState(
      inputKind: ImageSearchInputKind.image,
      fileBytes: fileBytes,
      fileName: fileName,
      mimeType: mimeType,
      bootstrappedSourceSignature: bootstrappedSourceSignature,
    );
  }

  void setTextSource(String text) {
    _resetSourceState(
      inputKind: ImageSearchInputKind.text,
      textQuery: text.trim(),
    );
  }

  void _resetSourceState({
    required ImageSearchInputKind inputKind,
    Uint8List? fileBytes,
    String? fileName,
    String? mimeType,
    String? textQuery,
    Object? bootstrappedSourceSignature,
  }) {
    _searchVersion += 1;
    state = state.copyWith(
      fileBytes: fileBytes,
      fileName: fileName,
      mimeType: mimeType,
      inputKind: inputKind,
      textQuery: textQuery,
      sessionId: null,
      nextCursor: null,
      expiresAt: null,
      items: const <ImageSearchResultItemDto>[],
      isSearching: false,
      isLoadingMore: false,
      isResolvingActorMovieIds: false,
      isLoadMoreFailed: false,
      errorMessage: null,
      bootstrappedSourceSignature: bootstrappedSourceSignature,
    );
  }

  void togglePreviewExpanded() {
    state = state.copyWith(isPreviewExpanded: !state.isPreviewExpanded);
  }

  Future<void> ensureSubscribedActorsLoaded() async {
    if (state.isLoadingSubscribedActors || state.subscribedActors.isNotEmpty) {
      return;
    }
    final requestVersion = ++_actorsVersion;
    state = state.copyWith(
      isLoadingSubscribedActors: true,
      subscribedActorsErrorMessage: null,
    );

    try {
      final actors = <ActorListItemDto>[];
      var page = 1;
      const pageSize = 200;
      while (true) {
        final response = await ref
            .read(actorsApiProvider)
            .getActors(
              subscriptionStatus: ActorSubscriptionStatus.subscribed,
              gender: ActorGender.all,
              page: page,
              pageSize: pageSize,
            );
        if (!_isCurrentActorsRequest(requestVersion)) return;
        actors.addAll(response.items);
        if (actors.length >= response.total || response.items.isEmpty) break;
        page += 1;
      }
      state = state.copyWith(subscribedActors: actors);
    } catch (_) {
      if (_isCurrentActorsRequest(requestVersion)) {
        state = state.copyWith(
          subscribedActorsErrorMessage: ref
              .read(appLocalizationsProvider)
              .imageSearchSubscribedActorsLoadFailed,
        );
      }
    } finally {
      if (_isCurrentActorsRequest(requestVersion)) {
        state = state.copyWith(isLoadingSubscribedActors: false);
      }
    }
  }

  Future<void> search({
    ImageSearchFilterState filter = const ImageSearchFilterState(),
    String? currentMovieNumber,
  }) async {
    if (!state.hasSource || state.isSearching) return;

    final requestVersion = ++_searchVersion;
    final normalizedMovieNumber = currentMovieNumber?.trim();
    state = state.copyWith(
      activeFilter: filter,
      activeCurrentMovieNumber:
          normalizedMovieNumber == null || normalizedMovieNumber.isEmpty
          ? null
          : normalizedMovieNumber,
      isSearching: true,
      isLoadingMore: false,
      isLoadMoreFailed: false,
      errorMessage: null,
    );

    try {
      final resolved = await _resolveMovieFilters(filter, requestVersion);
      if (!_isCurrentSearch(requestVersion)) return;
      if (resolved == null) {
        state = state.copyWith(
          errorMessage: ref
              .read(appLocalizationsProvider)
              .imageSearchNoMoviesForActors,
          items: const <ImageSearchResultItemDto>[],
          sessionId: null,
          nextCursor: null,
          expiresAt: null,
        );
        return;
      }

      final source = state;
      final api = ref.read(imageSearchApiProvider);
      final session = source.inputKind == ImageSearchInputKind.image
          ? await api.createSession(
              fileBytes: source.fileBytes!,
              fileName: source.fileName!,
              mimeType: source.mimeType,
              movieIds: resolved.includeMovieIds,
              excludeMovieIds: resolved.excludeMovieIds,
              scoreThreshold: filter.scoreThreshold,
              target: filter.searchTarget,
            )
          : await api.createTextSession(
              text: source.textQuery!,
              movieIds: resolved.includeMovieIds,
              excludeMovieIds: resolved.excludeMovieIds,
              scoreThreshold: filter.scoreThreshold,
              target: filter.searchTarget,
            );
      if (!_isCurrentSearch(requestVersion)) return;
      _applySession(session, replaceItems: true);
    } catch (error) {
      if (_isCurrentSearch(requestVersion)) {
        final l10n = ref.read(appLocalizationsProvider);
        state = state.copyWith(
          errorMessage:
              _rebuildRequiredMessage(error, l10n) ??
              (state.inputKind == ImageSearchInputKind.image
                  ? l10n.imageSearchImageSearchFailed
                  : l10n.imageSearchTextSearchFailed),
          items: const <ImageSearchResultItemDto>[],
          sessionId: null,
          nextCursor: null,
          expiresAt: null,
        );
      }
    } finally {
      if (_isCurrentSearch(requestVersion)) {
        state = state.copyWith(
          isSearching: false,
          isResolvingActorMovieIds: false,
        );
      }
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (current.isLoadingMore ||
        current.isSearching ||
        current.sessionId == null ||
        !current.hasMore) {
      return;
    }

    final requestVersion = _searchVersion;
    final requestedSessionId = current.sessionId!;
    final requestedCursor = current.nextCursor!;
    state = state.copyWith(
      isLoadingMore: true,
      isLoadMoreFailed: false,
      errorMessage: null,
    );

    try {
      final session = await ref
          .read(imageSearchApiProvider)
          .getNextResults(
            sessionId: requestedSessionId,
            cursor: requestedCursor,
            target: current.activeFilter.searchTarget,
          );
      if (!_isCurrentSearch(requestVersion) ||
          state.sessionId != requestedSessionId) {
        return;
      }
      _applySession(
        session,
        replaceItems: false,
        requestedCursor: requestedCursor,
      );
    } catch (error) {
      if (_isCurrentSearch(requestVersion) &&
          state.sessionId == requestedSessionId) {
        final l10n = ref.read(appLocalizationsProvider);
        final rebuildMessage = _rebuildRequiredMessage(error, l10n);
        state = state.copyWith(
          errorMessage: rebuildMessage ?? l10n.imageSearchLoadMoreFailed,
          isLoadMoreFailed: rebuildMessage == null,
          nextCursor: rebuildMessage == null ? state.nextCursor : null,
        );
      }
    } finally {
      if (_isCurrentSearch(requestVersion) &&
          state.sessionId == requestedSessionId) {
        state = state.copyWith(isLoadingMore: false);
      }
    }
  }

  void _applySession(
    ImageSearchSessionDto session, {
    required bool replaceItems,
    String? requestedCursor,
  }) {
    final nextCursor = session.nextCursor == requestedCursor
        ? null
        : session.nextCursor;
    final filteredItems = session.items
        .where(_matchesCurrentMovieFilter)
        .toList(growable: false);
    state = state.copyWith(
      sessionId: session.sessionId,
      nextCursor: nextCursor,
      expiresAt: session.expiresAt,
      items: replaceItems
          ? filteredItems
          : <ImageSearchResultItemDto>[...state.items, ...filteredItems],
    );
  }

  String? _rebuildRequiredMessage(Object error, AppLocalizations l10n) {
    if (error is ApiException &&
        error.error?.code == 'image_search_index_rebuild_required') {
      return l10n.imageSearchIndexRebuildRequired;
    }
    return null;
  }

  bool _matchesCurrentMovieFilter(ImageSearchResultItemDto item) {
    final currentMovieNumber = state.activeCurrentMovieNumber;
    if (currentMovieNumber == null || currentMovieNumber.isEmpty) return true;
    return switch (state.activeFilter.currentMovieScope) {
      ImageSearchCurrentMovieScope.all => true,
      ImageSearchCurrentMovieScope.onlyCurrent =>
        item.movieNumber == currentMovieNumber,
      ImageSearchCurrentMovieScope.excludeCurrent =>
        item.movieNumber != currentMovieNumber,
    };
  }

  Future<_ResolvedMovieFilters?> _resolveMovieFilters(
    ImageSearchFilterState filter,
    int requestVersion,
  ) async {
    if (filter.actorFilterMode == ImageSearchActorFilterMode.none) {
      return const _ResolvedMovieFilters();
    }
    if (filter.selectedActors.isEmpty) return null;

    state = state.copyWith(isResolvingActorMovieIds: true);
    final movieIdGroups = await Future.wait(
      filter.selectedActors.map(
        (actor) =>
            ref.read(actorsApiProvider).getActorMovieIds(actorId: actor.id),
      ),
    );
    if (!_isCurrentSearch(requestVersion)) return null;
    final deduped = <int>{
      for (final ids in movieIdGroups) ...ids.where((id) => id > 0),
    };
    if (deduped.isEmpty) return null;

    final values = deduped.toList()..sort();
    return switch (filter.actorFilterMode) {
      ImageSearchActorFilterMode.none => const _ResolvedMovieFilters(),
      ImageSearchActorFilterMode.includeSelected => _ResolvedMovieFilters(
        includeMovieIds: values,
      ),
      ImageSearchActorFilterMode.excludeSelected => _ResolvedMovieFilters(
        excludeMovieIds: values,
      ),
    };
  }

  bool _isCurrentSearch(int requestVersion) =>
      !_isDisposed && requestVersion == _searchVersion;

  bool _isCurrentActorsRequest(int requestVersion) =>
      !_isDisposed && requestVersion == _actorsVersion;
}

class _ResolvedMovieFilters {
  const _ResolvedMovieFilters({
    this.includeMovieIds = const <int>[],
    this.excludeMovieIds = const <int>[],
  });

  final List<int> includeMovieIds;
  final List<int> excludeMovieIds;
}
