import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/clips/data/dto/media_clip_dto.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/collection_episode_queue_item.dart';
import 'package:sakuramedia/features/player/widgets/collection_filmstrip_controller.dart';
import 'package:sakuramedia/features/player/widgets/collection_playback_page_mixin.dart';
import 'package:sakuramedia/features/player/widgets/episode_selector_overlay.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/merged_position_indicator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/shared/presentation/collection_playback_handoff.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 切片合集连播页（桌面 / 移动双端共用）。
class ClipCollectionPlayPage extends ConsumerStatefulWidget {
  const ClipCollectionPlayPage({
    super.key,
    required this.collectionId,
    this.startIndex = 0,
    this.mobile = false,
  });

  final int collectionId;
  final int startIndex;
  final bool mobile;

  @override
  ConsumerState<ClipCollectionPlayPage> createState() =>
      _ClipCollectionPlayPageState();
}

class _ClipCollectionPlayPageState extends ConsumerState<ClipCollectionPlayPage>
    with CollectionPlaybackPageMixin<ClipCollectionPlayPage> {
  List<MediaClipDto> _clips = const <MediaClipDto>[];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.startIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    disposePlayback();
    super.dispose();
  }

  Future<void> _load() async {
    final handoff = ref.read(collectionPlaybackHandoffProvider);
    final api = ref.read(clipCollectionsApiProvider);
    final clipsApi = ref.read(clipsApiProvider);
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    try {
      final clips =
          handoff.takeClips(collectionId: widget.collectionId) ??
          await api.getAllCollectionClips(
            collectionId: widget.collectionId,
            pageSize: 50,
          );
      final medias = <Media>[];
      final playableClips = <MediaClipDto>[];
      final playableDurations = <int>[];
      var resolvedStartIndex = 0;
      for (var i = 0; i < clips.length; i++) {
        if (i == widget.startIndex) {
          resolvedStartIndex = medias.length;
        }
        final clip = clips[i];
        final url = resolveMediaUrl(rawUrl: clip.streamUrl, baseUrl: baseUrl);
        if (url == null || url.isEmpty) continue;
        medias.add(Media(url));
        playableClips.add(clip);
        playableDurations.add(clip.durationSeconds);
      }
      if (!mounted) return;
      if (medias.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = AppLocalizations.of(
            context,
          ).clipCollectionNoPlayableClips;
        });
        return;
      }
      final startIndex = resolvedStartIndex.clamp(0, medias.length - 1);
      final playback = createManagedVideoPlayback();
      final clipIds = playableClips
          .map((clip) => clip.clipId)
          .toList(growable: false);
      final filmstrip = CollectionFilmstripController(
        episodeCount: clipIds.length,
        frameLoader: (episodeIndex) async {
          final thumbnails = await clipsApi.getClipThumbnails(
            clipId: clipIds[episodeIndex],
          );
          return [
            for (final thumbnail in thumbnails)
              (
                offsetSeconds: thumbnail.offsetSeconds,
                image: thumbnail.image,
                mediaId: 0,
                thumbnailId: 0,
                width: null,
                height: null,
              ),
          ];
        },
      );
      setState(() {
        _clips = playableClips;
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
      await playback.player.open(Playlist(medias, index: startIndex));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: AppLocalizations.of(context).clipCollectionPlayLoadFailed,
          l10n: AppLocalizations.of(context),
        );
      });
    }
  }

  void _handleBack() => popPlayerRoute(context);

  void _retryLoad() {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    unawaited(_load());
  }

  String _currentClipTitle() {
    final l10n = AppLocalizations.of(context);
    if (currentIndex < 0 || currentIndex >= _clips.length) {
      return l10n.clipCollectionContinuousPlay;
    }
    return _clips[currentIndex].displayTitle(l10n);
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
    if (_isLoading) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: const Center(
          child: VideoLoadingIndicator(
            key: Key('clip-collection-play-loading'),
          ),
        ),
      );
    }
    if (_errorMessage != null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: Center(
          child: AppErrorState(
            title: AppLocalizations.of(context).clipCollectionPlayLoadFailed,
            message: _errorMessage!,
            retryKey: const Key('clip-collection-play-error-retry'),
            onRetry: _retryLoad,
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
    return PlayerSplitLayout.collection(
      keyPrefix: 'clip-collection',
      collapsible: true,
      panelAvailable: filmstrip != null,
      collapseWhenPortrait: widget.mobile,
      left: Stack(
        children: [
          Positioned.fill(
            child: PlayerAppFullscreenDoubleTap(
              enabled: !widget.mobile,
              child: _buildPlayerSurface(
                context,
                videoController,
                orientationLock,
              ),
            ),
          ),
          EpisodeSelectorOverlay(
            isOpen: isEpisodePanelOpen,
            itemCount: _clips.length,
            currentIndex: currentIndex,
            title: AppLocalizations.of(
              context,
            ).clipCollectionEpisodePanelTitle(_clips.length),
            onClose: closeEpisodePanel,
            itemBuilder: (context, index) {
              final clip = _clips[index];
              return CollectionEpisodeQueueItem(
                itemKey: Key('clip-collection-play-queue-item-$index'),
                coverUrl: clip.coverImage?.origin,
                coverStyle: CollectionQueueCoverStyle.cover,
                title: clip.displayTitle(AppLocalizations.of(context)),
                subtitle: formatMediaTimecode(clip.durationSeconds),
                isCurrent: index == currentIndex,
                onTap: () {
                  closeEpisodePanel();
                  jumpTo(index);
                },
              );
            },
          ),
        ],
      ),
      right: buildFilmstripPanel(),
    );
  }

  Widget _buildPlayerSurface(
    BuildContext context,
    VideoController videoController,
    PlayerOrientationLock? orientationLock,
  ) {
    final progressIndicator = MergedPositionIndicator(
      player: player!,
      episodeDurationsSeconds: episodeDurationsSeconds,
      onSeekGlobalSeconds: seekToGlobalSeconds,
    );
    return ThemedVideoPlayer(
      videoController: videoController,
      useTouchOptimizedControls: widget.mobile,
      videoKey: const Key('clip-collection-play-video'),
      displaySeekBar: false,
      disableNativeFullscreen: true,
      reservePanelToggleSpace: true,
      orientationLock: orientationLock,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: _currentClipTitle(),
          onBackPressed: _handleBack,
          trailingControls: <Widget>[
            MediaPlaybackInfoButton(player: videoController.player),
          ],
          orientationLock: orientationLock,
        ),
      ],
      bottomControls: buildCollectionPlayBottomControls(
        useTouchOptimizedControls: widget.mobile,
        onOpenEpisodes: openEpisodePanel,
        progressIndicator: progressIndicator,
      ),
      fullscreenBottomControls: buildCollectionPlayBottomControls(
        useTouchOptimizedControls: widget.mobile,
        onOpenEpisodes: openEpisodePanel,
        includeEpisodeButton: false,
        progressIndicator: progressIndicator,
      ),
    );
  }
}
