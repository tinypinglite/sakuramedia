import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart'
    as actor_subscription
    show toggleActorSubscription;
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

enum CatalogSearchKind { movies, actors }

const initialCatalogSearchMovieFilter = MovieFilterState(
  collectionType: MovieCollectionTypeFilter.all,
);

const Object _unset = Object();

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
  final String? statsLabel;

  String? get progressLabel =>
      current != null && total != null ? '$current / $total' : null;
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
    this.movieResults = const [],
    this.actorResults = const [],
    this.actorCandidates = const [],
    this.importingActorCandidateIds = const {},
    this.movieFilter = initialCatalogSearchMovieFilter,
    this.movieSortField,
    this.movieSortDirection = SortDirection.desc,
    this.updatingMovieNumbers = const {},
    this.updatingActorIds = const {},
    this.hasBootstrapped = false,
    this.sourceErrors = const [],
    this.movieTotal = 0,
    this.moviePage = 0,
    this.isLoadingMoreMovies = false,
    this.movieLoadMoreError,
    this.actorTotal = 0,
    this.actorPage = 0,
    this.isLoadingMoreActors = false,
    this.actorLoadMoreError,
  });

  static const initial = CatalogSearchState();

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
  final int movieTotal;
  final int moviePage;
  final bool isLoadingMoreMovies;
  final String? movieLoadMoreError;
  final int actorTotal;
  final int actorPage;
  final bool isLoadingMoreActors;
  final String? actorLoadMoreError;

  bool get hasMoreMovies =>
      !isOnlineSearchActive &&
      !useOnlineSearch &&
      movieResults.length < movieTotal;

  bool get hasMoreActors =>
      !isOnlineSearchActive &&
      !useOnlineSearch &&
      actorResults.length < actorTotal;

  static bool hasActiveMovieFilterConditions(MovieFilterState filter) =>
      filter.status != MovieStatusFilter.all ||
      filter.watchStatus != MovieWatchStatusFilter.all ||
      filter.subtitleStatus != MovieSubtitleStatusFilter.all ||
      filter.collectionType != MovieCollectionTypeFilter.all ||
      filter.numberSource != MovieNumberSourceFilter.all ||
      filter.years.isNotEmpty ||
      !filter.interaction.isDefault ||
      filter.actorAgeMin != null ||
      filter.actorAgeMax != null ||
      filter.resolution != null ||
      filter.mediaTagIds.isNotEmpty;

  bool get hasActiveMovieFilters => hasActiveMovieFilterConditions(movieFilter);

  String? get movieSortExpression => movieSortField == null
      ? null
      : '${movieSortField!.apiValue}:${movieSortDirection.apiValue}';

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
    Object? errorMessage = _unset,
    Object? streamStatus = _unset,
    List<MovieListItemDto>? movieResults,
    List<ActorListItemDto>? actorResults,
    List<ActorCandidateDto>? actorCandidates,
    Set<String>? importingActorCandidateIds,
    MovieFilterState? movieFilter,
    Object? movieSortField = _unset,
    SortDirection? movieSortDirection,
    Set<String>? updatingMovieNumbers,
    Set<int>? updatingActorIds,
    bool? hasBootstrapped,
    List<MetadataSourceErrorDto>? sourceErrors,
    int? movieTotal,
    int? moviePage,
    bool? isLoadingMoreMovies,
    Object? movieLoadMoreError = _unset,
    int? actorTotal,
    int? actorPage,
    bool? isLoadingMoreActors,
    Object? actorLoadMoreError = _unset,
  }) => CatalogSearchState(
    query: query ?? this.query,
    activeKind: activeKind ?? this.activeKind,
    isLoading: isLoading ?? this.isLoading,
    isOnlineSearchActive: isOnlineSearchActive ?? this.isOnlineSearchActive,
    useOnlineSearch: useOnlineSearch ?? this.useOnlineSearch,
    errorMessage: identical(errorMessage, _unset)
        ? this.errorMessage
        : errorMessage as String?,
    streamStatus: identical(streamStatus, _unset)
        ? this.streamStatus
        : streamStatus as CatalogSearchStreamStatus?,
    movieResults: movieResults ?? this.movieResults,
    actorResults: actorResults ?? this.actorResults,
    actorCandidates: actorCandidates ?? this.actorCandidates,
    importingActorCandidateIds:
        importingActorCandidateIds ?? this.importingActorCandidateIds,
    movieFilter: movieFilter ?? this.movieFilter,
    movieSortField: identical(movieSortField, _unset)
        ? this.movieSortField
        : movieSortField as MovieSortField?,
    movieSortDirection: movieSortDirection ?? this.movieSortDirection,
    updatingMovieNumbers: updatingMovieNumbers ?? this.updatingMovieNumbers,
    updatingActorIds: updatingActorIds ?? this.updatingActorIds,
    hasBootstrapped: hasBootstrapped ?? this.hasBootstrapped,
    sourceErrors: sourceErrors ?? this.sourceErrors,
    movieTotal: movieTotal ?? this.movieTotal,
    moviePage: moviePage ?? this.moviePage,
    isLoadingMoreMovies: isLoadingMoreMovies ?? this.isLoadingMoreMovies,
    movieLoadMoreError: identical(movieLoadMoreError, _unset)
        ? this.movieLoadMoreError
        : movieLoadMoreError as String?,
    actorTotal: actorTotal ?? this.actorTotal,
    actorPage: actorPage ?? this.actorPage,
    isLoadingMoreActors: isLoadingMoreActors ?? this.isLoadingMoreActors,
    actorLoadMoreError: identical(actorLoadMoreError, _unset)
        ? this.actorLoadMoreError
        : actorLoadMoreError as String?,
  );
}

/// 按路由 location 隔离的目录搜索状态。
final catalogSearchProvider = NotifierProvider.autoDispose
    .family<CatalogSearch, CatalogSearchState, String>(CatalogSearch.new);

class CatalogSearch extends Notifier<CatalogSearchState> {
  CatalogSearch(this.scopeKey);

  final String scopeKey;

  static const _localSearchPageSize = 24;

  StreamSubscription<Object?>? _activeSearchSubscription;
  int _requestVersion = 0;

  MoviesApi get _moviesApi => ref.read(moviesApiProvider);
  ActorsApi get _actorsApi => ref.read(actorsApiProvider);
  AppLocalizations get _l10n => ref.read(appLocalizationsProvider);

  @override
  CatalogSearchState build() {
    ref.onDispose(() {
      _activeSearchSubscription?.cancel();
      _activeSearchSubscription = null;
    });
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      if (next.value case final changes?) {
        applyMovieSubscriptionChanges(changes);
      }
    });
    ref.listen(movieBlacklistEventsProvider, (_, next) {
      if (next.value case final changes?) {
        applyMovieBlacklistChanges(changes);
      }
    });
    ref.listen(movieWatchStateEventsProvider, (_, next) {
      if (next.value case final change?) {
        applyMovieWatchStateChange(change);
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
      _refreshLocalMovies();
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
      submit(initialQuery, useOnlineSearch: initialUseOnlineSearch);
    }
  }

  void setUseOnlineSearch(bool value) {
    if (state.useOnlineSearch != value) {
      state = state.copyWith(useOnlineSearch: value);
    }
  }

  void setActiveKind(CatalogSearchKind kind) {
    if (state.activeKind != kind) {
      state = state.copyWith(activeKind: kind);
    }
  }

  Future<void> submit(String rawQuery, {required bool useOnlineSearch}) async {
    final trimmed = rawQuery.trim();
    await _cancelActiveSearch();
    if (!ref.mounted) return;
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
        movieTotal: 0,
        moviePage: 0,
        isLoadingMoreMovies: false,
        movieLoadMoreError: null,
        actorTotal: 0,
        actorPage: 0,
        isLoadingMoreActors: false,
        actorLoadMoreError: null,
      );
      return;
    }

    final version = ++_requestVersion;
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
      movieTotal: 0,
      moviePage: 0,
      isLoadingMoreMovies: false,
      movieLoadMoreError: null,
      actorTotal: 0,
      actorPage: 0,
      isLoadingMoreActors: false,
      actorLoadMoreError: null,
    );

    try {
      if (useOnlineSearch) {
        await _submitOnlineSearch(version, trimmed);
      } else {
        await _submitLocalSearch(version, trimmed);
      }
    } catch (error) {
      if (_isCurrent(version)) _setSearchError(error);
    }
  }

  Future<void> _submitOnlineSearch(int version, String query) async {
    final parsed = await _moviesApi.parseMovieNumber(query: query);
    if (!_isCurrent(version)) return;

    if (parsed.parsed && (parsed.movieNumber?.isNotEmpty ?? false)) {
      state = state.copyWith(
        activeKind: CatalogSearchKind.movies,
        isOnlineSearchActive: true,
        streamStatus: CatalogSearchStreamStatus(
          message: _l10n.sseMovieSearchingExternal,
          isRunning: true,
          isFailure: false,
        ),
      );
      await _consumeMovieOnlineSearch(version, parsed.movieNumber!);
      return;
    }

    state = state.copyWith(
      activeKind: CatalogSearchKind.actors,
      isOnlineSearchActive: true,
      streamStatus: null,
      isLoading: true,
    );
    final candidates = await _actorsApi.searchActorCandidates(query: query);
    if (!_isCurrent(version)) return;
    state = state.copyWith(
      isLoading: false,
      movieResults: const [],
      actorResults: const [],
      actorCandidates: candidates,
      errorMessage: null,
    );
  }

  Future<void> _submitLocalSearch(int version, String query) async {
    final moviePage = await _fetchLocalMovies(query, page: 1);
    if (!_isCurrent(version)) return;
    final actorPage = await _actorsApi.getActors(
      query: query,
      page: 1,
      pageSize: _localSearchPageSize,
    );
    if (!_isCurrent(version)) return;
    if (moviePage.items.isEmpty &&
        actorPage.items.isEmpty &&
        !state.hasActiveMovieFilters &&
        await _isLocalMovieCatalogEmpty(version)) {
      if (!_isCurrent(version)) return;
      state = state.copyWith(useOnlineSearch: true, isOnlineSearchActive: true);
      await _submitOnlineSearch(version, query);
      return;
    }
    final resolvedKind = moviePage.items.isNotEmpty
        ? CatalogSearchKind.movies
        : actorPage.items.isNotEmpty
        ? CatalogSearchKind.actors
        : state.activeKind;
    state = state.copyWith(
      activeKind: resolvedKind,
      isOnlineSearchActive: false,
      isLoading: false,
      movieResults: moviePage.items,
      movieTotal: moviePage.total,
      moviePage: moviePage.items.isEmpty ? 0 : 1,
      isLoadingMoreMovies: false,
      movieLoadMoreError: null,
      actorResults: actorPage.items,
      actorTotal: actorPage.total,
      actorPage: actorPage.items.isEmpty ? 0 : 1,
      isLoadingMoreActors: false,
      actorLoadMoreError: null,
      actorCandidates: const [],
    );
  }

  Future<bool> _isLocalMovieCatalogEmpty(int version) async {
    try {
      final status = await ref.read(statusApiProvider).getStatus();
      if (!_isCurrent(version)) return false;
      return status.movies.total == 0;
    } catch (_) {
      // 探测空库失败时退回常规本地空态，不因辅助请求阻断搜索。
      return false;
    }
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
    String query, {
    int page = 1,
  }) {
    final statsEnabled = ref.read(statsFeaturesEnabledProvider);
    final filter = statsEnabled
        ? state.movieFilter
        : state.movieFilter.withoutStatsFeatures();
    final sort = !statsEnabled && state.movieSortField == MovieSortField.heat
        ? null
        : state.movieSortExpression;
    return _moviesApi.getMovies(
      query: query,
      page: page,
      pageSize: _localSearchPageSize,
      status: filter.status,
      watchStatus: filter.watchStatus,
      subtitleStatus: filter.subtitleStatus,
      collectionType: filter.collectionType,
      numberSource: filter.numberSource,
      sort: sort,
      years: filter.years.toList(),
      interaction: filter.interaction,
      actorAgeMin: filter.actorAgeMin,
      actorAgeMax: filter.actorAgeMax,
      resolution: filter.resolution?.apiValue,
      includeBlacklisted: true,
    );
  }

  Future<void> _refreshLocalMovies() async {
    if (state.isOnlineSearchActive ||
        state.useOnlineSearch ||
        state.query.isEmpty) {
      return;
    }
    final version = ++_requestVersion;
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      isLoadingMoreMovies: false,
      movieLoadMoreError: null,
    );
    try {
      final page = await _fetchLocalMovies(state.query, page: 1);
      if (!_isCurrent(version)) return;
      state = state.copyWith(
        isLoading: false,
        movieResults: page.items,
        movieTotal: page.total,
        moviePage: page.items.isEmpty ? 0 : 1,
        isLoadingMoreMovies: false,
        movieLoadMoreError: null,
        errorMessage: null,
      );
    } catch (error) {
      if (!_isCurrent(version)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorSearchFailed,
        ),
      );
    }
  }

  Future<void> loadMoreMovies() async {
    if (state.isOnlineSearchActive ||
        state.useOnlineSearch ||
        state.query.isEmpty ||
        state.isLoading ||
        state.isLoadingMoreMovies ||
        !state.hasMoreMovies) {
      return;
    }
    final version = _requestVersion;
    final nextPage = state.moviePage + 1;
    state = state.copyWith(
      isLoadingMoreMovies: true,
      movieLoadMoreError: null,
    );
    try {
      final page = await _fetchLocalMovies(state.query, page: nextPage);
      if (!_isCurrent(version)) return;
      final seen = <String>{for (final item in state.movieResults) item.movieNumber};
      final merged = <MovieListItemDto>[
        ...state.movieResults,
        for (final item in page.items)
          if (seen.add(item.movieNumber)) item,
      ];
      state = state.copyWith(
        movieResults: merged,
        movieTotal: page.items.isEmpty ? merged.length : page.total,
        moviePage: page.items.isEmpty ? state.moviePage : nextPage,
        isLoadingMoreMovies: false,
        movieLoadMoreError: null,
      );
    } catch (error) {
      if (!_isCurrent(version)) return;
      state = state.copyWith(
        isLoadingMoreMovies: false,
        movieLoadMoreError: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorSearchFailed,
        ),
      );
    }
  }

  Future<void> loadMoreActors() async {
    if (state.isOnlineSearchActive ||
        state.useOnlineSearch ||
        state.query.isEmpty ||
        state.isLoading ||
        state.isLoadingMoreActors ||
        !state.hasMoreActors) {
      return;
    }
    final version = _requestVersion;
    final nextPage = state.actorPage + 1;
    state = state.copyWith(
      isLoadingMoreActors: true,
      actorLoadMoreError: null,
    );
    try {
      final page = await _actorsApi.getActors(
        query: state.query,
        page: nextPage,
        pageSize: _localSearchPageSize,
      );
      if (!_isCurrent(version)) return;
      final seen = <int>{for (final item in state.actorResults) item.id};
      final merged = <ActorListItemDto>[
        ...state.actorResults,
        for (final item in page.items)
          if (seen.add(item.id)) item,
      ];
      state = state.copyWith(
        actorResults: merged,
        actorTotal: page.items.isEmpty ? merged.length : page.total,
        actorPage: page.items.isEmpty ? state.actorPage : nextPage,
        isLoadingMoreActors: false,
        actorLoadMoreError: null,
      );
    } catch (error) {
      if (!_isCurrent(version)) return;
      state = state.copyWith(
        isLoadingMoreActors: false,
        actorLoadMoreError: ref.apiErrorMessage(
          error,
          fallback: _l10n.errorSearchFailed,
        ),
      );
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
    state = state.copyWith(
      updatingMovieNumbers: {...state.updatingMovieNumbers, movieNumber},
    );
    try {
      final result = await toggleMovieSubscriptionRequest(
        ref,
        movieNumber: movieNumber,
        isSubscribed: movie.isSubscribed,
        subscribeFailureMessage: _l10n.searchSubscribeMovieFailed,
      );
      if (!ref.mounted) return const MovieSubscriptionToggleResult.ignored();
      if (result.status == MovieSubscriptionToggleStatus.subscribed ||
          result.status == MovieSubscriptionToggleStatus.unsubscribed) {
        final subscribe =
            result.status == MovieSubscriptionToggleStatus.subscribed;
        applyMovieSubscriptionChange(
          movieNumber: movieNumber,
          isSubscribed: subscribe,
        );
        ref
            .read(movieSubscriptionEventsProvider.notifier)
            .reportChange(movieNumber: movieNumber, isSubscribed: subscribe);
      }
      return result;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(
          updatingMovieNumbers: {...state.updatingMovieNumbers}
            ..remove(movieNumber),
        );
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
    state = state.copyWith(
      updatingActorIds: {...state.updatingActorIds, actorId},
    );
    try {
      final result = await actor_subscription.toggleActorSubscription(
        actorId: actorId,
        isSubscribed: actor.isSubscribed,
        subscribeActor: _actorsApi.subscribeActor,
        unsubscribeActor: _actorsApi.unsubscribeActor,
        l10n: _l10n,
        subscribeFailureMessage: _l10n.searchSubscribeActorFailed,
        unsubscribeFailureMessage: _l10n.searchUnsubscribeActorFailed,
      );
      if (!ref.mounted) return const ActorSubscriptionToggleResult.ignored();
      if (result.status == ActorSubscriptionToggleStatus.subscribed ||
          result.status == ActorSubscriptionToggleStatus.unsubscribed) {
        final subscribe =
            result.status == ActorSubscriptionToggleStatus.subscribed;
        state = state.copyWith(
          actorResults: [
            for (final item in state.actorResults)
              item.id == actorId
                  ? item.copyWith(isSubscribed: subscribe)
                  : item,
          ],
        );
        ref
            .read(actorSubscriptionEventsProvider.notifier)
            .reportChange(actorId: actorId, isSubscribed: subscribe);
      }
      return result;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(
          updatingActorIds: {...state.updatingActorIds}..remove(actorId),
        );
      }
    }
  }

  void applyActorSubscriptionChange(ActorSubscriptionChange change) {
    if (!ref.mounted) return;
    final index = state.actorResults.indexWhere((a) => a.id == change.actorId);
    if (index < 0 ||
        state.actorResults[index].isSubscribed == change.isSubscribed) {
      return;
    }
    final items = List.of(state.actorResults);
    items[index] = items[index].copyWith(isSubscribed: change.isSubscribed);
    state = state.copyWith(actorResults: items);
  }

  void applyMovieSubscriptionChanges(List<MovieSubscriptionChange> changes) {
    if (changes.isEmpty || !ref.mounted) return;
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
    if (!ref.mounted) return;
    final index = state.movieResults.indexWhere(
      (m) => m.movieNumber == movieNumber,
    );
    if (index < 0) return;
    if (!isSubscribed && removeIfUnsubscribed) {
      state = state.copyWith(
        movieResults: List.of(state.movieResults)..removeAt(index),
      );
      return;
    }
    final current = state.movieResults[index];
    final next = current.copyWithSubscriptionStatus(isSubscribed);
    if (current.isSubscribed == next.isSubscribed &&
        current.isBlacklisted == next.isBlacklisted) {
      return;
    }
    final items = List.of(state.movieResults);
    items[index] = next;
    state = state.copyWith(movieResults: items);
  }

  void applyMovieBlacklistChanges(List<MovieBlacklistChange> changes) {
    if (changes.isEmpty || !ref.mounted) return;
    for (final change in changes) {
      applyMovieBlacklistChange(
        movieNumber: change.movieNumber,
        isBlacklisted: change.isBlacklisted,
      );
    }
  }

  void applyMovieBlacklistChange({
    required String movieNumber,
    required bool isBlacklisted,
  }) {
    if (!ref.mounted) return;
    final index = state.movieResults.indexWhere(
      (m) => m.movieNumber == movieNumber,
    );
    if (index < 0 || state.movieResults[index].isBlacklisted == isBlacklisted) {
      return;
    }
    final items = List.of(state.movieResults);
    items[index] = items[index].copyWith(isBlacklisted: isBlacklisted);
    state = state.copyWith(movieResults: items);
  }

  void applyMovieWatchStateChange(MovieWatchStateChange change) {
    if (!ref.mounted) return;
    final index = state.movieResults.indexWhere(
      (m) => m.movieNumber == change.movieNumber,
    );
    if (index < 0) return;
    final current = state.movieResults[index];
    final currentWatched = current.watchProgress?.finished ?? false;
    if (currentWatched == change.isWatched) return;
    final items = List.of(state.movieResults);
    if (change.isWatched) {
      final previous = current.watchProgress;
      items[index] = current.copyWith(
        watchProgress: MovieWatchProgressDto(
          mediaId: previous?.mediaId ?? 0,
          positionSeconds: previous?.durationSeconds ?? 0,
          durationSeconds: previous?.durationSeconds ?? 0,
          lastWatchedAt: DateTime.now(),
          finished: true,
        ),
      );
    } else {
      items[index] = current.copyWith(clearWatchProgress: true);
    }
    state = state.copyWith(movieResults: items);
  }

  Future<void> _consumeMovieOnlineSearch(
    int version,
    String movieNumber,
  ) async {
    final completer = Completer<void>();
    final subscription = _moviesApi
        .searchOnlineMoviesStream(movieNumber: movieNumber)
        .listen(
          (update) {
            if (_isCurrent(version)) _applyMovieSearchStreamUpdate(update);
          },
          onError: (Object error, StackTrace _) {
            if (_isCurrent(version)) {
              _setSearchError(error, clearCandidates: false);
            }
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (_isCurrent(version)) state = state.copyWith(isLoading: false);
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

  Future<ActorDetailDto?> importActorCandidate(String candidateId) async {
    if (state.importingActorCandidateIds.contains(candidateId)) return null;
    state = state.copyWith(
      importingActorCandidateIds: {
        ...state.importingActorCandidateIds,
        candidateId,
      },
    );
    try {
      final actor = await _actorsApi.importActorCandidate(
        candidateId: candidateId,
      );
      if (ref.mounted) {
        state = state.copyWith(
          actorCandidates: [
            for (final candidate in state.actorCandidates)
              candidate.candidateId == candidateId
                  ? candidate.copyWith(existingActorId: actor.summary.id)
                  : candidate,
          ],
        );
      }
      return actor;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(
          importingActorCandidateIds: {...state.importingActorCandidateIds}
            ..remove(candidateId),
        );
      }
    }
  }

  void _applyMovieSearchStreamUpdate(MovieSearchStreamUpdate update) {
    final stats = update.stats;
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
        statsLabel: stats == null
            ? null
            : _l10n.searchStatsLabel(
                stats.total,
                stats.createdCount,
                stats.alreadyExistsCount,
                stats.failedCount,
              ),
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
      movieTotal: 0,
      moviePage: 0,
      isLoadingMoreMovies: false,
      movieLoadMoreError: null,
      actorResults: const [],
      actorTotal: 0,
      actorPage: 0,
      isLoadingMoreActors: false,
      actorLoadMoreError: null,
      actorCandidates: clearCandidates ? const [] : null,
      errorMessage: ref.apiErrorMessage(
        error,
        fallback: _l10n.errorSearchFailed,
      ),
      isLoading: false,
    );
  }

  Future<void> _cancelActiveSearch() async {
    final subscription = _activeSearchSubscription;
    _activeSearchSubscription = null;
    await subscription?.cancel();
  }

  bool _isCurrent(int version) => ref.mounted && version == _requestVersion;
}
