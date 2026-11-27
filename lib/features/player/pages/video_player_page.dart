import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_playback_progress_controller.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/features/videos/presentation/video_display_title.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/player_viewport.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 独立视频播放页（桌面 / 移动双端共用）。
class VideoPlayerPage extends ConsumerStatefulWidget {
  const VideoPlayerPage({
    super.key,
    required this.videoId,
    this.initialTitle,
    this.fallbackPath,
    this.initialPositionSeconds,
    this.mobile = false,
  });

  final int videoId;
  final String? initialTitle;
  final String? fallbackPath;
  final int? initialPositionSeconds;
  final bool mobile;

  @override
  ConsumerState<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends ConsumerState<VideoPlayerPage> {
  final ValueNotifier<int?> _activeThumbnailIndex = ValueNotifier<int?>(null);

  late final MediaPlaybackProgressController _progressController;
  Player? _player;
  VideoController? _controller;
  MovieMediaItemDto? _media;
  List<MovieMediaThumbnailDto> _thumbnails = const <MovieMediaThumbnailDto>[];
  String _title = '';
  bool _isLoading = true;
  String? _errorMessage;
  bool _isThumbnailLoading = false;
  String? _thumbnailErrorMessage;
  bool _isThumbnailScrollLocked = true;
  bool _hasManualThumbnailColumnOverride = false;
  int? _thumbnailColumns;
  int _thumbnailRequestVersion = 0;
  Duration? _resumePosition;
  bool _isResumeDecisionPending = false;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<bool>? _playingSubscription;

  String get _imageSearchRoutePath =>
      widget.mobile ? mobileImageSearchPath : desktopImageSearchPath;

  @override
  void initState() {
    super.initState();
    _progressController = MediaPlaybackProgressController(
      reportProgress: ({required mediaId, required positionSeconds}) async {
        await ref
            .read(mediaApiProvider)
            .updateMediaProgress(
              mediaId: mediaId,
              positionSeconds: positionSeconds,
            );
      },
      resolveMediaId: () => _media?.mediaId,
      shouldDeferReport: () => _isResumeDecisionPending,
    );
    final initialTitle = widget.initialTitle?.trim();
    if (initialTitle != null && initialTitle.isNotEmpty) {
      _title = initialTitle;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _thumbnailRequestVersion++;
    _positionSubscription?.cancel();
    _playingSubscription?.cancel();
    unawaited(_progressController.flush());
    _progressController.dispose();
    _activeThumbnailIndex.dispose();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final videosApi = ref.read(videosApiProvider);
    final mediaApi = ref.read(mediaApiProvider);
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    try {
      final detail = await videosApi.getVideoDetail(videoId: widget.videoId);
      if (!mounted) return;
      final playable = _resolvePlayableMedia(detail.mediaItems, baseUrl);
      if (playable == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = AppLocalizations.of(context).videoNoPlayableMedia;
        });
        return;
      }

      final playback = createManagedVideoPlayback();
      _media = playable.media;
      _title = detail.displayTitle(AppLocalizations.of(context));
      _progressController.reset();
      final initialPositionSeconds = widget.initialPositionSeconds;
      if (initialPositionSeconds != null && initialPositionSeconds >= 0) {
        _resumePosition = null;
        _isResumeDecisionPending = false;
      } else {
        _resumePosition = resolvePlaybackResumePosition(
          storedPositionSeconds:
              playable.media.progress?.lastPositionSeconds ?? 0,
          durationSeconds: playable.media.durationSeconds,
        );
        _isResumeDecisionPending = _resumePosition != null;
      }
      _positionSubscription = playback.player.stream.position.listen(
        _handlePlaybackPosition,
      );
      _playingSubscription = playback.player.stream.playing.listen(
        _progressController.handlePlaybackPlayingChanged,
      );
      setState(() {
        _isLoading = false;
        _isThumbnailLoading = true;
        _player = playback.player;
        _controller = playback.videoController;
      });
      unawaited(_loadThumbnails(mediaApi, playable.media.mediaId));
      await _openMedia(
        playback.player,
        playable.url,
        providerKey: playable.media.providerKey,
      );
    } catch (error) {
      _showPlaybackError(error);
    }
  }

  Future<void> _openMedia(
    Player player,
    String url, {
    String? providerKey,
  }) async {
    try {
      await player.open(
        Media(
          withPlaybackAttemptId(url),
          extras: playbackExtrasForProvider(providerKey),
          httpHeaders: playbackHttpHeadersForProvider(providerKey),
        ),
      );
      final initialPositionSeconds = widget.initialPositionSeconds;
      if (initialPositionSeconds != null && initialPositionSeconds > 0) {
        await player.seek(Duration(seconds: initialPositionSeconds));
      }
    } catch (error) {
      _showPlaybackError(error);
    }
  }

  Future<void> _loadThumbnails(MediaApi mediaApi, int mediaId) async {
    final requestVersion = ++_thumbnailRequestVersion;
    if (mounted) {
      setState(() {
        _isThumbnailLoading = true;
        _thumbnailErrorMessage = null;
      });
    }
    try {
      final thumbnails = await mediaApi.getMediaThumbnails(mediaId: mediaId);
      if (!mounted || requestVersion != _thumbnailRequestVersion) return;
      setState(() {
        _thumbnails = thumbnails;
        _isThumbnailLoading = false;
      });
      _updateActiveThumbnailIndex();
    } catch (error) {
      if (!mounted || requestVersion != _thumbnailRequestVersion) return;
      setState(() {
        _thumbnails = const <MovieMediaThumbnailDto>[];
        _isThumbnailLoading = false;
        _thumbnailErrorMessage = apiErrorMessage(
          error,
          fallback: AppLocalizations.of(context).videoRetryLater,
          l10n: AppLocalizations.of(context),
        );
      });
      _setActiveThumbnailIndex(null);
    }
  }

  ({MovieMediaItemDto media, String url})? _resolvePlayableMedia(
    List<MovieMediaItemDto> mediaItems,
    String baseUrl,
  ) {
    for (final media in mediaItems) {
      if (!media.hasPlayableUrl) continue;
      final url = resolveMediaUrl(rawUrl: media.playUrl, baseUrl: baseUrl);
      if (url != null && url.isNotEmpty) {
        return (media: media, url: url);
      }
    }
    return null;
  }

  void _showPlaybackError(Object error) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _errorMessage = apiErrorMessage(
        error,
        fallback: AppLocalizations.of(context).videoLoadFailed,
        l10n: AppLocalizations.of(context),
      );
    });
  }

  void _handlePlaybackPosition(Duration position) {
    final previousSeconds = _progressController.currentPlaybackSeconds;
    _progressController.handlePlaybackPosition(position);
    if (previousSeconds != _progressController.currentPlaybackSeconds) {
      _updateActiveThumbnailIndex();
    }
  }

  void _resolveResumePrompt() {
    if (!_isResumeDecisionPending || !mounted) return;
    setState(() {
      _isResumeDecisionPending = false;
      _resumePosition = null;
    });
  }

  void _updateActiveThumbnailIndex() {
    _setActiveThumbnailIndex(
      resolveActiveThumbnailIndex(
        _thumbnails,
        _progressController.currentPlaybackSeconds,
      ),
    );
  }

  void _setActiveThumbnailIndex(int? index) {
    if (_activeThumbnailIndex.value != index) {
      _activeThumbnailIndex.value = index;
    }
  }

  void _handleThumbnailTap(int index) {
    if (index < 0 || index >= _thumbnails.length || _player == null) return;
    final seconds = _thumbnails[index].offsetSeconds;
    _progressController.setCurrentPlaybackSeconds(seconds);
    _setActiveThumbnailIndex(index);
    unawaited(_player!.seek(Duration(seconds: seconds)));
  }

  Future<void> _showThumbnailActions(int index, Offset globalPosition) async {
    if (index < 0 || index >= _thumbnails.length) return;
    final thumbnail = _thumbnails[index];
    await showPlayerThumbnailActionMenu(
      context: context,
      ref: ref,
      thumbnail: thumbnail,
      globalPosition: globalPosition,
      fileName: 'video_player_${widget.videoId}_${thumbnail.thumbnailId}.webp',
      imageSearchRoutePath: _imageSearchRoutePath,
      imageSearchFallbackPath: widget.fallbackPath,
      onPlay: () async {
        _handleThumbnailTap(index);
        await _player?.play();
      },
    );
  }

  void _handleBack() => popPlayerRoute(
    context,
    fallbackPath: widget.fallbackPath,
    allowNavigatorFallback: true,
  );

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
    if (_errorMessage != null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        backButtonKey: const Key('video-player-back-button'),
        child: Center(
          child: AppErrorState(
            title: AppLocalizations.of(context).videoLoadFailed,
            message: _errorMessage!,
          ),
        ),
      );
    }
    final controller = _controller;
    if (_isLoading || controller == null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        backButtonKey: const Key('video-player-back-button'),
        child: const Center(child: VideoLoadingIndicator()),
      );
    }

    return PlayerSplitLayout.collection(
      keyPrefix: 'video-single',
      collapsible: true,
      collapseWhenPortrait: widget.mobile,
      left: PlayerAppFullscreenDoubleTap(
        enabled: !widget.mobile,
        child: LayoutBuilder(
          builder: (context, constraints) => _buildPlayerSurface(
            context,
            controller,
            orientationLock: orientationLock,
            isPortrait: isPortraitPlayerViewport(constraints),
            compactTopControls: shouldUseCompactPlayerControls(
              constraints: constraints,
            ),
          ),
        ),
      ),
      right: _buildThumbnailPanel(),
    );
  }

  Widget _buildPlayerSurface(
    BuildContext context,
    VideoController videoController, {
    required PlayerOrientationLock? orientationLock,
    required bool isPortrait,
    required bool compactTopControls,
  }) {
    final l10n = AppLocalizations.of(context);
    final title = _title.trim();
    final compactBottomControls = isPortrait || compactTopControls;
    return ThemedVideoPlayer(
      videoController: videoController,
      useTouchOptimizedControls: widget.mobile,
      guardInitialSeek: true,
      disableNativeFullscreen: true,
      resumePosition: _resumePosition,
      onResumePromptResolved: _resolveResumePrompt,
      playbackSessionKey: widget.videoId,
      videoKey: const Key('video-player-video'),
      reservePanelToggleSpace: true,
      orientationLock: orientationLock,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: title.isEmpty ? l10n.videoFallbackTitle : title,
          onBackPressed: _handleBack,
          compact: compactTopControls,
          trailingControls: <Widget>[
            MediaPlaybackInfoButton(player: videoController.player),
          ],
          orientationLock: orientationLock,
        ),
      ],
      bottomControls: <Widget>[
        const MaterialPlayOrPauseButton(),
        if (!widget.mobile && !compactBottomControls)
          const MaterialDesktopVolumeButton(),
        const MaterialPositionIndicator(),
        const Spacer(),
        if (!widget.mobile) const PlayerAppFullscreenButton(),
      ],
    );
  }

  Widget _buildThumbnailPanel() {
    return ValueListenableBuilder<int?>(
      valueListenable: _activeThumbnailIndex,
      builder: (context, activeIndex, _) {
        return ThumbnailClipSelectionSection(
          thumbnails: _thumbnails,
          isLoading: _isThumbnailLoading,
          errorMessage: _thumbnailErrorMessage,
          columns: _thumbnailColumns,
          activeIndex: activeIndex,
          isScrollLocked: _isThumbnailScrollLocked,
          usesAutoColumns: !_hasManualThumbnailColumnOverride,
          onAutoColumnsResolved: (columns) {
            if (mounted &&
                !_hasManualThumbnailColumnOverride &&
                _thumbnailColumns != columns) {
              setState(() => _thumbnailColumns = columns);
            }
          },
          onColumnsChanged: (columns) => setState(() {
            _thumbnailColumns = columns;
            _hasManualThumbnailColumnOverride = true;
          }),
          onToggleScrollLock: () => setState(
            () => _isThumbnailScrollLocked = !_isThumbnailScrollLocked,
          ),
          onThumbnailTap: _handleThumbnailTap,
          onThumbnailMenuRequested: _showThumbnailActions,
          onRetry: () {
            final mediaId = _media?.mediaId;
            if (mediaId != null) {
              unawaited(_loadThumbnails(ref.read(mediaApiProvider), mediaId));
            }
          },
        );
      },
    );
  }
}
