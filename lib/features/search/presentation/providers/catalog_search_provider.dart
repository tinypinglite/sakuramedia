import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_detail_dto.dart';
import 'package:sakuramedia/features/actors/presentation/actor_subscription_toggle_result.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_subscription_events_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/movie_search_stream_update.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/presentation/movie_subscription_toggle_result.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/features/search/data/catalog_search_stream_stats.dart';
import 'package:sakuramedia/features/search/presentation/catalog_search_stream_status.dart';
import 'package:sakuramedia/features/search/presentation/providers/catalog_search_scope.dart';
import 'package:sakuramedia/features/search/presentation/providers/catalog_search_state.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';

/// 一次性目录搜索的按路由缓存状态。
///
/// 这里刻意不把 SSE 搜索套入通用事件流：每个 provider 实例只拥有一条可取消的
/// 搜索流，并以版本号丢弃旧查询的迟到回包，逐项复刻原控制器的竞态语义。
final catalogSearchProvider = NotifierProvider.autoDispose
    .family<CatalogSearch, CatalogSearchState, CatalogSearchScope>(
      CatalogSearch.new,
    );

class CatalogSearch extends Notifier<CatalogSearchState> {
  CatalogSearch(this.scope);

  final CatalogSearchScope scope;

  /// 本地关键词搜索一次性拉取的条数；结果不走分页，超出部分用户需收窄关键词。
  static const int _localSearchPageSize = 50;

  KeepAliveLink? _cacheLink;
  StreamSubscription<Object?>? _activeSearchSubscription;
  int _requestVersion = 0;
  bool _isDisposed = false;

  KeepAliveLink? get cacheLink => _cacheLink;

  @override
  CatalogSearchState build() {
    _cacheLink ??= ref.keepAlive();
    ref.onDispose(() {
      _isDisposed = true;
      unawaited(_activeSearchSubscription?.cancel());
      _activeSearchSubscription = null;
    });
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null) {
        applyMovieSubscriptionChanges(changes);
      }
    });
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) {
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
    if (state.hasBootstrapped) {
      return;
    }
    state = state.copyWith(
      useOnlineSearch: initialUseOnlineSearch,
      hasBootstrapped: true,
    );
    if (initialQuery.trim().isNotEmpty) {
      unawaited(submit(initialQuery, useOnlineSearch: initialUseOnlineSearch));
    }
  }

  void setUseOnlineSearch(bool value) {
    if (state.useOnlineSearch == value) {
      return;
    }
    state = state.copyWith(useOnlineSearch: value);
  }

  Future<void> submit(String rawQuery, {required bool useOnlineSearch}) async {
    final trimmed = rawQuery.trim();
    await _cancelActiveSearch();
    if (_isDisposed) {
      return;
    }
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
      if (!_isCurrent(requestVersion)) {
        return;
      }
      state = state.copyWith(
        movieResults: const [],
        actorResults: const [],
        actorCandidates: const [],
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: ref.read(appLocalizationsProvider).errorSearchFailed,
        ),
        isLoading: false,
      );
    }
  }

  /// 联网搜索：沿用番号解析决定走影片还是女优，始终携带外部数据源副作用。
  /// 加载态由 SSE 的完成回调关闭。
  Future<void> _submitOnlineSearch({
    required int requestVersion,
    required String query,
  }) async {
    final parsed = await ref
        .read(moviesApiProvider)
        .parseMovieNumber(query: query);
    if (!_isCurrent(requestVersion)) {
      return;
    }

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

  /// 本地关键词搜索：影片与女优依次查询，按命中结果决定默认展示的页签。
  Future<void> _submitLocalSearch({
    required int requestVersion,
    required String query,
  }) async {
    final moviePage = await _fetchLocalMovies(query);
    if (!_isCurrent(requestVersion)) {
      return;
    }
    final actorPage = await ref
        .read(actorsApiProvider)
        .getActors(query: query, pageSize: _localSearchPageSize);
    if (!_isCurrent(requestVersion)) {
      return;
    }
    final CatalogSearchKind resolvedKind;
    if (moviePage.items.isNotEmpty) {
      resolvedKind = CatalogSearchKind.movies;
    } else if (actorPage.items.isNotEmpty) {
      resolvedKind = CatalogSearchKind.actors;
    } else {
      resolvedKind = state.activeKind;
    }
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
    if (state.movieFilter.matches(effective)) {
      return;
    }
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
    if (state.isOnlineSearchActive || state.useOnlineSearch) {
      return;
    }
    final query = state.query;
    if (query.isEmpty) {
      return;
    }
    final requestVersion = ++_requestVersion;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final page = await _fetchLocalMovies(query);
      if (!_isCurrent(requestVersion)) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        movieResults: page.items,
        errorMessage: null,
      );
    } catch (error) {
      if (!_isCurrent(requestVersion)) {
        return;
      }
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
    if (state.activeKind == kind) {
      return;
    }
    state = state.copyWith(activeKind: kind);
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
      _patchMovieSubscription(movieNumber, subscribe);
      _reportMovieSubscriptionChange(
        MovieSubscriptionChange(
          movieNumber: movieNumber,
          isSubscribed: subscribe,
        ),
      );
      return subscribe
          ? const MovieSubscriptionToggleResult.subscribed()
          : const MovieSubscriptionToggleResult.unsubscribed();
    } catch (error) {
      if (isMovieSubscriptionBlockedByMedia(error)) {
        return const MovieSubscriptionToggleResult.blockedByMedia();
      }
      return MovieSubscriptionToggleResult.failed(
        message: ref.apiErrorMessage(
          error,
          fallback: subscribe
              ? ref.read(appLocalizationsProvider).searchSubscribeMovieFailed
              : ref.read(appLocalizationsProvider).errorUnsubscribeMovieFailed,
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
      _reportActorSubscriptionChange(
        ActorSubscriptionChange(actorId: actorId, isSubscribed: subscribe),
      );
      return subscribe
          ? const ActorSubscriptionToggleResult.subscribed()
          : const ActorSubscriptionToggleResult.unsubscribed();
    } catch (error) {
      return ActorSubscriptionToggleResult.failed(
        message: ref.apiErrorMessage(
          error,
          fallback: subscribe
              ? ref.read(appLocalizationsProvider).searchSubscribeActorFailed
              : ref.read(appLocalizationsProvider).searchUnsubscribeActorFailed,
        ),
      );
    } finally {
      if (!_isDisposed) {
        _setActorSubscriptionUpdating(actorId, false);
      }
    }
  }

  void applyActorSubscriptionChange(ActorSubscriptionChange change) {
    if (_isDisposed) {
      return;
    }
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
    if (changes.isEmpty || _isDisposed) {
      return;
    }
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
    if (_isDisposed) {
      return;
    }
    final index = state.movieResults.indexWhere(
      (movie) => movie.movieNumber == movieNumber,
    );
    if (index < 0) {
      return;
    }
    if (!isSubscribed && removeIfUnsubscribed) {
      final items = List.of(state.movieResults)..removeAt(index);
      state = state.copyWith(movieResults: items);
      return;
    }
    if (state.movieResults[index].isSubscribed == isSubscribed) {
      return;
    }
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
              state = state.copyWith(
                movieResults: const [],
                actorResults: const [],
                errorMessage: ref.apiErrorMessage(
                  error,
                  fallback: ref
                      .read(appLocalizationsProvider)
                      .errorSearchFailed,
                ),
                isLoading: false,
              );
            }
            if (!completer.isCompleted) {
              completer.complete();
            }
          },
          onDone: () {
            if (_isCurrent(requestVersion)) {
              state = state.copyWith(isLoading: false);
            }
            if (!completer.isCompleted) {
              completer.complete();
            }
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
      if (!_isCurrent(requestVersion)) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        movieResults: const [],
        actorResults: const [],
        actorCandidates: candidates,
        errorMessage: null,
      );
    } catch (error) {
      if (!_isCurrent(requestVersion)) {
        return;
      }
      state = state.copyWith(
        movieResults: const [],
        actorResults: const [],
        actorCandidates: const [],
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: ref.read(appLocalizationsProvider).errorSearchFailed,
        ),
        isLoading: false,
      );
    }
  }

  Future<ActorDetailDto?> importActorCandidate(String candidateId) async {
    if (state.importingActorCandidateIds.contains(candidateId)) {
      return null;
    }
    final importing = Set<String>.of(state.importingActorCandidateIds)
      ..add(candidateId);
    state = state.copyWith(importingActorCandidateIds: importing);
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
            !_isNotFoundReason(update.reason),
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

  Future<void> _cancelActiveSearch() async {
    final subscription = _activeSearchSubscription;
    _activeSearchSubscription = null;
    await subscription?.cancel();
  }

  bool _isCurrent(int requestVersion) =>
      !_isDisposed && requestVersion == _requestVersion;

  bool _isNotFoundReason(String? reason) => reason == 'movie_not_found';

  /// 把检索统计渲染成当前语言的摘要文案；无统计时返回 null。
  String? _statsLabelOf(CatalogSearchStreamStats? stats) {
    final value = stats;
    if (value == null) {
      return null;
    }
    return ref
        .read(appLocalizationsProvider)
        .searchStatsLabel(
          value.total,
          value.createdCount,
          value.alreadyExistsCount,
          value.failedCount,
        );
  }

  void _patchMovieSubscription(String movieNumber, bool isSubscribed) {
    applyMovieSubscriptionChanges(<MovieSubscriptionChange>[
      MovieSubscriptionChange(
        movieNumber: movieNumber,
        isSubscribed: isSubscribed,
      ),
    ]);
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

  void _reportActorSubscriptionChange(ActorSubscriptionChange change) {
    if (_isDisposed) {
      return;
    }
    ref
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(
          actorId: change.actorId,
          isSubscribed: change.isSubscribed,
        );
  }

  void _reportMovieSubscriptionChange(MovieSubscriptionChange change) {
    if (_isDisposed) {
      return;
    }
    ref
        .read(movieSubscriptionEventsProvider.notifier)
        .reportChange(
          movieNumber: change.movieNumber,
          isSubscribed: change.isSubscribed,
        );
  }
}
