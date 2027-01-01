import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_playback_progress_controller.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_video_fit_button.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/player/widgets/player_quick_actions.dart';
import 'package:sakuramedia/features/player/widgets/single_media_player_host.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/player_viewport.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';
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
  final PlayerQuickActionController _quickActions =
      PlayerQuickActionController();

  late final MediaPlaybackProgressController _progressController;
  Player? _player;
  MovieMediaItemDto? _media;
  List<MovieMediaThumbnailDto> _thumbnails = const <MovieMediaThumbnailDto>[];
  String _title = '';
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
    _title = widget.initialTitle?.trim() ?? '';
  }

  @override
  void dispose() {
    _thumbnailRequestVersion++;
    _positionSubscription?.cancel();
    _playingSubscription?.cancel();
    _progressController.flush();
    _progressController.dispose();
    _quickActions.dispose();
    _activeThumbnailIndex.dispose();
    super.dispose();
  }

  Future<SingleMediaPlaybackTarget?> _resolveTarget(
    BuildContext hostContext,
  ) async {
    final videosApi = ref.read(videosApiProvider);
    final mediaApi = ref.read(mediaApiProvider);
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    final detail = await videosApi.getVideoDetail(videoId: widget.videoId);
    if (!mounted || !hostContext.mounted) return null;
    final playable = _resolvePlayableMedia(detail.mediaItems, baseUrl);
    if (playable == null) return null;

    final l10n = AppLocalizations.of(hostContext);
    _media = playable.media;
    _title = detail.displayTitle(l10n);
    _progressController.reset();
    final initialPositionSeconds = widget.initialPositionSeconds;
    _resumePosition =
        (initialPositionSeconds != null && initialPositionSeconds >= 0)
        ? null
        : resolvePlaybackResumePosition(
            storedPositionSeconds:
                playable.media.progress?.lastPositionSeconds ?? 0,
            durationSeconds: playable.media.durationSeconds,
          );
    _isResumeDecisionPending = _resumePosition != null;
    _loadThumbnails(mediaApi, playable.media.mediaId);
    return SingleMediaPlaybackTarget(
      url: withPlaybackAttemptId(playable.url),
      providerKey: playable.media.providerKey,
      initialPositionSeconds: initialPositionSeconds,
    );
  }

  void _attachPlayer(Player player) {
    _player = player;
    _positionSubscription?.cancel();
    _playingSubscription?.cancel();
    _positionSubscription = player.stream.position.listen(
      _handlePlaybackPosition,
    );
    _playingSubscription = player.stream.playing.listen(
      _progressController.handlePlaybackPlayingChanged,
    );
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
      _activeThumbnailIndex.value = null;
    }
  }

  ({MovieMediaItemDto media, String url})? _resolvePlayableMedia(
    List<MovieMediaItemDto> mediaItems,
    String baseUrl,
  ) {
    for (final media in mediaItems) {
      if (!media.hasPlayableUrl) continue;
      final url = resolveMediaUrl(rawUrl: media.playUrl, baseUrl: baseUrl);
      if (url != null && url.isNotEmpty) return (media: media, url: url);
    }
    return null;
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
    _activeThumbnailIndex.value = resolveActiveThumbnailIndex(
      _thumbnails,
      _progressController.currentPlaybackSeconds,
    );
  }

  void _handleThumbnailTap(int index) {
    if (index < 0 || index >= _thumbnails.length || _player == null) return;
    final seconds = _thumbnails[index].offsetSeconds;
    _progressController.setCurrentPlaybackSeconds(seconds);
    _activeThumbnailIndex.value = index;
    _player!.seek(Duration(seconds: seconds));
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

  int _currentPlaybackSeconds() {
    final liveSeconds = _player?.state.position.inSeconds ?? 0;
    if (liveSeconds > 0) return liveSeconds;
    return _progressController.currentPlaybackSeconds;
  }

  MovieMediaThumbnailDto? _resolveCurrentThumbnail() {
    if (_thumbnails.isEmpty) return null;
    final index =
        _activeThumbnailIndex.value ??
        resolveActiveThumbnailIndex(_thumbnails, _currentPlaybackSeconds());
    if (index == null || index < 0 || index >= _thumbnails.length) return null;
    return _thumbnails[index];
  }

  void _handleAddCurrentMoment() {
    _quickActions.addCurrentMoment(
      context: context,
      ref: ref,
      resolveThumbnail: _resolveCurrentThumbnail,
      thumbnailGenerationState:
          _media?.thumbnailGenerationState ??
          MediaThumbnailGenerationState.unknown,
    );
  }

  void _handleSearchCurrentFrame() {
    _quickActions.searchCurrentFrame(
      context: context,
      ref: ref,
      resolvePlayer: () => _player,
      resolveFallbackThumbnail: _resolveCurrentThumbnail,
      routePath: _imageSearchRoutePath,
      resolveFallbackPath: () => AppPaths.videoPlayer(
        videoId: widget.videoId,
        positionSeconds: _currentPlaybackSeconds(),
        mobile: widget.mobile,
      ),
      resolveFileNamePrefix: () =>
          'video_player_${widget.videoId}_${_currentPlaybackSeconds()}s',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlayerPageShell(
      mobile: widget.mobile,
      onBack: _handleBack,
      builder: (context, orientationLock, _, _) => SingleMediaPlayerHost(
        resolveTarget: _resolveTarget,
        noPlayableMessage: l10n.videoNoPlayableMedia,
        errorFallback: l10n.videoLoadFailed,
        onPlayerCreated: _attachPlayer,
        loadingBuilder: (_) => wrapWithMoviePlayerBackButton(
          onBackPressed: _handleBack,
          child: const Center(child: VideoLoadingIndicator()),
        ),
        errorBuilder: (context, errorMessage, _) =>
            wrapWithMoviePlayerBackButton(
              onBackPressed: _handleBack,
              child: Center(
                child: AppErrorState(
                  title: l10n.videoLoadFailed,
                  message: errorMessage,
                ),
              ),
            ),
        builder: (context, controller) => PlayerSplitLayout(
          leftBackgroundColor: Colors.black,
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
        ),
      ),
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
    final quickActionControls = _quickActions.buildControls(
      imageSearchEnabled: ref.watch(imageSearchEnabledProvider),
      onAddMoment: _handleAddCurrentMoment,
      onSearchFrame: _handleSearchCurrentFrame,
    );
    return ThemedVideoPlayer(
      videoController: videoController,
      useTouchOptimizedControls: widget.mobile,
      guardInitialSeek: true,
      hasRightPanel: true,
      resumePosition: _resumePosition,
      onResumePromptResolved: _resolveResumePrompt,
      playbackSessionKey: widget.videoId,
      orientationLock: orientationLock,
      mobilePrimaryButtonBar: quickActionControls.mobilePrimaryButtonBar,
      extraKeyboardShortcuts: quickActionControls.shortcuts,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: title.isEmpty ? l10n.videoFallbackTitle : title,
          onBackPressed: _handleBack,
          compact: compactTopControls,
          trailingControls: <Widget>[
            MediaPlaybackInfoButton(player: videoController.player),
            const MoviePlayerVideoFitButton(),
          ],
          orientationLock: orientationLock,
        ),
      ],
      bottomControls: <Widget>[
        if (widget.mobile)
          const MaterialPlayOrPauseButton()
        else
          const SakuraDesktopPlayOrPauseButton(),
        if (!widget.mobile && !compactBottomControls)
          const SakuraDesktopVolumeButton(),
        const MaterialPositionIndicator(),
        const Spacer(),
        if (!widget.mobile) ...[
          ...quickActionControls.desktopButtons,
          const PlayerAppFullscreenButton(),
        ],
      ],
    );
  }

  Widget _buildThumbnailPanel() {
    return ValueListenableBuilder<int?>(
      valueListenable: _activeThumbnailIndex,
      builder: (context, activeIndex, _) {
        return ThumbnailClipSelectionSection(
          showUsageHint: true,
          state: ThumbnailSectionState(
            thumbnails: _thumbnails,
            isLoading: _isThumbnailLoading,
            errorMessage: _thumbnailErrorMessage,
            columns: _thumbnailColumns,
            activeIndex: activeIndex,
            isScrollLocked: _isThumbnailScrollLocked,
            usesAutoColumns: !_hasManualThumbnailColumnOverride,
            thumbnailGenerationState:
                _media?.thumbnailGenerationState ??
                MediaThumbnailGenerationState.unknown,
            isMediaValid: _media?.valid ?? true,
          ),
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
              _loadThumbnails(ref.read(mediaApiProvider), mediaId);
            }
          },
        );
      },
    );
  }
}
