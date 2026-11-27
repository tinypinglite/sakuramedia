import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/collection_filmstrip_controller.dart';
import 'package:sakuramedia/features/player/widgets/collection_playback_page_mixin.dart';
import 'package:sakuramedia/features/player/widgets/episode_selector_overlay.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/merged_position_indicator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/shared/presentation/collection_playback_handoff.dart';
import 'package:sakuramedia/features/shared/presentation/providers/merged_playback_factory_provider.dart';
import 'package:sakuramedia/features/videos/data/dto/video_item_list_item_dto.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/presentation/video_display_title.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/video_collection_episode_actions.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/domain/media/movie_media_thumbnail_grid.dart';

/// 视频合集连播页（桌面 / 移动双端共用）。
class VideoCollectionPlayPage extends ConsumerStatefulWidget {
  const VideoCollectionPlayPage({
    super.key,
    required this.collectionId,
    this.startIndex = 0,
    this.sort,
    this.mobile = false,
  });

  final int collectionId;
  final int startIndex;
  final String? sort;
  final bool mobile;

  @override
  ConsumerState<VideoCollectionPlayPage> createState() =>
      _VideoCollectionPlayPageState();
}

class _VideoCollectionPlayPageState
    extends ConsumerState<VideoCollectionPlayPage>
    with CollectionPlaybackPageMixin<VideoCollectionPlayPage> {
  List<VideoItemListItemDto> _videos = const <VideoItemListItemDto>[];
  List<String> _playUrls = <String>[];
  List<String?> _playProviderKeys = <String?>[];
  final _queueRevision = ValueNotifier<int>(0);
  final _videoKey = GlobalKey<VideoState>();
  OverlayEntry? _playerOverlayEntry;
  PlayerOrientationLock? _orientationLock;
  VoidCallback? _exitAppFullscreen;
  int? _mutatingVideoId;
  bool _episodeActionsOpen = false;
  MediaPlaybackInfoController? _playbackInfoController;
  bool _isLoading = true;
  String? _errorMessage;

  String get _imageSearchRoutePath =>
      widget.mobile ? mobileImageSearchPath : desktopImageSearchPath;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.startIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _playerOverlayEntry?.remove();
    _playerOverlayEntry?.dispose();
    _queueRevision.dispose();
    _playbackInfoController?.dispose();
    disposePlayback();
    super.dispose();
  }

  Future<void> _load() async {
    final l10n = AppLocalizations.of(context);
    final handoff = ref.read(collectionPlaybackHandoffProvider);
    final collectionsApi = ref.read(videoCollectionsApiProvider);
    final mediaApi = ref.read(mediaApiProvider);
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    try {
      final items =
          handoff.takeVideoItems(
            collectionId: widget.collectionId,
            sort: widget.sort,
          ) ??
          await collectionsApi.getAllCollectionItems(
            collectionId: widget.collectionId,
            sort: widget.sort,
            includePlayUrl: true,
          );
      final playUrls = <String>[];
      final playProviderKeys = <String?>[];
      final playableVideos = <VideoItemListItemDto>[];
      final playableFirstMediaIds = <int?>[];
      final playableDurations = <int>[];
      var resolvedStartIndex = 0;
      for (var i = 0; i < items.length; i++) {
        if (i == widget.startIndex) {
          resolvedStartIndex = playUrls.length;
        }
        final rawUrl = items[i].playUrl;
        if (rawUrl == null || rawUrl.isEmpty) continue;
        final playUrl = resolveMediaUrl(rawUrl: rawUrl, baseUrl: baseUrl);
        if (playUrl == null || playUrl.isEmpty) continue;
        playUrls.add(playUrl);
        playProviderKeys.add(items[i].playProviderKey);
        playableVideos.add(items[i].video);
        playableFirstMediaIds.add(items[i].firstMediaId);
        playableDurations.add(items[i].video.durationSeconds);
      }
      if (!mounted) return;
      if (playUrls.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = l10n.videoCollectionNoPlayable;
        });
        return;
      }
      final startIndex = resolvedStartIndex.clamp(0, playUrls.length - 1);
      final playback = ref.read(mergedPlaybackFactoryProvider)();
      final firstMediaIds = List<int?>.unmodifiable(playableFirstMediaIds);
      final filmstrip = CollectionFilmstripController(
        episodeCount: firstMediaIds.length,
        frameLoader: (episodeIndex) async {
          final mediaId = firstMediaIds[episodeIndex];
          if (mediaId == null) {
            return const <
              ({
                int offsetSeconds,
                MovieImageDto image,
                int mediaId,
                int thumbnailId,
                int? width,
                int? height,
              })
            >[];
          }
          final thumbnails = await mediaApi.getMediaThumbnails(
            mediaId: mediaId,
          );
          return mapMediaThumbnailsToEpisodeFrames(thumbnails);
        },
      );
      final playbackInfoController = MediaPlaybackInfoController(
        player: playback.player,
        readApiClient: () => ref.read(apiClientProvider),
        l10n: AppLocalizations.of(context),
      );
      setState(() {
        _videos = playableVideos;
        _playUrls = playUrls;
        _playProviderKeys = playProviderKeys;
        _playbackInfoController?.dispose();
        _playbackInfoController = playbackInfoController;
        attachPlayback(
          player: playback.player,
          videoController: playback.videoController,
          filmstrip: filmstrip,
          startIndex: startIndex,
          episodeDurationsSeconds: List<int>.unmodifiable(playableDurations),
        );
        _isLoading = false;
      });
      unawaited(filmstrip.start(priorityEpisode: startIndex));
      await _openPlaylist(playback.player, startIndex);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.videoCollectionsLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  Future<void> _openPlaylist(Player activePlayer, int index) async {
    if (index < 0 || index >= _playUrls.length) return;
    final sourceUrl = _playUrls[index];
    try {
      await activePlayer.open(
        Playlist(<Media>[
          for (var i = 0; i < _playUrls.length; i++)
            Media(
              withPlaybackAttemptId(_playUrls[i]),
              extras: playbackExtrasForProvider(_playProviderKeys[i]),
              httpHeaders: playbackHttpHeadersForProvider(_playProviderKeys[i]),
            ),
        ], index: index),
      );
    } catch (error) {
      if (index >= _playUrls.length || _playUrls[index] != sourceUrl) return;
      if (!mounted) return;
      setState(() {
        _errorMessage = apiErrorMessage(
          error,
          fallback: AppLocalizations.of(context).videoCollectionsLoadFailed,
          l10n: AppLocalizations.of(context),
        );
      });
    }
  }

  Future<void> _showEpisodes() async {
    if (isEpisodePanelOpen || _videos.isEmpty) return;
    isEpisodePanelOpen = true;
    try {
      await showAnchoredEpisodeSelectorDialog(
        context: context,
        videoKey: _videoKey,
        player: player!,
        revisionListenable: _queueRevision,
        itemCount: () => _videos.length,
        currentIndex: () => currentIndex,
        titleBuilder: (panelContext) => AppLocalizations.of(
          panelContext,
        ).videoEpisodePanelTitle(_videos.length),
        itemBuilder: _buildEpisodeItem,
      );
    } finally {
      isEpisodePanelOpen = false;
    }
  }

  Widget _buildEpisodeItem(BuildContext panelContext, int index) {
    final video = _videos[index];
    return VideoEpisodeQueueItem(
      key: ValueKey(video.id),
      video: video,
      index: index,
      isCurrent: index == currentIndex,
      isBusy: _mutatingVideoId == video.id,
      onPlay: _mutatingVideoId != null
          ? null
          : () {
              Navigator.of(panelContext).pop();
              jumpTo(index);
            },
      onContextActions: _mutatingVideoId != null
          ? null
          : (position) => _showEpisodeActions(
              panelContext,
              video,
              position,
              AppMenuPresentation.popup,
            ),
      onMoreActions: _mutatingVideoId != null
          ? null
          : (position) => _showEpisodeActions(
              panelContext,
              video,
              position,
              widget.mobile
                  ? AppMenuPresentation.bottomDrawer
                  : AppMenuPresentation.popup,
            ),
    );
  }

  Future<void> _showEpisodeActions(
    BuildContext panelContext,
    VideoItemListItemDto video,
    Offset position,
    AppMenuPresentation presentation,
  ) async {
    if (_episodeActionsOpen || _mutatingVideoId != null) return;
    _episodeActionsOpen = true;
    final l10n = AppLocalizations.of(panelContext);
    try {
      final action = await showVideoCollectionEpisodeActions(
        context: panelContext,
        title: video.displayTitle(l10n),
        presentation: presentation,
        position: position,
      );
      if (!mounted || !panelContext.mounted || action == null) return;
      if (action == VideoCollectionEpisodeAction.delete) {
        await showVideoEpisodeDeleteConfirmation(
          context: panelContext,
          title: video.displayTitle(l10n),
          onConfirm: () => _removeEpisode(video.id, deleteMedia: true),
        );
      } else {
        try {
          await _removeEpisode(video.id, deleteMedia: false);
        } catch (error) {
          if (mounted) {
            showToast(
              apiErrorMessage(
                error,
                fallback: l10n.videoRemoveFailed,
                l10n: l10n,
              ),
              tone: AppToastTone.error,
            );
          }
        }
      }
    } finally {
      _episodeActionsOpen = false;
      if (mounted && _videos.isEmpty && panelContext.mounted) {
        Navigator.of(panelContext).pop();
        await _videoKey.currentState?.exitFullscreen();
        _exitAppFullscreen?.call();
      }
    }
  }

  Future<void> _removeEpisode(int videoId, {required bool deleteMedia}) async {
    final l10n = AppLocalizations.of(context);
    final index = _videos.indexWhere((video) => video.id == videoId);
    if (index < 0 || _mutatingVideoId != null) return;
    final videosApi = ref.read(videosApiProvider);
    final collectionsApi = ref.read(videoCollectionsApiProvider);
    final broadcaster = ref.read(videoMutationEventsProvider.notifier);
    var committed = false;
    _mutatingVideoId = videoId;
    _queueRevision.value++;
    try {
      await removePlaybackEpisode(
        index,
        deleteMedia: deleteMedia,
        persist: () => deleteMedia
            ? videosApi.deleteVideo(videoId)
            : collectionsApi.removeVideoFromCollection(
                collectionId: widget.collectionId,
                videoItemId: videoId,
              ),
        onRemoved: () {
          committed = true;
          if (deleteMedia) {
            broadcaster.reportDeleted(videoId);
          } else {
            broadcaster.reportCollectionMembershipChanged(
              videoId: videoId,
              collectionId: widget.collectionId,
              removedFromCollection: true,
            );
          }
          if (!mounted) return;
          _videos.removeAt(index);
          _playUrls.removeAt(index);
          _playProviderKeys.removeAt(index);
        },
      );
      if (mounted) {
        showToast(
          deleteMedia ? l10n.videoEpisodeDeleted : l10n.videoEpisodeRemoved,
          tone: AppToastTone.success,
        );
      }
    } catch (error) {
      if (!committed) rethrow;
      if (mounted) {
        await player?.stop();
        _errorMessage = l10n.videoEpisodeQueueUpdateFailed;
        showToast(_errorMessage!, tone: AppToastTone.error);
      }
    } finally {
      _mutatingVideoId = null;
      if (mounted) {
        setState(() {});
        _queueRevision.value++;
      }
    }
  }

  void _handleBack() => popPlayerRoute(context);

  String _currentVideoTitle() {
    final l10n = AppLocalizations.of(context);
    if (currentIndex < 0 || currentIndex >= _videos.length) {
      return l10n.videoContinuousPlayback;
    }
    return _videos[currentIndex].displayTitle(l10n);
  }

  Future<void> _showThumbnailActions(int index, Offset globalPosition) async {
    final thumbnails =
        filmstrip?.thumbnails ?? const <MovieMediaThumbnailDto>[];
    if (index < 0 || index >= thumbnails.length) return;
    final thumbnail = thumbnails[index];
    await showPlayerThumbnailActionMenu(
      context: context,
      ref: ref,
      thumbnail: thumbnail,
      globalPosition: globalPosition,
      fileName:
          'video_collection_${widget.collectionId}_${thumbnail.thumbnailId}.webp',
      imageSearchRoutePath: _imageSearchRoutePath,
      isStillValid: () =>
          _mutatingVideoId == null &&
          (filmstrip?.thumbnails.any(
                (frame) =>
                    frame.mediaId == thumbnail.mediaId &&
                    frame.thumbnailId == thumbnail.thumbnailId,
              ) ??
              false),
      onPlay: () async {
        seekToFrame(index);
        await player?.play();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PlayerPageShell(
      mobile: widget.mobile,
      onBack: _handleBack,
      builder: (context, orientationLock, _, exitAppFullscreen) {
        _orientationLock = orientationLock;
        _exitAppFullscreen = exitAppFullscreen;
        return _buildBody(context);
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: const Center(
          child: VideoLoadingIndicator(
            key: Key('video-collection-play-loading'),
          ),
        ),
      );
    }
    if (_errorMessage != null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: Center(
          child: AppErrorState(
            title: AppLocalizations.of(context).videoLoadFailed,
            message: _errorMessage!,
          ),
        ),
      );
    }
    final videoController = this.videoController;
    if (videoController == null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: const Center(child: VideoLoadingIndicator()),
      );
    }
    _playerOverlayEntry ??= OverlayEntry(
      builder: (overlayContext) => Positioned.fill(
        child: PlayerAppFullscreenDoubleTap(
          enabled: !widget.mobile,
          child: _buildPlayerSurface(overlayContext, videoController),
        ),
      ),
    );
    _playerOverlayEntry!.markNeedsBuild();
    return PlayerSplitLayout.collection(
      keyPrefix: 'video-collection',
      collapsible: true,
      panelAvailable: filmstrip != null,
      collapseWhenPortrait: widget.mobile,
      left: Stack(
        fit: StackFit.expand,
        children: [
          Overlay(initialEntries: [_playerOverlayEntry!]),
          if (_videos.isEmpty)
            ColoredBox(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppEmptyState(
                      message: AppLocalizations.of(
                        context,
                      ).videoCollectionEmptyPlayable,
                    ),
                    SizedBox(height: context.appSpacing.lg),
                    AppButton(
                      label: AppLocalizations.of(context).videoBackToCollection,
                      onPressed: _handleBack,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      right: buildFilmstripPanel(
        onThumbnailMenuRequested: _showThumbnailActions,
        layout: ThumbnailGridLayout.staggered,
      ),
    );
  }

  Widget _buildPlayerSurface(
    BuildContext context,
    VideoController videoController,
  ) {
    final playbackInfoController = _playbackInfoController!;
    final orientationLock = _orientationLock;
    final progressIndicator = ValueListenableBuilder<int>(
      valueListenable: _queueRevision,
      builder: (_, _, _) => MergedPositionIndicator(
        player: player!,
        episodeDurationsSeconds: episodeDurationsSeconds,
        onSeekGlobalSeconds: seekToGlobalSeconds,
      ),
    );
    return ThemedVideoPlayer(
      videoController: videoController,
      useTouchOptimizedControls: widget.mobile,
      guardInitialSeek: true,
      disableNativeFullscreen: true,
      playbackSessionKey: _videos.isEmpty
          ? null
          : _videos[currentIndex.clamp(0, _videos.length - 1)].id,
      videoKey: _videoKey,
      displaySeekBar: false,
      reservePanelToggleSpace: true,
      orientationLock: orientationLock,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: '',
          onBackPressed: _handleBack,
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: _queueRevision,
            builder: (_, _, _) => StreamBuilder<Playlist>(
              stream: player!.stream.playlist,
              builder: (_, _) => Text(
                _currentVideoTitle(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.body.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
            ),
          ),
        ),
        Builder(
          builder: (buttonContext) => MoviePlayerInfoButton(
            onPressed: () => playbackInfoController.showLocal(buttonContext),
          ),
        ),
        if (orientationLock != null)
          MoviePlayerOrientationLockButton(lock: orientationLock),
      ],
      bottomControls: buildCollectionPlayBottomControls(
        useTouchOptimizedControls: widget.mobile,
        onOpenEpisodes: _showEpisodes,
        progressIndicator: progressIndicator,
      ),
    );
  }
}
