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
    this.excludeWatched = true,
    this.preferNewFaces = true,
    this.shelves = const <RoamShelfDto>[],
    this.isRerolling = false,
    this.refreshingShelfKeys = const <String>{},
    this.bannerError,
  });

  final RoamScope scope;
  final bool excludeWatched;
  final bool preferNewFaces;
  final List<RoamShelfDto> shelves;
  final bool isRerolling;
  final Set<String> refreshingShelfKeys;
  final String? bannerError;

  bool get hasActiveFilters =>
      scope == RoamScope.playable || excludeWatched || preferNewFaces;

  DiscoveryRoamState copyWith({
    RoamScope? scope,
    bool? excludeWatched,
    bool? preferNewFaces,
    List<RoamShelfDto>? shelves,
    bool? isRerolling,
    Set<String>? refreshingShelfKeys,
    String? bannerError,
    bool clearBannerError = false,
  }) {
    return DiscoveryRoamState(
      scope: scope ?? this.scope,
      excludeWatched: excludeWatched ?? this.excludeWatched,
      preferNewFaces: preferNewFaces ?? this.preferNewFaces,
      shelves: shelves ?? this.shelves,
      isRerolling: isRerolling ?? this.isRerolling,
      refreshingShelfKeys: refreshingShelfKeys ?? this.refreshingShelfKeys,
      bannerError: clearBannerError ? null : (bannerError ?? this.bannerError),
    );
  }
}

final discoveryRoamProvider =
    AsyncNotifierProvider<DiscoveryRoam, DiscoveryRoamState>(
      DiscoveryRoam.new,
      retry: kNoAsyncNotifierRetry,
    );

class DiscoveryRoam extends AsyncNotifier<DiscoveryRoamState> {
  static const int _maxSeenMovieIds = 400;

  final LinkedHashSet<int> _seenMovieIds = LinkedHashSet<int>();
  List<String> _lastShelfKeys = const <String>[];
  int _requestGeneration = 0;

  @override
  Future<DiscoveryRoamState> build() async {
    invalidateOnSessionChange(ref);
    _clearSessionDedup();
    final generation = ++_requestGeneration;

    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes == null || changes.isEmpty) return;
      final byNumber = <String, bool>{
        for (final c in changes) c.movieNumber: c.isSubscribed,
      };
      _patchShelves((movie) {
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
      _patchShelves((movie) {
        final nextBlacklisted = byNumber[movie.movieNumber];
        return nextBlacklisted != null && nextBlacklisted != movie.isBlacklisted
            ? movie.copyWith(isBlacklisted: nextBlacklisted)
            : movie;
      });
    });

    final response = await ref.read(discoveryApiProvider).roamDiscovery();
    if (ref.mounted && generation == _requestGeneration) {
      _recordBoard(response.shelves);
    }
    return DiscoveryRoamState(
      scope: response.scope,
      excludeWatched: response.excludeWatched,
      preferNewFaces: response.preferNewFaces,
      shelves: response.shelves,
    );
  }

  Future<void> setScope(RoamScope scope) async {
    final current = state.value ?? const DiscoveryRoamState();
    if (current.scope == scope && state.hasValue) return;
    await _loadBoard(
      scope: scope,
      excludeWatched: current.excludeWatched,
      preferNewFaces: current.preferNewFaces,
      resetDedup: true,
    );
  }

  Future<void> toggleExcludeWatched() async {
    final current = state.value ?? const DiscoveryRoamState();
    await _loadBoard(
      scope: current.scope,
      excludeWatched: !current.excludeWatched,
      preferNewFaces: current.preferNewFaces,
      resetDedup: true,
    );
  }

  Future<void> togglePreferNewFaces() async {
    final current = state.value ?? const DiscoveryRoamState();
    await _loadBoard(
      scope: current.scope,
      excludeWatched: current.excludeWatched,
      preferNewFaces: !current.preferNewFaces,
      resetDedup: true,
    );
  }

  Future<void> resetFilters() async {
    await _loadBoard(
      scope: RoamScope.all,
      excludeWatched: false,
      preferNewFaces: false,
      resetDedup: true,
    );
  }

  Future<void> rerollAll() async {
    if (state.isLoading && !state.hasValue) {
      await future.catchError((Object _) => const DiscoveryRoamState());
      return;
    }
    final current = state.value;
    if (current == null) {
      await reload();
      return;
    }
    if (current.isRerolling) return;
    await _loadBoard(
      scope: current.scope,
      excludeWatched: current.excludeWatched,
      preferNewFaces: current.preferNewFaces,
      resetDedup: false,
    );
  }

  Future<void> reload() async {
    if (state.isLoading && !state.hasValue) {
      await future.catchError((Object _) => const DiscoveryRoamState());
      return;
    }
    final current = state.value ?? const DiscoveryRoamState();
    await _loadBoard(
      scope: current.scope,
      excludeWatched: current.excludeWatched,
      preferNewFaces: current.preferNewFaces,
      resetDedup: true,
      showFullLoading: true,
    );
  }

  Future<void> refreshShelf(
    RoamShelfDto shelf, {
    bool changeAnchor = false,
  }) async {
    final current = state.value;
    if (current == null ||
        current.isRerolling ||
        current.refreshingShelfKeys.contains(shelf.shelfKey)) {
      return;
    }
    final generation = _requestGeneration;
    state = AsyncData(
      current.copyWith(
        refreshingShelfKeys: <String>{
          ...current.refreshingShelfKeys,
          shelf.shelfKey,
        },
        clearBannerError: true,
      ),
    );

    try {
      final refreshed = await ref
          .read(discoveryApiProvider)
          .refreshRoamShelf(
            shelfType: shelf.shelfType,
            shelfKey: shelf.shelfKey,
            changeAnchor: changeAnchor,
            scope: current.scope,
            excludeWatched: current.excludeWatched,
            preferNewFaces: current.preferNewFaces,
            excludeMovieIds: _seenMovieIds.toList(),
          );
      if (!ref.mounted || generation != _requestGeneration) return;
      _recordMovieIds(refreshed.items);
      final latest = state.value;
      if (latest == null) return;
      final nextShelves = <RoamShelfDto>[
        for (final item in latest.shelves)
          if (item.shelfKey == shelf.shelfKey) refreshed else item,
      ];
      _lastShelfKeys = <String>[for (final item in nextShelves) item.shelfKey];
      state = AsyncData(
        latest.copyWith(
          shelves: nextShelves,
          refreshingShelfKeys: <String>{...latest.refreshingShelfKeys}
            ..remove(shelf.shelfKey),
          clearBannerError: true,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          refreshingShelfKeys: <String>{...latest.refreshingShelfKeys}
            ..remove(shelf.shelfKey),
          bannerError: _loadErrorMessage(error),
        ),
      );
    }
  }

  Future<void> _loadBoard({
    required RoamScope scope,
    required bool excludeWatched,
    required bool preferNewFaces,
    required bool resetDedup,
    bool showFullLoading = false,
  }) async {
    final previous = state.value;
    final generation = ++_requestGeneration;

    // 保留旧筛选条件与去重池直到新请求成功，避免请求失败时筛选胶囊与旧货架内容错位。
    if (showFullLoading || previous == null) {
      state = const AsyncLoading<DiscoveryRoamState>();
    } else {
      state = AsyncData(
        previous.copyWith(
          isRerolling: true,
          refreshingShelfKeys: const <String>{},
          clearBannerError: true,
        ),
      );
    }

    try {
      final response = await ref
          .read(discoveryApiProvider)
          .roamDiscovery(
            scope: scope,
            excludeWatched: excludeWatched,
            preferNewFaces: preferNewFaces,
            excludeMovieIds: resetDedup
                ? const <int>[]
                : _seenMovieIds.toList(),
            excludeShelfKeys: resetDedup ? const <String>[] : _lastShelfKeys,
          );
      if (!ref.mounted || generation != _requestGeneration) return;
      if (resetDedup) {
        _clearSessionDedup();
      }
      _recordBoard(response.shelves);
      state = AsyncData(
        DiscoveryRoamState(
          scope: scope,
          excludeWatched: excludeWatched,
          preferNewFaces: preferNewFaces,
          shelves: response.shelves,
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
          isRerolling: false,
          refreshingShelfKeys: const <String>{},
          bannerError: _loadErrorMessage(error),
        ),
      );
    }
  }

  String _loadErrorMessage(Object error) => ref.apiErrorMessage(
    error,
    fallback: ref.read(appLocalizationsProvider).discoveryRoamLoadFailed,
  );

  void _clearSessionDedup() {
    _seenMovieIds.clear();
    _lastShelfKeys = const <String>[];
  }

  void _recordBoard(List<RoamShelfDto> shelves) {
    for (final shelf in shelves) {
      _recordMovieIds(shelf.items);
    }
    _lastShelfKeys = <String>[for (final shelf in shelves) shelf.shelfKey];
  }

  void _recordMovieIds(List<MovieListItemDto> items) {
    for (final movie in items) {
      if (movie.id <= 0) continue;
      // 保持最近曝光在队尾，超限时优先淘汰最早曝光的影片。
      _seenMovieIds.remove(movie.id);
      _seenMovieIds.add(movie.id);
    }
    while (_seenMovieIds.length > _maxSeenMovieIds) {
      _seenMovieIds.remove(_seenMovieIds.first);
    }
  }

  void _patchShelves(
    MovieListItemDto Function(MovieListItemDto movie) transform,
  ) {
    final current = state.value;
    if (current == null || current.shelves.isEmpty) return;
    var didChange = false;
    final nextShelves = <RoamShelfDto>[];
    for (final shelf in current.shelves) {
      var shelfChanged = false;
      final nextItems = <MovieListItemDto>[];
      for (final movie in shelf.items) {
        final updated = transform(movie);
        if (!identical(updated, movie)) {
          shelfChanged = true;
          didChange = true;
        }
        nextItems.add(updated);
      }
      nextShelves.add(shelfChanged ? shelf.copyWith(items: nextItems) : shelf);
    }
    if (didChange) {
      state = AsyncData(current.copyWith(shelves: nextShelves));
    }
  }
}
