import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_subscription_mutation_mixin.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/optimistic_patch_mixin.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';

/// 榜单页的 family 身份，隔离桌面与移动各自的筛选、分页状态。
@immutable
class RankingSummaryScope {
  const RankingSummaryScope._(this._key);

  const RankingSummaryScope.desktop() : this._('desktop:rankings:list');
  const RankingSummaryScope.mobile() : this._('mobile:rankings:list');

  final String _key;

  @override
  bool operator ==(Object other) =>
      other is RankingSummaryScope && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

const Object _sentinel = Object();

@immutable
class RankingFilterState {
  const RankingFilterState({
    this.isLoading = true,
    this.errorMessage,
    this.sources = const <RankingSourceDto>[],
    this.boards = const <RankingBoardDto>[],
    this.selectedSource,
    this.selectedBoard,
    this.selectedPeriod,
    this.selectedSortField,
    this.selectedSortDirection = SortDirection.desc,
    this.interaction = MovieInteractionFilter.initial,
  });

  static const RankingFilterState initial = RankingFilterState();

  final bool isLoading;
  final String? errorMessage;
  final List<RankingSourceDto> sources;
  final List<RankingBoardDto> boards;
  final RankingSourceDto? selectedSource;
  final RankingBoardDto? selectedBoard;
  final String? selectedPeriod;
  final RankingSortField? selectedSortField;
  final SortDirection selectedSortDirection;
  final MovieInteractionFilter interaction;

  bool get hasNoSources =>
      sources.isEmpty && !isLoading && errorMessage == null;

  String? get sortExpression {
    final field = selectedSortField;
    return field == null
        ? null
        : '${field.apiValue}:${selectedSortDirection.apiValue}';
  }

  RankingFilterState withoutStatsFeatures() {
    final nextSortField = selectedSortField == RankingSortField.heat
        ? null
        : selectedSortField;
    if (nextSortField == selectedSortField && interaction.isDefault) {
      return this;
    }
    return copyWith(
      selectedSortField: nextSortField,
      interaction: MovieInteractionFilter.initial,
    );
  }

  RankingFilterState copyWith({
    bool? isLoading,
    Object? errorMessage = _sentinel,
    List<RankingSourceDto>? sources,
    List<RankingBoardDto>? boards,
    Object? selectedSource = _sentinel,
    Object? selectedBoard = _sentinel,
    Object? selectedPeriod = _sentinel,
    Object? selectedSortField = _sentinel,
    SortDirection? selectedSortDirection,
    MovieInteractionFilter? interaction,
  }) {
    return RankingFilterState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      sources: List<RankingSourceDto>.unmodifiable(sources ?? this.sources),
      boards: List<RankingBoardDto>.unmodifiable(boards ?? this.boards),
      selectedSource: identical(selectedSource, _sentinel)
          ? this.selectedSource
          : selectedSource as RankingSourceDto?,
      selectedBoard: identical(selectedBoard, _sentinel)
          ? this.selectedBoard
          : selectedBoard as RankingBoardDto?,
      selectedPeriod: identical(selectedPeriod, _sentinel)
          ? this.selectedPeriod
          : selectedPeriod as String?,
      selectedSortField: identical(selectedSortField, _sentinel)
          ? this.selectedSortField
          : selectedSortField as RankingSortField?,
      selectedSortDirection:
          selectedSortDirection ?? this.selectedSortDirection,
      interaction: interaction ?? this.interaction,
    );
  }
}

@immutable
class RankingSummaryState
    implements
        SubscriptionMovieListState<
          RankingSummaryState,
          RankedMovieListItemDto
        > {
  const RankingSummaryState({
    required this.paged,
    required this.filters,
    this.initialErrorMessage,
    this.subscriptionUpdatingMovieNumbers = const <String>{},
  });

  @override
  final PagedListState<RankedMovieListItemDto> paged;
  final RankingFilterState filters;
  final String? initialErrorMessage;
  @override
  final Set<String> subscriptionUpdatingMovieNumbers;

  RankingSummaryState copyWith({
    PagedListState<RankedMovieListItemDto>? paged,
    RankingFilterState? filters,
    Object? initialErrorMessage = _sentinel,
    Set<String>? subscriptionUpdatingMovieNumbers,
  }) {
    return RankingSummaryState(
      paged: paged ?? this.paged,
      filters: filters ?? this.filters,
      initialErrorMessage: identical(initialErrorMessage, _sentinel)
          ? this.initialErrorMessage
          : initialErrorMessage as String?,
      subscriptionUpdatingMovieNumbers: Set<String>.unmodifiable(
        subscriptionUpdatingMovieNumbers ??
            this.subscriptionUpdatingMovieNumbers,
      ),
    );
  }

  @override
  RankingSummaryState applySubscriptionMutation({
    PagedListState<RankedMovieListItemDto>? paged,
    Set<String>? subscriptionUpdatingMovieNumbers,
  }) => copyWith(
    paged: paged,
    subscriptionUpdatingMovieNumbers: subscriptionUpdatingMovieNumbers,
  );
}

/// 桌面和移动榜单共用的分页与筛选状态。
///
/// 排行榜的筛选元数据与分页数据具有依赖关系，所以把来源、榜单、周期、排序和
/// 订阅 busy 状态放在同一个不可变 state 中。
final rankingSummaryProvider = AsyncNotifierProvider.autoDispose
    .family<RankingSummary, RankingSummaryState, RankingSummaryScope>(
      RankingSummary.new,
      retry: kNoAsyncNotifierRetry,
    );

class RankingSummary extends AsyncNotifier<RankingSummaryState>
    with
        PagedAsyncNotifierMixin<RankingSummaryState, RankedMovieListItemDto>,
        OptimisticPatchMixin<RankingSummaryState>,
        MovieSubscriptionMutationMixin<
          RankingSummaryState,
          RankedMovieListItemDto
        > {
  RankingSummary(this.scope);

  final RankingSummaryScope scope;

  RankingFilterState _activeFilters = RankingFilterState.initial;
  late final DebouncedLatestRequest _filterRequests = DebouncedLatestRequest();

  @override
  bool get isOptimisticPatchDisposed => isDisposed;

  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRankingLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  String get _filterLoadErrorText =>
      ref.read(appLocalizationsProvider).errorRankingFilterLoadFailed;

  bool _isStale(int requestId) =>
      isDisposed || !_filterRequests.isCurrent(requestId);

  RankingFilterState _sanitize(RankingFilterState filters) =>
      ref.read(statsFeaturesEnabledProvider)
      ? filters
      : filters.withoutStatsFeatures();

  @override
  PagedListState<RankedMovieListItemDto> pagedOf(RankingSummaryState state) =>
      state.paged;

  @override
  RankingSummaryState applyPaged(
    RankingSummaryState state,
    PagedListState<RankedMovieListItemDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  Future<RankingSummaryState> build() async {
    attachDisposeGuard();
    ref.onDispose(_filterRequests.cancel);
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null) {
        applySubscriptionChanges(changes);
      }
    });
    ref.listen(movieMediaEventsProvider, (_, next) {
      final change = next.value;
      final current = state.value;
      if (change == null || current == null) return;
      final paged = current.paged.patchWhere(
        (item) => item.movieNumber == change.movieNumber,
        (item) => item.copyWith(
          canPlay: change.canPlay,
          isSubscribed: change.isSubscribed,
        ),
      );
      if (!identical(paged, current.paged)) {
        state = AsyncData(current.copyWith(paged: paged));
      }
    });
    ref.listen(statsFeaturesEnabledProvider, (_, enabled) {
      if (enabled) return;
      final current = state.value;
      if (current == null) return;
      final sanitized = current.filters.withoutStatsFeatures();
      if (!identical(sanitized, current.filters)) {
        unawaited(_applyFiltersAndReload(current, sanitized));
      }
    });

    final filters = _sanitize(await _loadInitialFilters());
    _activeFilters = filters;
    if (filters.errorMessage != null || filters.sources.isEmpty) {
      return RankingSummaryState(
        paged: const PagedListState<RankedMovieListItemDto>(),
        filters: filters,
      );
    }
    try {
      return RankingSummaryState(
        paged: await loadInitialPage(),
        filters: filters,
      );
    } catch (_) {
      return RankingSummaryState(
        paged: const PagedListState<RankedMovieListItemDto>(),
        filters: filters,
        initialErrorMessage: initialLoadErrorText,
      );
    }
  }

  @override
  Future<PaginatedResponseDto<RankedMovieListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    final filters = _sanitize(_activeFilters);
    final source = filters.selectedSource;
    final board = filters.selectedBoard;
    final period = filters.selectedPeriod;
    if (source == null || board == null || period == null) {
      return Future.value(
        PaginatedResponseDto<RankedMovieListItemDto>(
          items: const <RankedMovieListItemDto>[],
          page: page,
          pageSize: pageSize,
          total: 0,
        ),
      );
    }
    return ref
        .read(rankingsApiProvider)
        .getRankingItems(
          sourceKey: source.sourceKey,
          boardKey: board.boardKey,
          period: period,
          page: page,
          pageSize: pageSize,
          sort: filters.sortExpression,
          interaction: filters.interaction,
        );
  }

  Future<void> reloadFiltersAndData() async {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      try {
        await future;
      } catch (_) {}
      return;
    }
    state = AsyncData(
      current.copyWith(
        filters: current.filters.copyWith(isLoading: true, errorMessage: null),
      ),
    );
    await _filterRequests.runNow((requestId) async {
      final filters = await _loadInitialFilters(base: current.filters);
      if (_isStale(requestId)) return;
      final sanitized = _sanitize(filters);
      _activeFilters = sanitized;
      final now = state.requireValue;
      if (sanitized.errorMessage != null || sanitized.sources.isEmpty) {
        state = AsyncData(
          now.copyWith(
            filters: sanitized,
            initialErrorMessage: null,
            paged: now.paged.copyWith(
              filterUpdate: FilterUpdateState.failed(
                sanitized.errorMessage ?? _filterLoadErrorText,
              ),
            ),
          ),
        );
        return;
      }
      state = AsyncData(now.copyWith(filters: sanitized));
      await _reloadItems(requestId);
    });
  }

  Future<void> selectSource(RankingSourceDto source) {
    final current = state.value;
    if (current == null ||
        source.sourceKey == current.filters.selectedSource?.sourceKey) {
      return Future<void>.value();
    }
    final filters = current.filters.copyWith(
      isLoading: true,
      errorMessage: null,
      selectedSource: source,
      boards: const <RankingBoardDto>[],
      selectedBoard: null,
      selectedPeriod: null,
    );
    _setPending(
      current,
      filters: filters,
      filterUpdate: const FilterUpdateState.waiting(),
    );
    return _filterRequests.schedule(
      (requestId) => _loadSource(requestId, source),
    );
  }

  Future<void> _loadSource(int requestId, RankingSourceDto source) async {
    if (_isStale(requestId)) return;
    final currentAtStart = state.value;
    if (currentAtStart == null) return;
    state = AsyncData(
      currentAtStart.copyWith(
        paged: currentAtStart.paged.copyWith(
          filterUpdate: const FilterUpdateState.loading(),
        ),
      ),
    );
    try {
      final boards = await ref
          .read(rankingsApiProvider)
          .getRankingBoards(sourceKey: source.sourceKey);
      if (_isStale(requestId)) return;
      final board = boards.isEmpty ? null : boards.first;
      final current = state.requireValue;
      final filters = current.filters.copyWith(
        isLoading: false,
        errorMessage: null,
        selectedSource: source,
        boards: boards,
        selectedBoard: board,
        selectedPeriod: board == null ? null : _defaultPeriod(board),
      );
      _activeFilters = filters;
      state = AsyncData(current.copyWith(filters: filters));
      await _reloadItems(requestId);
    } catch (error) {
      if (_isStale(requestId)) return;
      final current = state.requireValue;
      final message = ref.apiErrorMessage(
        error,
        fallback: _filterLoadErrorText,
      );
      state = AsyncData(
        current.copyWith(
          filters: current.filters.copyWith(
            isLoading: false,
            errorMessage: message,
          ),
          paged: current.paged.copyWith(
            filterUpdate: FilterUpdateState.failed(message),
          ),
        ),
      );
    }
  }

  Future<void> selectBoard(RankingBoardDto board) {
    final current = state.value;
    if (current == null ||
        current.filters.isLoading ||
        board.boardKey == current.filters.selectedBoard?.boardKey) {
      return Future<void>.value();
    }
    return _applyFiltersAndReload(
      current,
      current.filters.copyWith(
        errorMessage: null,
        selectedBoard: board,
        selectedPeriod: _defaultPeriod(board),
      ),
    );
  }

  Future<void> selectPeriod(String period) {
    final current = state.value;
    if (current == null ||
        current.filters.isLoading ||
        period == current.filters.selectedPeriod) {
      return Future<void>.value();
    }
    return _applyFiltersAndReload(
      current,
      current.filters.copyWith(errorMessage: null, selectedPeriod: period),
    );
  }

  Future<void> selectInteraction(MovieInteractionFilter interaction) {
    final current = state.value;
    if (current == null ||
        current.filters.isLoading ||
        interaction.matches(current.filters.interaction)) {
      return Future<void>.value();
    }
    return _applyFiltersAndReload(
      current,
      _sanitize(
        current.filters.copyWith(errorMessage: null, interaction: interaction),
      ),
    );
  }

  Future<void> selectSort(RankingSortField? field, SortDirection direction) {
    final current = state.value;
    if (current == null ||
        current.filters.isLoading ||
        (field == current.filters.selectedSortField &&
            direction == current.filters.selectedSortDirection)) {
      return Future<void>.value();
    }
    return _applyFiltersAndReload(
      current,
      _sanitize(
        current.filters.copyWith(
          errorMessage: null,
          selectedSortField: field,
          selectedSortDirection: direction,
        ),
      ),
    );
  }

  @override
  Future<String?> refresh() async {
    final current = state.value;
    if (current == null ||
        current.filters.isLoading ||
        current.paged.isLoadingMore) {
      return null;
    }
    _setPending(current, filterUpdate: const FilterUpdateState.loading());
    await _filterRequests.runNow(_reloadItems);
    return state.value?.paged.filterUpdate.errorMessage;
  }

  Future<void> retryFilter() {
    final current = state.value;
    if (current == null) {
      return Future<void>.value();
    }
    final source = current.filters.selectedSource;
    if (source != null &&
        (current.filters.selectedBoard == null ||
            current.filters.errorMessage != null)) {
      _setPending(
        current,
        filters: current.filters.copyWith(isLoading: true, errorMessage: null),
        filterUpdate: const FilterUpdateState.loading(),
      );
      return _filterRequests.runNow(
        (requestId) => _loadSource(requestId, source),
      );
    }
    if (current.filters.isLoading) return Future<void>.value();
    _setPending(current, filterUpdate: const FilterUpdateState.loading());
    return _filterRequests.runNow(_reloadItems);
  }

  @override
  Future<void> loadMore() {
    final current = state.value;
    if (current != null && !current.paged.filterUpdate.isIdle) {
      return Future<void>.value();
    }
    return super.loadMore();
  }

  Future<RankingFilterState> _loadInitialFilters({
    RankingFilterState? base,
  }) async {
    final previous = base ?? RankingFilterState.initial;
    try {
      final sources = await ref.read(rankingsApiProvider).getRankingSources();
      if (sources.isEmpty) {
        return previous.copyWith(
          isLoading: false,
          errorMessage: null,
          sources: const <RankingSourceDto>[],
          boards: const <RankingBoardDto>[],
          selectedSource: null,
          selectedBoard: null,
          selectedPeriod: null,
        );
      }
      final source = sources.first;
      final boards = await ref
          .read(rankingsApiProvider)
          .getRankingBoards(sourceKey: source.sourceKey);
      final board = boards.isEmpty ? null : boards.first;
      return previous.copyWith(
        isLoading: false,
        errorMessage: null,
        sources: sources,
        boards: boards,
        selectedSource: source,
        selectedBoard: board,
        selectedPeriod: board == null ? null : _defaultPeriod(board),
      );
    } catch (error) {
      return previous.copyWith(
        isLoading: false,
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: _filterLoadErrorText,
        ),
      );
    }
  }

  Future<void> _applyFiltersAndReload(
    RankingSummaryState current,
    RankingFilterState filters,
  ) {
    _setPending(
      current,
      filters: filters,
      filterUpdate: const FilterUpdateState.waiting(),
    );
    return _filterRequests.schedule(_reloadItems);
  }

  void _setPending(
    RankingSummaryState current, {
    RankingFilterState? filters,
    required FilterUpdateState filterUpdate,
  }) {
    if (filters != null) {
      _activeFilters = filters;
    }
    invalidateInFlightLoadMore();
    state = AsyncData(
      current.copyWith(
        filters: filters,
        paged: current.paged.copyWith(
          isLoadingMore: false,
          loadMoreErrorMessage: null,
          filterUpdate: filterUpdate,
        ),
      ),
    );
  }

  Future<void> _reloadItems(int requestId) async {
    if (_isStale(requestId)) return;
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        paged: current.paged.copyWith(
          filterUpdate: const FilterUpdateState.loading(),
        ),
      ),
    );
    try {
      final paged = await loadInitialPage();
      if (_isStale(requestId)) return;
      state = AsyncData(
        state.requireValue.copyWith(paged: paged, initialErrorMessage: null),
      );
    } catch (error) {
      if (_isStale(requestId)) return;
      final now = state.requireValue;
      state = AsyncData(
        now.copyWith(
          initialErrorMessage: null,
          paged: now.paged.copyWith(
            filterUpdate: FilterUpdateState.failed(
              ref.apiErrorMessage(
                error,
                fallback: ref
                    .read(appLocalizationsProvider)
                    .errorFilterUpdateFailed,
              ),
            ),
          ),
        ),
      );
    }
  }

  String _defaultPeriod(RankingBoardDto board) {
    final defaultPeriod = board.defaultPeriod;
    if (defaultPeriod != null &&
        board.supportedPeriods.contains(defaultPeriod)) {
      return defaultPeriod;
    }
    return board.supportedPeriods.isNotEmpty
        ? board.supportedPeriods.first
        : 'daily';
  }
}
