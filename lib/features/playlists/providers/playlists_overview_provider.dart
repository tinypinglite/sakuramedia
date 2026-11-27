import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_order_store.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_mutation_events_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 播放列表顺序的持久化桥；测试可用 `overrideWithValue(InMemoryPlaylistOrderStore())` 替换。
final playlistOrderStoreProvider = Provider<PlaylistOrderStore>(
  (ref) => const SharedPreferencesPlaylistOrderStore(),
);

/// 影片批量「加入播放列表」可选的目标：自定义列表和系统收藏。
final playlistTargetsProvider = FutureProvider.autoDispose<List<PlaylistDto>>((
  ref,
) async {
  final playlists = await ref.watch(playlistsApiProvider).getPlaylists();
  return [
    for (final playlist in playlists)
      if (playlist.kind == PlaylistKind.custom ||
          playlist.kind == PlaylistKind.favorites)
        playlist,
  ];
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
  }) => PlaylistsOverviewState(
    playlists: playlists ?? this.playlists,
    coverUrls: coverUrls ?? this.coverUrls,
  );
}

/// 播放列表概览：加载全量列表 + 后台逐个填首图，支持拖排序与跨页变更同步。
final playlistsOverviewProvider = AsyncNotifierProvider.autoDispose
    .family<PlaylistsOverview, PlaylistsOverviewState, PlaylistsOverviewScope>(
      PlaylistsOverview.new,
      retry: kNoAsyncNotifierRetry,
    );

class PlaylistsOverview extends AsyncNotifier<PlaylistsOverviewState> {
  PlaylistsOverview(this.scope);

  final PlaylistsOverviewScope scope;

  int _coverFetchGeneration = 0;

  /// 首屏还在加载或加载失败时创建/广播过来的列表；加载完成后合并进状态。
  final List<PlaylistDto> _pendingCreatedPlaylists = <PlaylistDto>[];

  @override
  Future<PlaylistsOverviewState> build() async {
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
    _startCoverUrlFetches(playlists, ++_coverFetchGeneration);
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
    if (!ref.mounted) return;
    final generation = ++_coverFetchGeneration;
    state = AsyncData(
      PlaylistsOverviewState(
        playlists: playlists,
        coverUrls: _coverUrlsForPlaylists(
          playlists,
          state.value?.coverUrls ?? const <int, String?>{},
        ),
      ),
    );
    _startCoverUrlFetches(playlists, generation);
  }

  /// 拖排序：本地立即改 + 异步保存新顺序。
  void reorderPlaylists(int oldIndex, int newIndex) {
    final current = state.value;
    if (current == null) return;
    final updated = _moveItem(current.playlists, oldIndex, newIndex);
    if (updated != null) _updatePlaylists(updated);
  }

  /// 只重排用户列表，系统列表保持原槽位。
  void reorderCustomPlaylists(int oldIndex, int newIndex) {
    final current = state.value;
    if (current == null) return;
    final custom = [
      for (final playlist in current.playlists)
        if (!playlist.isSystem) playlist,
    ];
    final reordered = _moveItem(custom, oldIndex, newIndex);
    if (reordered == null) return;

    var customIndex = 0;
    _updatePlaylists([
      for (final playlist in current.playlists)
        playlist.isSystem ? playlist : reordered[customIndex++],
    ]);
  }

  /// 通过 API 创建新播放列表并前置插入到本地列表。
  Future<PlaylistDto> createNewPlaylist({
    required String name,
    String? description,
  }) async {
    final playlist = await ref
        .read(playlistsApiProvider)
        .createPlaylist(name: name, description: description);
    if (ref.mounted) insertPlaylist(playlist);
    return playlist;
  }

  /// 已由外部创建：前置插入本地列表 + 异步保存新顺序。
  void insertPlaylist(PlaylistDto playlist) {
    final current = state.value;
    if (current == null) {
      _pendingCreatedPlaylists
        ..removeWhere((item) => item.id == playlist.id)
        ..add(playlist);
      return;
    }
    _updatePlaylists(
      [playlist, ...current.playlists],
      coverUrls: {...current.coverUrls, playlist.id: null},
    );
  }

  void replacePlaylist(PlaylistDto playlist) {
    final pendingIndex = _pendingCreatedPlaylists.indexWhere(
      (item) => item.id == playlist.id,
    );
    if (pendingIndex >= 0) _pendingCreatedPlaylists[pendingIndex] = playlist;
    final current = state.value;
    if (current == null) return;
    final updated = List.of(current.playlists);
    final index = updated.indexWhere((item) => item.id == playlist.id);
    if (index >= 0) {
      updated[index] = playlist;
    } else {
      updated.insert(0, playlist);
    }
    _updatePlaylists(
      updated,
      coverUrls: _coverUrlsForPlaylists(updated, current.coverUrls),
    );
  }

  void removePlaylist(int playlistId) {
    _pendingCreatedPlaylists.removeWhere((item) => item.id == playlistId);
    final current = state.value;
    if (current == null) return;
    _updatePlaylists([
      for (final playlist in current.playlists)
        if (playlist.id != playlistId) playlist,
    ], coverUrls: Map.of(current.coverUrls)..remove(playlistId));
  }

  void _updatePlaylists(
    List<PlaylistDto> playlists, {
    Map<int, String?>? coverUrls,
  }) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(playlists: playlists, coverUrls: coverUrls),
    );
    _savePlaylistOrder(playlists);
  }

  List<PlaylistDto> _mergePendingCreatedPlaylists(List<PlaylistDto> playlists) {
    if (_pendingCreatedPlaylists.isEmpty) return playlists;
    final existingIds = {for (final item in playlists) item.id};
    final pending = [
      for (final item in _pendingCreatedPlaylists)
        if (!existingIds.contains(item.id)) item,
    ];
    _pendingCreatedPlaylists.clear();
    final merged = [...pending, ...playlists];
    if (pending.isNotEmpty) _savePlaylistOrder(merged);
    return merged;
  }

  Future<List<PlaylistDto>> _loadAndApplyPlaylists() async {
    final playlists = await ref.read(playlistsApiProvider).getPlaylists();
    return _applyStoredOrder(playlists);
  }

  Future<List<PlaylistDto>> _applyStoredOrder(
    List<PlaylistDto> playlists,
  ) async {
    final scopeKey = _normalizedScopeKey;
    if (scopeKey == null) return playlists;
    final store = ref.read(playlistOrderStoreProvider);
    try {
      final storedOrder = await store.readPlaylistOrder(scopeKey: scopeKey);
      if (storedOrder.isEmpty) return playlists;
      final byId = {for (final playlist in playlists) playlist.id: playlist};
      final ordered = <PlaylistDto>[];
      final seen = <int>{};

      for (final id in storedOrder) {
        final playlist = byId[id];
        if (playlist != null && seen.add(id)) ordered.add(playlist);
      }
      for (final playlist in playlists) {
        if (seen.add(playlist.id)) ordered.add(playlist);
      }

      final normalizedOrder = [for (final p in ordered) p.id];
      if (!listEquals(storedOrder, normalizedOrder)) {
        await store.savePlaylistOrder(
          scopeKey: scopeKey,
          playlistIds: normalizedOrder,
        );
      }
      return ordered;
    } catch (_) {
      // 顺序读取失败时退回服务端默认顺序，不阻塞列表展示。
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
            playlistIds: [for (final playlist in playlists) playlist.id],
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
  ) => {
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
      if (!ref.mounted || generation != _coverFetchGeneration) return;
      if (playlist.movieCount <= 0) continue;
      String? url;
      try {
        final page = await api.getPlaylistMovies(
          playlistId: playlist.id,
          pageSize: 1,
        );
        url = page.items.firstOrNull?.coverImage?.origin;
      } catch (_) {
        // 单条封面拉取失败保留旧图，不阻断其余列表。
        continue;
      }
      if (!ref.mounted || generation != _coverFetchGeneration) return;
      final current = state.value;
      if (current == null) return;
      final isStillNonEmpty = current.playlists.any(
        (p) => p.id == playlist.id && p.movieCount > 0,
      );
      if (!isStillNonEmpty) continue;
      state = AsyncData(
        current.copyWith(coverUrls: {...current.coverUrls, playlist.id: url}),
      );
    }
  }
}

List<T>? _moveItem<T>(List<T> items, int oldIndex, int newIndex) {
  if (oldIndex < 0 ||
      oldIndex >= items.length ||
      newIndex < 0 ||
      newIndex >= items.length ||
      newIndex == oldIndex) {
    return null;
  }
  final updated = List.of(items);
  final moved = updated.removeAt(oldIndex);
  updated.insert(newIndex, moved);
  return updated;
}
