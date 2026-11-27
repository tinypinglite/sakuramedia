import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/collection_filmstrip_controller.dart';
import 'package:sakuramedia/features/player/widgets/collection_playback_page_mixin.dart';
import 'package:sakuramedia/features/player/widgets/episode_selector_overlay.dart';
import 'package:sakuramedia/features/player/widgets/merged_position_indicator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/shared/presentation/providers/merged_playback_factory_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';

/// 影片多段合并连续播放页（桌面 / 移动双端共用）。
class MovieMergedPlayPage extends ConsumerStatefulWidget {
  const MovieMergedPlayPage({
    super.key,
    required this.movieNumber,
    required this.libraryId,
    this.mediaIds,
    required this.fallbackPath,
    this.mobile = false,
  });

  final String movieNumber;
  final int libraryId;
  final List<int>? mediaIds;
  final String fallbackPath;
  final bool mobile;

  @override
  ConsumerState<MovieMergedPlayPage> createState() =>
      _MovieMergedPlayPageState();
}

class _MovieMergedPlayPageState extends ConsumerState<MovieMergedPlayPage>
    with CollectionPlaybackPageMixin<MovieMergedPlayPage> {
  final _videoKey = GlobalKey<VideoState>();
  List<MovieMediaItemDto> _medias = const <MovieMediaItemDto>[];
  bool _isLoading = true;
  String? _errorMessage;

  String get _imageSearchRoutePath =>
      widget.mobile ? mobileImageSearchPath : desktopImageSearchPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    disposePlayback();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final mediaApi = ref.read(mediaApiProvider);
      final baseUrl = ref.read(sessionStoreProvider).baseUrl;
      final movie = await ref
          .read(moviesApiProvider)
          .getMovieDetail(movieNumber: widget.movieNumber);
      if (!mounted) return;
      final selectedMediaIds = widget.mediaIds;
      final medias = selectedMediaIds == null
          ? null
          : _selectedMedia(movie, selectedMediaIds);
      if (medias == null || medias.length < 2) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _isLoading = false;
          _errorMessage = medias == null
              ? l10n.moviePageMergedSelectionUnavailable
              : l10n.moviePageMergedNotEnoughSegments;
        });
        return;
      }
      final playlist = Playlist([
        for (final media in medias)
          Media(
            resolveMediaUrl(rawUrl: media.playUrl, baseUrl: baseUrl)!,
            extras: playbackExtrasForProvider(media.providerKey),
            httpHeaders: playbackHttpHeadersForProvider(media.providerKey),
          ),
      ]);
      final playback = ref.read(mergedPlaybackFactoryProvider)();
      final frames = CollectionFilmstripController(
        episodeCount: medias.length,
        frameLoader: (index) async => mapMediaThumbnailsToEpisodeFrames(
          await mediaApi.getMediaThumbnails(mediaId: medias[index].mediaId),
        ),
      );
      setState(() {
        _medias = medias;
        attachPlayback(
          player: playback.player,
          videoController: playback.videoController,
          filmstrip: frames,
          startIndex: 0,
          episodeDurationsSeconds: medias
              .map((media) => media.durationSeconds)
              .toList(),
        );
        _isLoading = false;
      });
      unawaited(frames.start(priorityEpisode: 0));
      await playback.player.open(playlist);
    } catch (error) {
      if (!mounted) return;
      disposePlayback();
      player = null;
      videoController = null;
      filmstrip = null;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.moviePageMergedLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  List<MovieMediaItemDto>? _selectedMedia(
    MovieDetailDto movie,
    List<int> mediaIds,
  ) {
    if (mediaIds.length < 2 || mediaIds.toSet().length != mediaIds.length) {
      return null;
    }
    final byId = <int, MovieMediaItemDto>{
      for (final media in movie.mediaItems) media.mediaId: media,
    };
    final selected = <MovieMediaItemDto>[];
    for (final mediaId in mediaIds) {
      final media = byId[mediaId];
      if (media == null ||
          media.libraryId != widget.libraryId ||
          !media.valid ||
          !media.hasPlayableUrl) {
        return null;
      }
      selected.add(media);
    }
    return selected;
  }

  Future<void> _showThumbnailActions(int index, Offset globalPosition) async {
    final thumbnails = filmstrip!.thumbnails;
    if (index < 0 || index >= thumbnails.length) return;
    final thumbnail = thumbnails[index];
    await showPlayerThumbnailActionMenu(
      context: context,
      ref: ref,
      thumbnail: thumbnail,
      globalPosition: globalPosition,
      fileName:
          'movie_player_${widget.movieNumber}_${thumbnail.thumbnailId}.webp',
      imageSearchRoutePath: _imageSearchRoutePath,
      imageSearchFallbackPath: GoRouterState.of(context).uri.toString(),
      onPlay: () async {
        final targetIndex = filmstrip!.thumbnails.indexWhere(
          (frame) =>
              frame.mediaId == thumbnail.mediaId &&
              frame.thumbnailId == thumbnail.thumbnailId,
        );
        if (targetIndex < 0) return;
        seekToFrame(targetIndex);
        await player?.play();
      },
    );
  }

  void _handleBack() =>
      popPlayerRoute(context, fallbackPath: widget.fallbackPath);

  Future<void> _showEpisodes() async {
    if (isEpisodePanelOpen) return;
    isEpisodePanelOpen = true;
    try {
      await showAnchoredEpisodeSelectorDialog(
        context: context,
        videoKey: _videoKey,
        player: player!,
        itemCount: () => _medias.length,
        currentIndex: () => player!.state.playlist.index,
        titleBuilder: (panelContext) => AppLocalizations.of(
          panelContext,
        ).moviePageEpisodePickerTitle(_medias.length),
        itemBuilder: (panelContext, index) => ListTile(
          key: Key('movie-merged-episode-$index'),
          selected: index == player!.state.playlist.index,
          leading: Text('${index + 1}'),
          title: Text(
            _medias[index].fileName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () {
            Navigator.of(panelContext).pop();
            unawaited(jumpTo(index));
          },
        ),
      );
    } finally {
      isEpisodePanelOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlayerPageShell(
      mobile: widget.mobile,
      onBack: _handleBack,
      builder: (context, orientationLock, _, _) =>
          _buildBody(context, orientationLock),
    );
  }

  Widget _buildBody(
    BuildContext context,
    PlayerOrientationLock? orientationLock,
  ) {
    if (_isLoading || _errorMessage != null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: _isLoading
            ? const MoviePlayerLoadingState()
            : MoviePlayerErrorState(message: _errorMessage!, onRetry: _load),
      );
    }
    return PlayerSplitLayout.collection(
      keyPrefix: 'movie-merged',
      collapsible: true,
      panelAvailable: filmstrip != null,
      collapseWhenPortrait: widget.mobile,
      left: PlayerAppFullscreenDoubleTap(
        enabled: !widget.mobile,
        child: ThemedVideoPlayer(
          videoKey: _videoKey,
          videoController: videoController!,
          useTouchOptimizedControls: widget.mobile,
          guardInitialSeek: true,
          disableNativeFullscreen: true,
          orientationLock: orientationLock,
          reservePanelToggleSpace: true,
          playbackSessionKey: _medias[currentIndex].mediaId,
          displaySeekBar: false,
          topControls: [
            ...buildMoviePlayerTopControls(
              movieNumber: '',
              onBackPressed: _handleBack,
            ),
            Expanded(
              child: StreamBuilder<Playlist>(
                stream: player!.stream.playlist,
                builder: (context, _) => Text(
                  '${widget.movieNumber} · ${_medias[player!.state.playlist.index].fileName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.body.copyWith(
                    color: context.appTextPalette.onMedia,
                  ),
                ),
              ),
            ),
            if (orientationLock != null)
              MoviePlayerOrientationLockButton(lock: orientationLock),
          ],
          bottomControls: buildCollectionPlayBottomControls(
            useTouchOptimizedControls: widget.mobile,
            onOpenEpisodes: _showEpisodes,
            progressIndicator: MergedPositionIndicator(
              player: player!,
              episodeDurationsSeconds: episodeDurationsSeconds,
              onSeekGlobalSeconds: seekToGlobalSeconds,
            ),
          ),
        ),
      ),
      right: buildFilmstripPanel(
        onThumbnailMenuRequested: _showThumbnailActions,
      ),
    );
  }
}
