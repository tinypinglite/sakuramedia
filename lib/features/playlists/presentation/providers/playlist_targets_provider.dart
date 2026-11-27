import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/playlists/data/dto/playlist_dto.dart';

/// 影片批量「加入播放列表」可选的目标：自定义列表和系统收藏。
///
/// 最近播放由播放行为自动维护，不能作为手动加入目标。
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
