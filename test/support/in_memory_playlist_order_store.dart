import 'dart:collection';

import 'package:sakuramedia/features/playlists/data/playlist_order_store.dart';

class InMemoryPlaylistOrderStore implements PlaylistOrderStore {
  final Map<String, List<int>> _storage = <String, List<int>>{};

  @override
  Future<List<int>> readPlaylistOrder({required String scopeKey}) async {
    return List<int>.from(_storage[scopeKey] ?? const <int>[]);
  }

  @override
  Future<void> savePlaylistOrder({
    required String scopeKey,
    required List<int> playlistIds,
  }) async {
    _storage[scopeKey] = List<int>.from(playlistIds);
  }

  UnmodifiableMapView<String, List<int>> get snapshot {
    return UnmodifiableMapView<String, List<int>>(_storage);
  }
}
