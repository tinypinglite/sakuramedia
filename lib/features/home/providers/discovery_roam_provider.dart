import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

@immutable
class DiscoveryRoamState {
  const DiscoveryRoamState({
    this.scope = RoamScope.all,
    this.items = const <MovieListItemDto>[],
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.bannerError,
    this.loadMoreError,
  });

  final RoamScope scope;
  final List<MovieListItemDto> items;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasMore;
  final String? bannerError;
  final String? loadMoreError;

  bool get canAutoLoadMore =>
      items.isNotEmpty &&
      hasMore &&
      !isRefreshing &&
      !isLoadingMore &&
      loadMoreError == null;

  DiscoveryRoamState copyWith({
    RoamScope? scope,
    List<MovieListItemDto>? items,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasMore,
    String? bannerError,
    bool clearBannerError = false,
    String? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return DiscoveryRoamState(
      scope: scope ?? this.scope,
      items: items ?? this.items,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      bannerError: clearBannerError ? null : (bannerError ?? this.bannerError),
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

final discoveryRoamProvider =
    AsyncNotifierProvider<DiscoveryRoam, DiscoveryRoamState>(
      DiscoveryRoam.new,
      retry: kNoAsyncNotifierRetry,
    );

class DiscoveryRoam extends AsyncNotifier<DiscoveryRoamState> {
  static const int _pageSize = 24;
  static const int _maxSeenMovieIds = 400;

  final LinkedHashSet<int> _seenMovieIds = LinkedHashSet<int>();
  int _requestGeneration = 0;

  @override
  Future<DiscoveryRoamState> build() async {
    invalidateOnSessionChange(ref);
    _seenMovieIds.clear();
    final generation = ++_requestGeneration;

    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || changes.isEmpty) return;
      final byNumber = <String, bool>{
        for (final c in changes) c.movieNumber: c.isSubscribed,
      };
      _patchItems((movie) {
        final nextSubscribed = byNumber[movie.movieNumber];
        return nextSubscribed != null && nextSubscribed != movie.isSubscribed
            ? movie.copyWithSubscriptionStatus(nextSubscribed)
            : movie;
      });
    });
    ref.listen(movieBlacklistEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || changes.isEmpty) return;
      final byNumber = <String, bool>{
        for (final c in changes) c.movieNumber: c.isBlacklisted,
      };
      _patchItems((movie) {
        final nextBlacklisted = byNumber[movie.movieNumber];
        return nextBlacklisted != null && nextBlacklisted != movie.isBlacklisted
            ? movie.copyWith(isBlacklisted: nextBlacklisted)
            : movie;
      });
    });

    final response = await ref
        .read(discoveryApiProvider)
        .roamDiscovery(limit: _pageSize);
    if (ref.mounted && generation == _requestGeneration) {
      _recordMovieIds(response.items);
    }
    return DiscoveryRoamState(
      scope: response.scope,
      items: response.items,
      hasMore: response.hasMore,
    );
  }

  Future<void> setScope(RoamScope scope) async {
    final current = state.value ?? const DiscoveryRoamState();
    if (current.scope == scope && state.hasValue) return;
    await _loadFeed(scope: scope, resetDedup: true);
  }

  Future<void> refresh() async {
    if (state.isLoading && !state.hasValue) {
      await future.catchError((Object _) => const DiscoveryRoamState());
      return;
    }
    final current = state.value;
    if (current == null) {
      await reload();
      return;
    }
    if (current.isRefreshing) return;
    await _loadFeed(scope: current.scope, resetDedup: false);
  }

  Future<void> reload() async {
    if (state.isLoading && !state.hasValue) {
      await future.catchError((Object _) => const DiscoveryRoamState());
      return;
    }
    final current = state.value ?? const DiscoveryRoamState();
    await _loadFeed(
      scope: current.scope,
      resetDedup: true,
      showFullLoading: true,
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        current.isRefreshing ||
        current.isLoadingMore ||
        !current.hasMore) {
      return;
    }
    final generation = _requestGeneration;
    state = AsyncData(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );

    try {
      final response = await ref
          .read(discoveryApiProvider)
          .roamDiscovery(
            scope: current.scope,
            limit: _pageSize,
            excludeMovieIds: _seenMovieIds.toList(),
          );
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      final existingIds = <int>{for (final movie in latest.items) movie.id};
      final added = <MovieListItemDto>[
        for (final movie in response.items)
          if (existingIds.add(movie.id)) movie,
      ];
      _recordMovieIds(added);
      state = AsyncData(
        latest.copyWith(
          items: <MovieListItemDto>[...latest.items, ...added],
          isLoadingMore: false,
          hasMore: added.isNotEmpty && response.hasMore,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          isLoadingMore: false,
          loadMoreError: _loadErrorMessage(error),
        ),
      );
    }
  }

  Future<void> _loadFeed({
    required RoamScope scope,
    required bool resetDedup,
    bool showFullLoading = false,
  }) async {
    final previous = state.value;
    final generation = ++_requestGeneration;

    // 保留旧筛选态与去重池直到新请求成功，避免切换失败时控件与列表错位。
    if (showFullLoading || previous == null) {
      state = const AsyncLoading<DiscoveryRoamState>();
    } else {
      state = AsyncData(
        previous.copyWith(
          isRefreshing: true,
          isLoadingMore: false,
          clearBannerError: true,
          clearLoadMoreError: true,
        ),
      );
    }

    try {
      final response = await ref
          .read(discoveryApiProvider)
          .roamDiscovery(
            scope: scope,
            limit: _pageSize,
            excludeMovieIds: resetDedup
                ? const <int>[]
                : _seenMovieIds.toList(),
          );
      if (!ref.mounted || generation != _requestGeneration) return;
      if (resetDedup) {
        _seenMovieIds.clear();
      }
      _recordMovieIds(response.items);
      state = AsyncData(
        DiscoveryRoamState(
          scope: scope,
          items: response.items,
          hasMore: response.hasMore,
        ),
      );
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _requestGeneration) return;
      if (showFullLoading || previous == null) {
        state = AsyncError<DiscoveryRoamState>(error, stackTrace);
        return;
      }
      final latest = state.value ?? previous;
      state = AsyncData(
        latest.copyWith(
          isRefreshing: false,
          bannerError: _loadErrorMessage(error),
        ),
      );
    }
  }

  String _loadErrorMessage(Object error) => ref.apiErrorMessage(
    error,
    fallback: ref.read(appLocalizationsProvider).discoveryRoamLoadFailed,
  );

  void _recordMovieIds(List<MovieListItemDto> items) {
    for (final movie in items) {
      final id = movie.id;
      if (id <= 0) continue;
      _seenMovieIds.remove(id);
      _seenMovieIds.add(id);
    }
    while (_seenMovieIds.length > _maxSeenMovieIds) {
      _seenMovieIds.remove(_seenMovieIds.first);
    }
  }

  void _patchItems(
    MovieListItemDto Function(MovieListItemDto movie) transform,
  ) {
    final current = state.value;
    if (current == null || current.items.isEmpty) return;
    var didChange = false;
    final nextItems = <MovieListItemDto>[];
    for (final movie in current.items) {
      final updated = transform(movie);
      if (!identical(updated, movie)) {
        didChange = true;
        nextItems.add(updated);
      } else {
        nextItems.add(movie);
      }
    }
    if (didChange) {
      state = AsyncData(current.copyWith(items: nextItems));
    }
  }
}
