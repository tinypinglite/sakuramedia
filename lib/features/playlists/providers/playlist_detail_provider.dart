import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 播放列表元信息（详情页头部横幅、总数展示）。
final playlistDetailProvider = AsyncNotifierProvider.autoDispose
    .family<PlaylistDetail, PlaylistDto, int>(
      PlaylistDetail.new,
      retry: kNoAsyncNotifierRetry,
    );

class PlaylistDetail extends AsyncNotifier<PlaylistDto>
    with AsyncNotifierDisposeGuardMixin<PlaylistDto> {
  PlaylistDetail(this.playlistId);

  final int playlistId;

  @override
  Future<PlaylistDto> build() async {
    attachDisposeGuard();
    return ref
        .read(playlistsApiProvider)
        .getPlaylistDetail(playlistId: playlistId);
  }

  /// 保留态刷新：不切 loading；失败置 [AsyncError] 由 UI 兜底展示。
  Future<void> refresh() async {
    try {
      final playlist = await ref
          .read(playlistsApiProvider)
          .getPlaylistDetail(playlistId: playlistId);
      if (isDisposed) return;
      state = AsyncData(playlist);
    } catch (error, stack) {
      if (isDisposed) return;
      state = AsyncError(error, stack);
    }
  }

  /// 编辑成功后由详情页就地更新，避免重新请求。
  void applyUpdated(PlaylistDto playlist) {
    if (isDisposed) return;
    state = AsyncData(playlist);
  }
}

/// 详情加载错误文案：`404` / `playlist_not_found` 返回「未找到该播放列表」，其余通用文案。
String playlistDetailErrorMessage(
  Object error, {
  required AppLocalizations l10n,
}) {
  if (error is ApiException &&
      (error.statusCode == 404 || error.error?.code == 'playlist_not_found')) {
    return l10n.playlistNotFound;
  }
  return l10n.playlistDetailLoadFailed;
}

/// 按 `kind` 查找系统播放列表（收藏 / 最近播放）；尚未创建时返回 null。
final systemPlaylistProvider = FutureProvider.autoDispose
    .family<PlaylistDto?, String>((ref, kind) async {
      final playlists = await ref
          .watch(playlistsApiProvider)
          .getPlaylists(includeSystem: true);
      for (final playlist in playlists) {
        if (playlist.kind == kind) {
          return playlist;
        }
      }
      return null;
    });
