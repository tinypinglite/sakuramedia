import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/playlists/data/playlist_order_store.dart';

/// 播放列表顺序的持久化桥；测试用 `overrideWithValue(InMemoryPlaylistOrderStore())` 替换。
final playlistOrderStoreProvider = Provider<PlaylistOrderStore>(
  (ref) => const SharedPreferencesPlaylistOrderStore(),
);
