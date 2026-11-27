import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_order_store.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';

/// 播放列表顺序的持久化桥；测试可用 `overrideWithValue(InMemoryPlaylistOrderStore())` 替换。
final playlistOrderStoreProvider = Provider<PlaylistOrderStore>(
  (ref) => const SharedPreferencesPlaylistOrderStore(),
);

/// 影片批量「加入播放列表」可选的目标：自定义列表和系统收藏。
final playlistTargetsProvider = FutureProvider.autoDispose<List<PlaylistDto>>((
  ref,
) async {
  final playlists = await ref.watch(playlistsApiProvider).getPlaylists();
  return playlists
      .where(
        (playlist) =>
            playlist.kind == PlaylistKind.custom ||
            playlist.kind == PlaylistKind.favorites,
      )
      .toList(growable: false);
});

/// [playlistsOverviewProvider] 的 family 参数：定位「哪一份播放列表概览」。
@immutable
class PlaylistsOverviewScope {
  const PlaylistsOverviewScope({this.orderScopeKey});

  final String? orderScopeKey;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistsOverviewScope && other.orderScopeKey == orderScopeKey);

  @override
  int get hashCode => orderScopeKey.hashCode;
}

typedef PlaylistsOverviewView = ({
  List<PlaylistDto> playlists,
  bool isLoading,
  Object? error,
});

PlaylistsOverviewView selectPlaylistsOverview(
  AsyncValue<PlaylistsOverviewState> async,
) {
  final state = async.value;
  return (
    playlists: state?.playlists ?? const <PlaylistDto>[],
    isLoading: async.isLoading && state == null,
    error: async.hasError && state == null ? async.error : null,
  );
}

/// 播放列表概览 State：全量已加载列表（应用了持久化顺序）+ 各列表首图缓存。
@immutable
class PlaylistsOverviewState {
  const PlaylistsOverviewState({
    this.playlists = const <PlaylistDto>[],
    this.coverUrls = const <int, String?>{},
  });

  final List<PlaylistDto> playlists;
  final Map<int, String?> coverUrls;

  bool get isEmpty => playlists.isEmpty;

  String? coverUrlFor(int playlistId) => coverUrls[playlistId];

  PlaylistsOverviewState copyWith({
    List<PlaylistDto>? playlists,
    Map<int, String?>? coverUrls,
  }) {
    return PlaylistsOverviewState(
      playlists: playlists ?? this.playlists,
      coverUrls: coverUrls ?? this.coverUrls,
    );
  }
}

/// 播放列表概览：加载全量列表 + 后台逐个填首图，支持拖排序与跨页变更同步。
final playlistsOverviewProvider = AsyncNotifierProvider.autoDispose
    .family<PlaylistsOverview, PlaylistsOverviewState, PlaylistsOverviewScope>(
      PlaylistsOverview.new,
      retry: kNoAsyncNotifierRetry,
    );

class PlaylistsOverview extends AsyncNotifier<PlaylistsOverviewState>
    with AsyncNotifierDisposeGuardMixin<PlaylistsOverviewState> {
  PlaylistsOverview(this.scope);

  final PlaylistsOverviewScope scope;

  int _coverFetchGeneration = 0;

  /// 首屏还在加载或加载失败时创建/广播过来的列表；加载完成后合并进状态。
  final List<PlaylistDto> _pendingCreatedPlaylists = <PlaylistDto>[];

  @override
  Future<PlaylistsOverviewState> build() async {
    attachDisposeGuard();
    ref.listen(playlistMutationEventsProvider, (_, next) {
      final change = next.value;
      if (change == null) return;
      switch (change.kind) {
        case PlaylistMutationKind.created:
          if (change.playlist case final playlist?) insertPlaylist(playlist);
        case PlaylistMutationKind.updated:
          if (change.playlist case final playlist?) replacePlaylist(playlist);
        case PlaylistMutationKind.deleted:
          if (change.deletedId case final id?) removePlaylist(id);
      }
    });
    final playlists = _mergePendingCreatedPlaylists(
      await _loadAndApplyPlaylists(),
    );
    final coverFetchGeneration = ++_coverFetchGeneration;
    unawaited(_startCoverUrlFetches(playlists, coverFetchGeneration));
    return PlaylistsOverviewState(
      playlists: playlists,
      coverUrls: _coverUrlsForPlaylists(playlists, const <int, String?>{}),
    );
  }

  /// 保留态刷新：不切 loading，失败保留已展示列表并向上抛异常。
  Future<void> refresh() async {
    final playlists = _mergePendingCreatedPlaylists(
      await _loadAndApplyPlaylists(),
    );
    if (isDisposed) return;
    final current = state.value;
    final coverFetchGeneration = ++_coverFetchGeneration;
    state = AsyncData(
      PlaylistsOverviewState(
        playlists: playlists,
        coverUrls: _coverUrlsForPlaylists(
          playlists,
          current?.coverUrls ?? const <int, String?>{},
        ),
      ),
    );
    unawaited(_startCoverUrlFetches(playlists, coverFetchGeneration));
  }

  /// 拖排序：本地立即改 + fire-and-forget 保存新顺序。
  void reorderPlaylists(int oldIndex, int newIndex) {
    final current = state.value;
    if (current == null ||
        oldIndex < 0 ||
        oldIndex >= current.playlists.length ||
        newIndex < 0 ||
        newIndex >= current.playlists.length ||
        newIndex == oldIndex) {
      return;
    }

    final updated = List<PlaylistDto>.from(current.playlists);
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);
    state = AsyncData(current.copyWith(playlists: updated));
    unawaited(_savePlaylistOrder(updated));
  }

  /// 只重排用户列表，系统列表保持原槽位。
  void reorderCustomPlaylists(int oldIndex, int newIndex) {
    final current = state.value;
    if (current == null) return;
    final custom = current.playlists
        .where((playlist) => !playlist.isSystem)
        .toList(growable: false);
    if (oldIndex < 0 ||
        oldIndex >= custom.length ||
        newIndex < 0 ||
        newIndex >= custom.length ||
        newIndex == oldIndex) {
      return;
    }

    final reordered = List<PlaylistDto>.from(custom);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    var customIndex = 0;
    final updated = current.playlists
        .map(
          (playlist) => playlist.isSystem ? playlist : reordered[customIndex++],
        )
        .toList(growable: false);
    state = AsyncData(current.copyWith(playlists: updated));
    unawaited(_savePlaylistOrder(updated));
  }

  /// 通过 API 创建新播放列表并前置插入到本地列表。
  Future<PlaylistDto> createNewPlaylist({
    required String name,
    String? description,
  }) async {
    final playlist = await ref
        .read(playlistsApiProvider)
        .createPlaylist(name: name, description: description);
    if (!isDisposed) {
      insertPlaylist(playlist);
    }
    return playlist;
  }

  /// 已由外部创建：前置插入本地列表 + fire-and-forget 保存新顺序。
  void insertPlaylist(PlaylistDto playlist) {
    final current = state.value;
    if (current == null) {
      _pendingCreatedPlaylists.removeWhere((item) => item.id == playlist.id);
      _pendingCreatedPlaylists.add(playlist);
      return;
    }
    final playlists = <PlaylistDto>[playlist, ...current.playlists];
    final coverUrls = <int, String?>{...current.coverUrls, playlist.id: null};
    state = AsyncData(
      current.copyWith(playlists: playlists, coverUrls: coverUrls),
    );
    unawaited(_savePlaylistOrder(playlists));
  }

  List<PlaylistDto> _mergePendingCreatedPlaylists(List<PlaylistDto> playlists) {
    if (_pendingCreatedPlaylists.isEmpty) {
      return playlists;
    }
    final existingIds = playlists.map((item) => item.id).toSet();
    final pending = _pendingCreatedPlaylists
        .where((item) => !existingIds.contains(item.id))
        .toList(growable: false);
    _pendingCreatedPlaylists.clear();
    final merged = <PlaylistDto>[...pending, ...playlists];
    if (pending.isNotEmpty) {
      unawaited(_savePlaylistOrder(merged));
    }
    return merged;
  }

  void replacePlaylist(PlaylistDto playlist) {
    final pendingIndex = _pendingCreatedPlaylists.indexWhere(
      (item) => item.id == playlist.id,
    );
    if (pendingIndex >= 0) {
      _pendingCreatedPlaylists[pendingIndex] = playlist;
    }
    final current = state.value;
    if (current == null) return;
    final updated = List<PlaylistDto>.from(current.playlists);
    final index = updated.indexWhere((item) => item.id == playlist.id);
    if (index >= 0) {
      updated[index] = playlist;
    } else {
      updated.insert(0, playlist);
    }
    final coverUrls = _coverUrlsForPlaylists(updated, current.coverUrls);
    state = AsyncData(
      current.copyWith(playlists: updated, coverUrls: coverUrls),
    );
    unawaited(_savePlaylistOrder(updated));
  }

  void removePlaylist(int playlistId) {
    _pendingCreatedPlaylists.removeWhere((item) => item.id == playlistId);
    final current = state.value;
    if (current == null) return;
    final playlists = current.playlists
        .where((playlist) => playlist.id != playlistId)
        .toList(growable: false);
    final coverUrls = Map<int, String?>.from(current.coverUrls)
      ..remove(playlistId);
    state = AsyncData(
      current.copyWith(playlists: playlists, coverUrls: coverUrls),
    );
    unawaited(_savePlaylistOrder(playlists));
  }

  Future<List<PlaylistDto>> _loadAndApplyPlaylists() async {
    final playlists = await ref.read(playlistsApiProvider).getPlaylists();
    return _applyStoredOrder(playlists);
  }

  Future<List<PlaylistDto>> _applyStoredOrder(
    List<PlaylistDto> playlists,
  ) async {
    final scopeKey = _normalizedScopeKey;
    if (scopeKey == null) {
      return playlists;
    }
    final store = ref.read(playlistOrderStoreProvider);
    try {
      final storedOrder = await store.readPlaylistOrder(scopeKey: scopeKey);
      if (storedOrder.isEmpty) {
        return playlists;
      }
      final byId = <int, PlaylistDto>{
        for (final playlist in playlists) playlist.id: playlist,
      };
      final ordered = <PlaylistDto>[];
      final seen = <int>{};

      for (final id in storedOrder) {
        final playlist = byId[id];
        if (playlist != null && seen.add(id)) {
          ordered.add(playlist);
        }
      }
      for (final playlist in playlists) {
        if (seen.add(playlist.id)) {
          ordered.add(playlist);
        }
      }

      final normalizedOrder = ordered
          .map((playlist) => playlist.id)
          .toList(growable: false);
      if (!listEquals(storedOrder, normalizedOrder)) {
        await store.savePlaylistOrder(
          scopeKey: scopeKey,
          playlistIds: normalizedOrder,
        );
      }
      return ordered;
    } catch (_) {
      return playlists;
    }
  }

  Future<void> _savePlaylistOrder(List<PlaylistDto> playlists) async {
    final scopeKey = _normalizedScopeKey;
    if (scopeKey == null) return;
    try {
      await ref
          .read(playlistOrderStoreProvider)
          .savePlaylistOrder(
            scopeKey: scopeKey,
            playlistIds: playlists.map((playlist) => playlist.id).toList(),
          );
    } catch (_) {
      // 忽略持久化失败，本地交互保持可用。
    }
  }

  String? get _normalizedScopeKey {
    final raw = scope.orderScopeKey?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Map<int, String?> _coverUrlsForPlaylists(
    List<PlaylistDto> playlists,
    Map<int, String?> previousCoverUrls,
  ) => <int, String?>{
    for (final playlist in playlists)
      playlist.id: playlist.movieCount > 0
          ? previousCoverUrls[playlist.id]
          : null,
  };

  Future<void> _startCoverUrlFetches(
    List<PlaylistDto> playlists,
    int generation,
  ) async {
    final api = ref.read(playlistsApiProvider);
    for (final playlist in playlists) {
      if (isDisposed || generation != _coverFetchGeneration) return;
      if (playlist.movieCount <= 0) continue;
      String? url;
      try {
        final page = await api.getPlaylistMovies(
          playlistId: playlist.id,
          pageSize: 1,
        );
        url = page.items.firstOrNull?.coverImage?.origin;
      } catch (_) {
        continue;
      }
      if (isDisposed || generation != _coverFetchGeneration) return;
      final current = state.value;
      if (current == null) return;
      final isStillNonEmpty = current.playlists.any(
        (currentPlaylist) =>
            currentPlaylist.id == playlist.id && currentPlaylist.movieCount > 0,
      );
      if (!isStillNonEmpty) continue;
      state = AsyncData(
        current.copyWith(
          coverUrls: <int, String?>{...current.coverUrls, playlist.id: url},
        ),
      );
    }
  }
}
