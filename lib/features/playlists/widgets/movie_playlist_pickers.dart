import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_dialogs.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_membership_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_target_picker.dart';

CollectionEditorPresentation _editorPresentation(bool isDrawer) => isDrawer
    ? CollectionEditorPresentation.drawer
    : CollectionEditorPresentation.dialog;

/// 单部影片勾选所属播放列表（即时增删）。
Future<void> showMoviePlaylistPickerDialog(
  BuildContext context, {
  required String movieNumber,
  List<MoviePlaylistSummaryDto>? initialPlaylists,
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.dialog,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionMembershipDialog<PlaylistDto>(
    context: context,
    variant: presentation,
    config: CollectionMembershipConfig<PlaylistDto>(
      copy: CollectionMembershipCopy(
        searchHint: l10n.playlistSearchHint,
        createLabel: l10n.playlistCreateTitle,
        emptyMessage: l10n.playlistEmpty,
        noMatchMessage: l10n.playlistNoMatch,
        loadErrorFallback: l10n.playlistPickerLoadFailed,
        addErrorFallback: l10n.playlistAddFailed,
        removeErrorFallback: l10n.playlistRemoveFailed,
      ),
      loadCollections: (ref) => ref.read(playlistTargetsProvider.future),
      loadSelectedIds: (ref) async {
        if (initialPlaylists != null) {
          return initialPlaylists.map((playlist) => playlist.id).toSet();
        }
        final detail = await ref
            .read(moviesApiProvider)
            .getMovieDetail(movieNumber: movieNumber);
        return detail.playlists.map((playlist) => playlist.id).toSet();
      },
      add: (ref, playlistId) => ref
          .read(playlistsApiProvider)
          .addMovieToPlaylist(playlistId: playlistId, movieNumber: movieNumber),
      remove: (ref, playlistId) => ref
          .read(playlistsApiProvider)
          .removeMovieFromPlaylist(
            playlistId: playlistId,
            movieNumber: movieNumber,
          ),
      createCollection: (context, ref) => showPlaylistEditor(
        context,
        presentation: _editorPresentation(
          AppAdaptiveModalShellScope.maybeIsDrawer(context),
        ),
      ),
      idOf: (playlist) => playlist.id,
      nameOf: (playlist) => playlist.name,
      trailingTextOf: (playlist) =>
          l10n.playlistMovieCountShort(playlist.movieCount),
      blockWhileUpdating: false,
    ),
  );
}

/// 为多选影片选择一个目标播放列表；取消返回 `null`，实际批量写入由调用方执行。
Future<PlaylistDto?> showMoviePlaylistTargetPicker(
  BuildContext context, {
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.auto,
  int? excludedPlaylistId,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionTargetPicker<PlaylistDto>(
    context: context,
    variant: presentation,
    watchCollections: (ref) => ref.watch(playlistTargetsProvider),
    idOf: (playlist) => playlist.id,
    nameOf: (playlist) => playlist.name,
    countTextOf: (playlist) =>
        l10n.playlistMovieCountShort(playlist.movieCount),
    excludedCollectionId: excludedPlaylistId,
    searchHint: l10n.moviePlaylistTargetSearchHint,
    emptyMessage: l10n.moviePlaylistTargetEmpty,
    noMatchMessage: l10n.moviePlaylistTargetNoMatch,
    createAndAddLabel: l10n.moviePlaylistTargetCreateAndAdd,
    onCreate: (context, isDrawer) => showPlaylistEditor(
      context,
      presentation: _editorPresentation(isDrawer),
    ),
  );
}
