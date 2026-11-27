import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/search/data/catalog_search_stream_stats.dart';

enum CatalogSearchKind { movies, actors }

const MovieFilterState initialCatalogSearchMovieFilter = MovieFilterState(
  collectionType: MovieCollectionTypeFilter.all,
);

/// 搜索页的 family 身份，以完整路由 location 隔离不同查询页的状态与在途流。
@immutable
class CatalogSearchScope {
  const CatalogSearchScope(this.key);

  final String key;

  @override
  bool operator ==(Object other) =>
      other is CatalogSearchScope && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

class CatalogSearchStreamStatus {
  const CatalogSearchStreamStatus({
    required this.message,
    required this.isRunning,
    required this.isFailure,
    this.current,
    this.total,
    this.statsLabel,
  });

  final String message;
  final bool isRunning;
  final bool isFailure;
  final int? current;
  final int? total;

  /// 统计摘要文案；由 provider 按当前语言渲染后写入。
  final String? statsLabel;

  String? get progressLabel {
    if (current == null || total == null) return null;
    return '$current / $total';
  }
}

@immutable
class CatalogSearchState {
  const CatalogSearchState({
    this.query = '',
    this.activeKind = CatalogSearchKind.movies,
    this.isLoading = false,
    this.isOnlineSearchActive = false,
    this.useOnlineSearch = false,
    this.errorMessage,
    this.streamStatus,
    this.movieResults = const <MovieListItemDto>[],
    this.actorResults = const <ActorListItemDto>[],
    this.actorCandidates = const <ActorCandidateDto>[],
    this.importingActorCandidateIds = const <String>{},
    this.movieFilter = initialCatalogSearchMovieFilter,
    this.movieSortField,
    this.movieSortDirection = SortDirection.desc,
    this.updatingMovieNumbers = const <String>{},
    this.updatingActorIds = const <int>{},
    this.hasBootstrapped = false,
    this.sourceErrors = const <MetadataSourceErrorDto>[],
  });

  static const CatalogSearchState initial = CatalogSearchState();

  final String query;
  final CatalogSearchKind activeKind;
  final bool isLoading;
  final bool isOnlineSearchActive;
  final bool useOnlineSearch;
  final String? errorMessage;
  final CatalogSearchStreamStatus? streamStatus;
  final List<MovieListItemDto> movieResults;
  final List<ActorListItemDto> actorResults;
  final List<ActorCandidateDto> actorCandidates;
  final Set<String> importingActorCandidateIds;
  final MovieFilterState movieFilter;
  final MovieSortField? movieSortField;
  final SortDirection movieSortDirection;
  final Set<String> updatingMovieNumbers;
  final Set<int> updatingActorIds;
  final bool hasBootstrapped;
  final List<MetadataSourceErrorDto> sourceErrors;

  static bool hasActiveMovieFilterConditions(MovieFilterState filter) =>
      filter.status != MovieStatusFilter.all ||
      filter.watchStatus != MovieWatchStatusFilter.all ||
      filter.collectionType != MovieCollectionTypeFilter.all ||
      filter.numberSource != MovieNumberSourceFilter.all ||
      filter.years.isNotEmpty ||
      !filter.interaction.isDefault ||
      filter.actorAgeMin != null ||
      filter.actorAgeMax != null ||
      filter.resolution != null ||
      filter.mediaTagIds.isNotEmpty;

  bool get hasActiveMovieFilters => hasActiveMovieFilterConditions(movieFilter);

  String? get movieSortExpression {
    final field = movieSortField;
    return field == null
        ? null
        : '${field.apiValue}:${movieSortDirection.apiValue}';
  }

  bool isMovieSubscriptionUpdating(String movieNumber) =>
      updatingMovieNumbers.contains(movieNumber);

  bool isActorSubscriptionUpdating(int actorId) =>
      updatingActorIds.contains(actorId);

  CatalogSearchState copyWith({
    String? query,
    CatalogSearchKind? activeKind,
    bool? isLoading,
    bool? isOnlineSearchActive,
    bool? useOnlineSearch,
    Object? errorMessage = _sentinel,
    Object? streamStatus = _sentinel,
    List<MovieListItemDto>? movieResults,
    List<ActorListItemDto>? actorResults,
    List<ActorCandidateDto>? actorCandidates,
    Set<String>? importingActorCandidateIds,
    MovieFilterState? movieFilter,
    Object? movieSortField = _sentinel,
    SortDirection? movieSortDirection,
    Set<String>? updatingMovieNumbers,
    Set<int>? updatingActorIds,
    bool? hasBootstrapped,
    List<MetadataSourceErrorDto>? sourceErrors,
  }) {
    return CatalogSearchState(
      query: query ?? this.query,
      activeKind: activeKind ?? this.activeKind,
      isLoading: isLoading ?? this.isLoading,
      isOnlineSearchActive: isOnlineSearchActive ?? this.isOnlineSearchActive,
      useOnlineSearch: useOnlineSearch ?? this.useOnlineSearch,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      streamStatus: identical(streamStatus, _sentinel)
          ? this.streamStatus
          : streamStatus as CatalogSearchStreamStatus?,
      movieResults: List<MovieListItemDto>.unmodifiable(
        movieResults ?? this.movieResults,
      ),
      actorResults: List<ActorListItemDto>.unmodifiable(
        actorResults ?? this.actorResults,
      ),
      actorCandidates: List<ActorCandidateDto>.unmodifiable(
        actorCandidates ?? this.actorCandidates,
      ),
      importingActorCandidateIds: Set<String>.unmodifiable(
        importingActorCandidateIds ?? this.importingActorCandidateIds,
      ),
      movieFilter: movieFilter ?? this.movieFilter,
      movieSortField: identical(movieSortField, _sentinel)
          ? this.movieSortField
          : movieSortField as MovieSortField?,
      movieSortDirection: movieSortDirection ?? this.movieSortDirection,
      updatingMovieNumbers: Set<String>.unmodifiable(
        updatingMovieNumbers ?? this.updatingMovieNumbers,
      ),
      updatingActorIds: Set<int>.unmodifiable(
        updatingActorIds ?? this.updatingActorIds,
      ),
      hasBootstrapped: hasBootstrapped ?? this.hasBootstrapped,
      sourceErrors: List<MetadataSourceErrorDto>.unmodifiable(
        sourceErrors ?? this.sourceErrors,
      ),
    );
  }
}

const Object _sentinel = Object();

/// 按路由隔离的目录搜索状态。
final catalogSearchProvider = NotifierProvider.autoDispose
    .family<CatalogSearch, CatalogSearchState, CatalogSearchScope>(
      CatalogSearch.new,
    );

class CatalogSearch extends Notifier<CatalogSearchState> {
  CatalogSearch(this.scope);

  final CatalogSearchScope scope;

  static const int _localSearchPageSize = 50;

  StreamSubscription<Object?>? _activeSearchSubscription;
  int _requestVersion = 0;
  bool _isDisposed = false;

  @override
  CatalogSearchState build() {
    ref.onDispose(() {
      _isDisposed = true;
      unawaited(_activeSearchSubscription?.cancel());
      _activeSearchSubscription = null;
    });
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      if (next.value case final changes?) {
        applyMovieSubscriptionChanges(changes);
      }
    });
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      if (next.value case final change?) {
        applyActorSubscriptionChange(change);
      }
    });
    ref.listen(statsFeaturesEnabledProvider, (_, enabled) {
      if (enabled) return;
      final filter = state.movieFilter.withoutStatsFeatures();
      final sortField = state.movieSortField == MovieSortField.heat
          ? null
          : state.movieSortField;
      if (filter.matches(state.movieFilter) &&
          sortField == state.movieSortField) {
        return;
      }
      state = state.copyWith(movieFilter: filter, movieSortField: sortField);
      unawaited(_refreshLocalMovies());
    });
    return CatalogSearchState.initial;
  }

  void bootstrap({
    required String initialQuery,
    required bool initialUseOnlineSearch,
  }) {
    if (state.hasBootstrapped) return;
    state = state.copyWith(
      useOnlineSearch: initialUseOnlineSearch,
      hasBootstrapped: true,
    );
    if (initialQuery.trim().isNotEmpty) {
      unawaited(submit(initialQuery, useOnlineSearch: initialUseOnlineSearch));
    }
  }

  void setUseOnlineSearch(bool value) {
    if (state.useOnlineSearch != value) {
      state = state.copyWith(useOnlineSearch: value);
    }
  }

  Future<void> submit(String rawQuery, {required bool useOnlineSearch}) async {
    final trimmed = rawQuery.trim();
    await _cancelActiveSearch();
    if (_isDisposed) return;
    if (trimmed.isEmpty) {
      state = state.copyWith(
        query: '',
        isLoading: false,
        errorMessage: null,
        streamStatus: null,
        sourceErrors: const [],
        actorCandidates: const [],
        importingActorCandidateIds: const {},
        useOnlineSearch: useOnlineSearch,
      );
      return;
    }

    final requestVersion = ++_requestVersion;
    state = state.copyWith(
      query: trimmed,
      isLoading: true,
      isOnlineSearchActive: useOnlineSearch,
      useOnlineSearch: useOnlineSearch,
      errorMessage: null,
      streamStatus: null,
      sourceErrors: const [],
      actorCandidates: const [],
      importingActorCandidateIds: const {},
    );

    try {
      if (useOnlineSearch) {
        await _submitOnlineSearch(
          requestVersion: requestVersion,
          query: trimmed,
        );
      } else {
        await _submitLocalSearch(
          requestVersion: requestVersion,
          query: trimmed,
        );
      }
    } catch (error) {
      if (_isCurrent(requestVersion)) {
        _setSearchError(error);
      }
    }
  }

  Future<void> _submitOnlineSearch({
    required int requestVersion,
    required String query,
  }) async {
    final parsed = await ref
        .read(moviesApiProvider)
        .parseMovieNumber(query: query);
    if (!_isCurrent(requestVersion)) return;

    if (parsed.parsed && (parsed.movieNumber?.isNotEmpty ?? false)) {
      state = state.copyWith(
        activeKind: CatalogSearchKind.movies,
        isOnlineSearchActive: true,
        streamStatus: CatalogSearchStreamStatus(
          message: ref.read(appLocalizationsProvider).sseMovieSearchingExternal,
          isRunning: true,
          isFailure: false,
        ),
      );
      await _consumeMovieOnlineSearch(
        requestVersion: requestVersion,
        movieNumber: parsed.movieNumber!,
      );
      return;
    }

    state = state.copyWith(
      activeKind: CatalogSearchKind.actors,
      isOnlineSearchActive: true,
      streamStatus: null,
      isLoading: true,
    );
    await _loadActorCandidates(requestVersion: requestVersion, query: query);
  }

  Future<void> _submitLocalSearch({
    required int requestVersion,
    required String query,
  }) async {
    final moviePage = await _fetchLocalMovies(query);
    if (!_isCurrent(requestVersion)) return;
    final actorPage = await ref
        .read(actorsApiProvider)
        .getActors(query: query, pageSize: _localSearchPageSize);
    if (!_isCurrent(requestVersion)) return;
    final resolvedKind = moviePage.items.isNotEmpty
        ? CatalogSearchKind.movies
        : (actorPage.items.isNotEmpty
              ? CatalogSearchKind.actors
              : state.activeKind);
    state = state.copyWith(
      activeKind: resolvedKind,
      isOnlineSearchActive: false,
      isLoading: false,
      movieResults: moviePage.items,
      actorResults: actorPage.items,
      actorCandidates: const [],
    );
  }

  Future<void> applyMovieFilter(MovieFilterState filter) async {
    final effective = ref.read(statsFeaturesEnabledProvider)
        ? filter
        : filter.withoutStatsFeatures();
    if (state.movieFilter.matches(effective)) return;
    state = state.copyWith(movieFilter: effective);
    await _refreshLocalMovies();
  }

  Future<void> setMovieSort({
    required MovieSortField? field,
    required SortDirection direction,
  }) async {
    final effectiveField =
        !ref.read(statsFeaturesEnabledProvider) && field == MovieSortField.heat
        ? null
        : field;
    if (state.movieSortField == effectiveField &&
        state.movieSortDirection == direction) {
      return;
    }
    state = state.copyWith(
      movieSortField: effectiveField,
      movieSortDirection: direction,
    );
    await _refreshLocalMovies();
  }

  Future<PaginatedResponseDto<MovieListItemDto>> _fetchLocalMovies(
    String query,
  ) {
    final statsEnabled = ref.read(statsFeaturesEnabledProvider);
    final filter = statsEnabled
        ? state.movieFilter
        : state.movieFilter.withoutStatsFeatures();
    final sort = !statsEnabled && state.movieSortField == MovieSortField.heat
        ? null
        : state.movieSortExpression;
    return ref
        .read(moviesApiProvider)
        .getMovies(
          query: query,
          pageSize: _localSearchPageSize,
          status: filter.status,
          watchStatus: filter.watchStatus,
          collectionType: filter.collectionType,
          numberSource: filter.numberSource,
          sort: sort,
          years: filter.years.toList(growable: false),
          interaction: filter.interaction,
          actorAgeMin: filter.actorAgeMin,
          actorAgeMax: filter.actorAgeMax,
          resolution: filter.resolution?.apiValue,
        );
  }

  Future<void> _refreshLocalMovies() async {
    if (state.isOnlineSearchActive || state.useOnlineSearch) return;
    final query = state.query;
    if (query.isEmpty) return;
    final requestVersion = ++_requestVersion;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final page = await _fetchLocalMovies(query);
      if (!_isCurrent(requestVersion)) return;
      state = state.copyWith(
        isLoading: false,
        movieResults: page.items,
        errorMessage: null,
      );
    } catch (error) {
      if (!_isCurrent(requestVersion)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: ref.read(appLocalizationsProvider).errorSearchFailed,
        ),
      );
    }
  }

  void setActiveKind(CatalogSearchKind kind) {
    if (state.activeKind != kind) {
      state = state.copyWith(activeKind: kind);
    }
  }

  Future<MovieSubscriptionToggleResult> toggleMovieSubscription(
    String movieNumber,
  ) async {
    final movie = state.movieResults
        .where((item) => item.movieNumber == movieNumber)
        .firstOrNull;
    if (movie == null || state.isMovieSubscriptionUpdating(movieNumber)) {
      return const MovieSubscriptionToggleResult.ignored();
    }
    _setMovieSubscriptionUpdating(movieNumber, true);
    final subscribe = !movie.isSubscribed;
    try {
      final api = ref.read(moviesApiProvider);
      if (subscribe) {
        await api.subscribeMovie(movieNumber: movieNumber);
      } else {
        await api.unsubscribeMovie(movieNumber: movieNumber);
      }
      if (_isDisposed) {
        return const MovieSubscriptionToggleResult.ignored();
      }
      applyMovieSubscriptionChange(
        movieNumber: movieNumber,
        isSubscribed: subscribe,
      );
      ref
          .read(movieSubscriptionEventsProvider.notifier)
          .reportChange(movieNumber: movieNumber, isSubscribed: subscribe);
      return subscribe
          ? const MovieSubscriptionToggleResult.subscribed()
          : const MovieSubscriptionToggleResult.unsubscribed();
    } catch (error) {
      if (isMovieSubscriptionBlockedByMedia(error)) {
        return const MovieSubscriptionToggleResult.blockedByMedia();
      }
      final l10n = ref.read(appLocalizationsProvider);
      return MovieSubscriptionToggleResult.failed(
        message: ref.apiErrorMessage(
          error,
          fallback: subscribe
              ? l10n.searchSubscribeMovieFailed
              : l10n.errorUnsubscribeMovieFailed,
        ),
      );
    } finally {
      if (!_isDisposed) {
        _setMovieSubscriptionUpdating(movieNumber, false);
      }
    }
  }

  Future<ActorSubscriptionToggleResult> toggleActorSubscription(
    int actorId,
  ) async {
    final actor = state.actorResults
        .where((item) => item.id == actorId)
        .firstOrNull;
    if (actor == null || state.isActorSubscriptionUpdating(actorId)) {
      return const ActorSubscriptionToggleResult.ignored();
    }
    _setActorSubscriptionUpdating(actorId, true);
    final subscribe = !actor.isSubscribed;
    try {
      final api = ref.read(actorsApiProvider);
      if (subscribe) {
        await api.subscribeActor(actorId: actorId);
      } else {
        await api.unsubscribeActor(actorId: actorId);
      }
      if (_isDisposed) {
        return const ActorSubscriptionToggleResult.ignored();
      }
      final items = state.actorResults
          .map(
            (item) => item.id == actorId
                ? item.copyWith(isSubscribed: subscribe)
                : item,
          )
          .toList(growable: false);
      state = state.copyWith(actorResults: items);
      ref
          .read(actorSubscriptionEventsProvider.notifier)
          .reportChange(actorId: actorId, isSubscribed: subscribe);
      return subscribe
          ? const ActorSubscriptionToggleResult.subscribed()
          : const ActorSubscriptionToggleResult.unsubscribed();
    } catch (error) {
      final l10n = ref.read(appLocalizationsProvider);
      return ActorSubscriptionToggleResult.failed(
        message: ref.apiErrorMessage(
          error,
          fallback: subscribe
              ? l10n.searchSubscribeActorFailed
              : l10n.searchUnsubscribeActorFailed,
        ),
      );
    } finally {
      if (!_isDisposed) {
        _setActorSubscriptionUpdating(actorId, false);
      }
    }
  }

  void applyActorSubscriptionChange(ActorSubscriptionChange change) {
    if (_isDisposed) return;
    final index = state.actorResults.indexWhere(
      (actor) => actor.id == change.actorId,
    );
    if (index < 0 ||
        state.actorResults[index].isSubscribed == change.isSubscribed) {
      return;
    }
    final items = List.of(state.actorResults);
    items[index] = items[index].copyWith(isSubscribed: change.isSubscribed);
    state = state.copyWith(actorResults: items);
  }

  void applyMovieSubscriptionChanges(List<MovieSubscriptionChange> changes) {
    if (changes.isEmpty || _isDisposed) return;
    for (final change in changes) {
      applyMovieSubscriptionChange(
        movieNumber: change.movieNumber,
        isSubscribed: change.isSubscribed,
      );
    }
  }

  void applyMovieSubscriptionChange({
    required String movieNumber,
    required bool isSubscribed,
    bool removeIfUnsubscribed = false,
  }) {
    if (_isDisposed) return;
    final index = state.movieResults.indexWhere(
      (movie) => movie.movieNumber == movieNumber,
    );
    if (index < 0) return;
    if (!isSubscribed && removeIfUnsubscribed) {
      final items = List.of(state.movieResults)..removeAt(index);
      state = state.copyWith(movieResults: items);
      return;
    }
    if (state.movieResults[index].isSubscribed == isSubscribed) return;
    final items = List.of(state.movieResults);
    items[index] = items[index].copyWith(isSubscribed: isSubscribed);
    state = state.copyWith(movieResults: items);
  }

  Future<void> _consumeMovieOnlineSearch({
    required int requestVersion,
    required String movieNumber,
  }) async {
    final completer = Completer<void>();
    final subscription = ref
        .read(moviesApiProvider)
        .searchOnlineMoviesStream(movieNumber: movieNumber)
        .listen(
          (update) {
            if (_isCurrent(requestVersion)) {
              _applyMovieSearchStreamUpdate(update);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (_isCurrent(requestVersion)) {
              _setSearchError(error, clearCandidates: false);
            }
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (_isCurrent(requestVersion)) {
              state = state.copyWith(isLoading: false);
            }
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: false,
        );
    _activeSearchSubscription = subscription;
    await completer.future;
    if (identical(_activeSearchSubscription, subscription)) {
      _activeSearchSubscription = null;
    }
  }

  Future<void> _loadActorCandidates({
    required int requestVersion,
    required String query,
  }) async {
    try {
      final candidates = await ref
          .read(actorsApiProvider)
          .searchActorCandidates(query: query);
      if (!_isCurrent(requestVersion)) return;
      state = state.copyWith(
        isLoading: false,
        movieResults: const [],
        actorResults: const [],
        actorCandidates: candidates,
        errorMessage: null,
      );
    } catch (error) {
      if (_isCurrent(requestVersion)) {
        _setSearchError(error);
      }
    }
  }

  Future<ActorDetailDto?> importActorCandidate(String candidateId) async {
    if (state.importingActorCandidateIds.contains(candidateId)) return null;
    state = state.copyWith(
      importingActorCandidateIds: {
        ...state.importingActorCandidateIds,
        candidateId,
      },
    );
    try {
      final actor = await ref
          .read(actorsApiProvider)
          .importActorCandidate(candidateId: candidateId);
      if (!_isDisposed) {
        final done = Set<String>.of(state.importingActorCandidateIds)
          ..remove(candidateId);
        state = state.copyWith(
          importingActorCandidateIds: done,
          actorCandidates: state.actorCandidates
              .map(
                (candidate) => candidate.candidateId == candidateId
                    ? candidate.copyWith(existingActorId: actor.summary.id)
                    : candidate,
              )
              .toList(growable: false),
        );
      }
      return actor;
    } catch (_) {
      if (!_isDisposed) {
        final done = Set<String>.of(state.importingActorCandidateIds)
          ..remove(candidateId);
        state = state.copyWith(importingActorCandidateIds: done);
      }
      rethrow;
    }
  }

  void _applyMovieSearchStreamUpdate(MovieSearchStreamUpdate update) {
    state = state.copyWith(
      streamStatus: CatalogSearchStreamStatus(
        message: update.message,
        isRunning: !update.isComplete,
        isFailure:
            update.isComplete &&
            update.success == false &&
            update.reason != 'movie_not_found',
        current: update.current,
        total: update.total,
        statsLabel: _statsLabelOf(update.stats),
      ),
      movieResults: update.isComplete ? update.results : null,
      actorResults: update.isComplete ? const [] : null,
      actorCandidates: update.isComplete ? const [] : null,
      errorMessage: update.isComplete ? null : state.errorMessage,
      sourceErrors: update.sourceErrors.isNotEmpty
          ? update.sourceErrors
          : state.sourceErrors,
    );
  }

  void _setSearchError(Object error, {bool clearCandidates = true}) {
    state = state.copyWith(
      movieResults: const [],
      actorResults: const [],
      actorCandidates: clearCandidates ? const [] : null,
      errorMessage: ref.apiErrorMessage(
        error,
        fallback: ref.read(appLocalizationsProvider).errorSearchFailed,
      ),
      isLoading: false,
    );
  }

  Future<void> _cancelActiveSearch() async {
    final subscription = _activeSearchSubscription;
    _activeSearchSubscription = null;
    await subscription?.cancel();
  }

  bool _isCurrent(int requestVersion) =>
      !_isDisposed && requestVersion == _requestVersion;

  String? _statsLabelOf(CatalogSearchStreamStats? stats) {
    if (stats == null) return null;
    return ref
        .read(appLocalizationsProvider)
        .searchStatsLabel(
          stats.total,
          stats.createdCount,
          stats.alreadyExistsCount,
          stats.failedCount,
        );
  }

  void _setMovieSubscriptionUpdating(String movieNumber, bool updating) {
    final next = Set<String>.of(state.updatingMovieNumbers);
    final changed = updating ? next.add(movieNumber) : next.remove(movieNumber);
    if (changed) {
      state = state.copyWith(updatingMovieNumbers: next);
    }
  }

  void _setActorSubscriptionUpdating(int actorId, bool updating) {
    final next = Set<int>.of(state.updatingActorIds);
    final changed = updating ? next.add(actorId) : next.remove(actorId);
    if (changed) {
      state = state.copyWith(updatingActorIds: next);
    }
  }
}
