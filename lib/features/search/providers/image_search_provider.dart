import 'dart:async';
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

enum ImageSearchActorFilterMode {
  none,
  includeSelected,
  excludeSelected;

  String label(AppLocalizations l10n) => switch (this) {
    none => l10n.imageSearchActorFilterNone,
    includeSelected => l10n.imageSearchActorFilterInclude,
    excludeSelected => l10n.imageSearchActorFilterExclude,
  };
}

enum ImageSearchCurrentMovieScope {
  all,
  onlyCurrent,
  excludeCurrent;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.imageSearchMovieScopeAll,
    onlyCurrent => l10n.imageSearchMovieScopeOnlyCurrent,
    excludeCurrent => l10n.imageSearchMovieScopeExcludeCurrent,
  };
}

extension ImageSearchTargetLabel on ImageSearchTarget {
  String label(AppLocalizations l10n) => switch (this) {
    ImageSearchTarget.thumbnail => l10n.imageSearchTargetThumbnail,
    ImageSearchTarget.plot => l10n.imageSearchTargetPlot,
    ImageSearchTarget.cover => l10n.imageSearchTargetCover,
  };
}

class ImageSearchFilterState {
  const ImageSearchFilterState({
    this.searchTarget = ImageSearchTarget.thumbnail,
    this.currentMovieScope = ImageSearchCurrentMovieScope.all,
    this.actorFilterMode = ImageSearchActorFilterMode.none,
    this.selectedActors = const [],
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

  bool get requiresActorSelection =>
      actorFilterMode != ImageSearchActorFilterMode.none;

  ImageSearchFilterState copyWith({
    ImageSearchTarget? searchTarget,
    ImageSearchCurrentMovieScope? currentMovieScope,
    ImageSearchActorFilterMode? actorFilterMode,
    List<ActorListItemDto>? selectedActors,
  }) => ImageSearchFilterState(
    searchTarget: searchTarget ?? this.searchTarget,
    currentMovieScope: currentMovieScope ?? this.currentMovieScope,
    actorFilterMode: actorFilterMode ?? this.actorFilterMode,
    selectedActors: selectedActors ?? this.selectedActors,
  );
}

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
  final _entries = <String, ImageSearchDraft>{};
  final _random = Random();

  String save({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) {
    final ts = DateTime.now().microsecondsSinceEpoch;
    final nonce = _random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    final id = '$ts$nonce';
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

const Object _unset = Object();

@immutable
class ImageSearchState {
  const ImageSearchState({
    this.fileBytes,
    this.fileName,
    this.mimeType,
    this.inputKind = ImageSearchInputKind.image,
    this.textQuery,
    this.sessionId,
    this.nextCursor,
    this.expiresAt,
    this.items = const [],
    this.filterState = const ImageSearchFilterState(),
    this.activeFilter = const ImageSearchFilterState(),
    this.activeCurrentMovieNumber,
    this.subscribedActors = const [],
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
  });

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
    Object? fileBytes = _unset,
    Object? fileName = _unset,
    Object? mimeType = _unset,
    ImageSearchInputKind? inputKind,
    Object? textQuery = _unset,
    Object? sessionId = _unset,
    Object? nextCursor = _unset,
    Object? expiresAt = _unset,
    List<ImageSearchResultItemDto>? items,
    ImageSearchFilterState? filterState,
    ImageSearchFilterState? activeFilter,
    Object? activeCurrentMovieNumber = _unset,
    List<ActorListItemDto>? subscribedActors,
    bool? isSearching,
    bool? isLoadingMore,
    bool? isLoadingSubscribedActors,
    bool? isResolvingActorMovieIds,
    bool? isPreviewExpanded,
    bool? isLoadMoreFailed,
    Object? errorMessage = _unset,
    Object? subscribedActorsErrorMessage = _unset,
    Object? bootstrappedSourceSignature = _unset,
    bool? hasInitialized,
  }) => ImageSearchState(
    fileBytes: identical(fileBytes, _unset)
        ? this.fileBytes
        : fileBytes as Uint8List?,
    fileName: identical(fileName, _unset) ? this.fileName : fileName as String?,
    mimeType: identical(mimeType, _unset) ? this.mimeType : mimeType as String?,
    inputKind: inputKind ?? this.inputKind,
    textQuery: identical(textQuery, _unset)
        ? this.textQuery
        : textQuery as String?,
    sessionId: identical(sessionId, _unset)
        ? this.sessionId
        : sessionId as String?,
    nextCursor: identical(nextCursor, _unset)
        ? this.nextCursor
        : nextCursor as String?,
    expiresAt: identical(expiresAt, _unset)
        ? this.expiresAt
        : expiresAt as DateTime?,
    items: items ?? this.items,
    filterState: filterState ?? this.filterState,
    activeFilter: activeFilter ?? this.activeFilter,
    activeCurrentMovieNumber: identical(activeCurrentMovieNumber, _unset)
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
    errorMessage: identical(errorMessage, _unset)
        ? this.errorMessage
        : errorMessage as String?,
    subscribedActorsErrorMessage:
        identical(subscribedActorsErrorMessage, _unset)
        ? this.subscribedActorsErrorMessage
        : subscribedActorsErrorMessage as String?,
    bootstrappedSourceSignature: identical(bootstrappedSourceSignature, _unset)
        ? this.bootstrappedSourceSignature
        : bootstrappedSourceSignature,
    hasInitialized: hasInitialized ?? this.hasInitialized,
  );
}

/// 按完整路由 location 隔离的图搜状态源。
final imageSearchProvider = NotifierProvider.autoDispose
    .family<ImageSearch, ImageSearchState, String>(ImageSearch.new);

class ImageSearch extends Notifier<ImageSearchState> {
  ImageSearch(this.scopeKey);

  final String scopeKey;

  int _searchVersion = 0;
  int _actorsVersion = 0;

  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  ImageSearchState build() {
    ref.onDispose(() {
      _searchVersion++;
      _actorsVersion++;
    });
    return const ImageSearchState();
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
    if (state.inputKind != inputKind) _resetSourceState(inputKind: inputKind);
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

  void togglePreviewExpanded() {
    state = state.copyWith(isPreviewExpanded: !state.isPreviewExpanded);
  }

  void _resetSourceState({
    required ImageSearchInputKind inputKind,
    Uint8List? fileBytes,
    String? fileName,
    String? mimeType,
    String? textQuery,
    Object? bootstrappedSourceSignature,
  }) {
    _searchVersion++;
    state = state.copyWith(
      fileBytes: fileBytes,
      fileName: fileName,
      mimeType: mimeType,
      inputKind: inputKind,
      textQuery: textQuery,
      sessionId: null,
      nextCursor: null,
      expiresAt: null,
      items: const [],
      isSearching: false,
      isLoadingMore: false,
      isResolvingActorMovieIds: false,
      isLoadMoreFailed: false,
      errorMessage: null,
      bootstrappedSourceSignature: bootstrappedSourceSignature,
    );
  }

  Future<void> ensureSubscribedActorsLoaded() async {
    if (state.isLoadingSubscribedActors || state.subscribedActors.isNotEmpty) {
      return;
    }
    final version = ++_actorsVersion;
    state = state.copyWith(
      isLoadingSubscribedActors: true,
      subscribedActorsErrorMessage: null,
    );

    try {
      final actors = <ActorListItemDto>[];
      var page = 1;
      while (true) {
        final response = await ref
            .read(actorsApiProvider)
            .getActors(
              subscriptionStatus: ActorSubscriptionStatus.subscribed,
              gender: ActorGender.all,
              page: page,
              pageSize: 200,
            );
        if (!_isCurrentActors(version)) return;
        actors.addAll(response.items);
        if (actors.length >= response.total || response.items.isEmpty) break;
        page++;
      }
      state = state.copyWith(subscribedActors: actors);
    } catch (_) {
      if (_isCurrentActors(version)) {
        state = state.copyWith(
          subscribedActorsErrorMessage:
              _l10n.imageSearchSubscribedActorsLoadFailed,
        );
      }
    } finally {
      if (_isCurrentActors(version)) {
        state = state.copyWith(isLoadingSubscribedActors: false);
      }
    }
  }

  Future<void> search({
    ImageSearchFilterState filter = const ImageSearchFilterState(),
    String? currentMovieNumber,
  }) async {
    if (!state.hasSource || state.isSearching) return;

    final version = ++_searchVersion;
    final movieNumber = currentMovieNumber?.trim();
    state = state.copyWith(
      activeFilter: filter,
      activeCurrentMovieNumber: movieNumber == null || movieNumber.isEmpty
          ? null
          : movieNumber,
      isSearching: true,
      isLoadingMore: false,
      isLoadMoreFailed: false,
      errorMessage: null,
    );

    try {
      final resolved = await _resolveMovieFilters(filter, version);
      if (!_isCurrentSearch(version)) return;
      if (resolved == null) {
        state = state.copyWith(
          errorMessage: _l10n.imageSearchNoMoviesForActors,
          items: const [],
          sessionId: null,
          nextCursor: null,
          expiresAt: null,
        );
        return;
      }

      final api = ref.read(imageSearchApiProvider);
      final session = state.inputKind == ImageSearchInputKind.image
          ? await api.createSession(
              fileBytes: state.fileBytes!,
              fileName: state.fileName!,
              mimeType: state.mimeType,
              movieIds: resolved.include,
              excludeMovieIds: resolved.exclude,
              scoreThreshold: filter.scoreThreshold,
              target: filter.searchTarget,
            )
          : await api.createTextSession(
              text: state.textQuery!,
              movieIds: resolved.include,
              excludeMovieIds: resolved.exclude,
              scoreThreshold: filter.scoreThreshold,
              target: filter.searchTarget,
            );
      if (!_isCurrentSearch(version)) return;
      _applySession(session, replaceItems: true);
    } catch (error) {
      if (_isCurrentSearch(version)) {
        state = state.copyWith(
          errorMessage:
              _rebuildRequiredMessage(error) ??
              (state.inputKind == ImageSearchInputKind.image
                  ? _l10n.imageSearchImageSearchFailed
                  : _l10n.imageSearchTextSearchFailed),
          items: const [],
          sessionId: null,
          nextCursor: null,
          expiresAt: null,
        );
      }
    } finally {
      if (_isCurrentSearch(version)) {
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

    final version = _searchVersion;
    final sessionId = current.sessionId!;
    final cursor = current.nextCursor!;
    state = state.copyWith(
      isLoadingMore: true,
      isLoadMoreFailed: false,
      errorMessage: null,
    );

    try {
      final session = await ref
          .read(imageSearchApiProvider)
          .getNextResults(
            sessionId: sessionId,
            cursor: cursor,
            target: current.activeFilter.searchTarget,
          );
      if (!_isCurrentSearch(version) || state.sessionId != sessionId) return;
      _applySession(session, replaceItems: false, requestedCursor: cursor);
    } catch (error) {
      if (_isCurrentSearch(version) && state.sessionId == sessionId) {
        final rebuildMessage = _rebuildRequiredMessage(error);
        state = state.copyWith(
          errorMessage: rebuildMessage ?? _l10n.imageSearchLoadMoreFailed,
          isLoadMoreFailed: rebuildMessage == null,
          nextCursor: rebuildMessage == null ? state.nextCursor : null,
        );
      }
    } finally {
      if (_isCurrentSearch(version) && state.sessionId == sessionId) {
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
    final filtered = session.items.where(_matchesCurrentMovieFilter).toList();
    state = state.copyWith(
      sessionId: session.sessionId,
      nextCursor: nextCursor,
      expiresAt: session.expiresAt,
      items: replaceItems ? filtered : [...state.items, ...filtered],
    );
  }

  String? _rebuildRequiredMessage(Object error) {
    if (error is ApiException &&
        error.error?.code == 'image_search_index_rebuild_required') {
      return _l10n.imageSearchIndexRebuildRequired;
    }
    return null;
  }

  bool _matchesCurrentMovieFilter(ImageSearchResultItemDto item) {
    final currentMovie = state.activeCurrentMovieNumber;
    if (currentMovie == null || currentMovie.isEmpty) return true;
    return switch (state.activeFilter.currentMovieScope) {
      ImageSearchCurrentMovieScope.all => true,
      ImageSearchCurrentMovieScope.onlyCurrent =>
        item.movieNumber == currentMovie,
      ImageSearchCurrentMovieScope.excludeCurrent =>
        item.movieNumber != currentMovie,
    };
  }

  Future<({List<int> include, List<int> exclude})?> _resolveMovieFilters(
    ImageSearchFilterState filter,
    int version,
  ) async {
    if (filter.actorFilterMode == ImageSearchActorFilterMode.none) {
      return (include: const <int>[], exclude: const <int>[]);
    }
    if (filter.selectedActors.isEmpty) return null;

    state = state.copyWith(isResolvingActorMovieIds: true);
    final groups = await Future.wait(
      filter.selectedActors.map(
        (actor) =>
            ref.read(actorsApiProvider).getActorMovieIds(actorId: actor.id),
      ),
    );
    if (!_isCurrentSearch(version)) return null;
    final ids = {for (final g in groups) ...g.where((id) => id > 0)};
    if (ids.isEmpty) return null;

    final sorted = ids.toList()..sort();
    return switch (filter.actorFilterMode) {
      ImageSearchActorFilterMode.none => (
        include: const <int>[],
        exclude: const <int>[],
      ),
      ImageSearchActorFilterMode.includeSelected => (
        include: sorted,
        exclude: const <int>[],
      ),
      ImageSearchActorFilterMode.excludeSelected => (
        include: const <int>[],
        exclude: sorted,
      ),
    };
  }

  bool _isCurrentSearch(int version) =>
      ref.mounted && version == _searchVersion;

  bool _isCurrentActors(int version) =>
      ref.mounted && version == _actorsVersion;
}
