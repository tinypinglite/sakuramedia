import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/media/providers/player_subtitle_preference_provider.dart';
import 'package:sakuramedia/core/media/providers/player_video_fit_preference_provider.dart';
import 'package:sakuramedia/core/media/subtitle_text_decoder.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_interleave_coordinator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_native_stats_sampler.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_seek_preview.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_status_overlays.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface_support.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_video_fit_button.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/player/widgets/player_quick_actions.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/video/initial_seek_guard.dart';
import 'package:sakuramedia/widgets/base/media/video/playback_resume_prompt.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/player_screen_orientation.dart';
import 'package:sakuramedia/widgets/base/media/video/player_subtitle_view_configuration.dart';
import 'package:sakuramedia/widgets/base/media/video/player_system_controls.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';

export 'package:sakuramedia/features/player/widgets/movie_player_status_overlays.dart'
    show MoviePlayerInterleaveBanner, MoviePlayerPlaybackErrorOverlay;
export 'package:sakuramedia/features/player/widgets/movie_player_surface_support.dart'
    show
        MoviePlayerPlaybackFactory,
        MoviePlayerSurfaceController,
        MoviePlayerSurfaceOpen,
        applyMoviePlayerSubtitleSelection,
        buildMoviePlayerConfiguration,
        buildMoviePlayerMedia,
        moviePlayerUserAgent,
        openMoviePlayerSurface;

class MoviePlayerSurface extends ConsumerStatefulWidget {
  const MoviePlayerSurface({
    super.key,
    required this.movieNumber,
    required this.resolvedUrl,
    required this.surfaceController,
    required this.compactControls,
    this.useTouchOptimizedControls = false,
    this.orientationLock,
    this.playerProviderKey,
    this.playerScope,
    this.mediaInfo,
    this.onBackPressed,
    this.playbackFactory,
  });

  final String movieNumber;
  final String resolvedUrl;
  final MoviePlayerSurfaceController surfaceController;
  final bool compactControls;
  final bool useTouchOptimizedControls;
  final PlayerOrientationLock? orientationLock;
  final String? playerProviderKey;
  final MoviePlayerScope? playerScope;
  final MoviePlayerMediaInfo? mediaInfo;
  final VoidCallback? onBackPressed;
  @visibleForTesting
  final MoviePlayerPlaybackFactory? playbackFactory;

  @override
  ConsumerState<MoviePlayerSurface> createState() => _MoviePlayerSurfaceState();
}

class _MoviePlayerSurfaceState extends ConsumerState<MoviePlayerSurface> {
  final ValueNotifier<bool> _isSurfaceReady = ValueNotifier<bool>(false);
  final PlayerQuickActionController _quickActions =
      PlayerQuickActionController();
  final List<StreamSubscription<dynamic>> _playerSubscriptions =
      <StreamSubscription<dynamic>>[];

  late final ThrottlingPlayer _player;
  late final VideoController _controller;
  late final MoviePlayerNativeStatsSampler _statsSampler;
  late final MoviePlayerSubtitleCoordinator _subtitles;
  late final MoviePlayerPlaybackRateCoordinator _playbackRate;
  late final PlayerSystemControls _systemControls;
  late final PlaybackResumePromptCoordinator _resumePrompt;
  late final MoviePlayerStartupSeekCoordinator _startupSeek;
  late final MoviePlayerInterleaveCoordinator _interleave;

  StreamSubscription<Duration>? _seekSubscription;
  StreamSubscription<void>? _playSubscription;
  MoviePlayerMobileDrawerType? _activeDrawer;
  bool _isInfoSideOpen = false;
  bool _systemControlsReady = false;
  int _openRequestId = 0;
  bool _hasPlaybackError = false;
  bool _retryInFlight = false;
  bool _quickRetryAttempted = false;
  Duration? _pendingInitialSeek;
  Completer<void>? _webAutoplayBlockedCompleter;

  MoviePlayer? get _playerNotifier => widget.playerScope == null
      ? null
      : ref.read(moviePlayerProvider(widget.playerScope!).notifier);

  MoviePlayerState? get _playerState => widget.playerScope == null
      ? null
      : ref.read(moviePlayerProvider(widget.playerScope!));

  @override
  void initState() {
    super.initState();
    final playback =
        widget.playbackFactory?.call() ??
        createManagedVideoPlayback(
          configuration: buildMoviePlayerConfiguration(),
        );
    _player = playback.player;
    _controller = playback.videoController;
    _statsSampler = MoviePlayerNativeStatsSampler(
      readNativeProperty: createMediaKitNativePropertyReader(_player),
      originalUrl: widget.resolvedUrl,
    );
    _resumePrompt = PlaybackResumePromptCoordinator()
      ..addListener(_refreshState);
    _startupSeek = MoviePlayerStartupSeekCoordinator();
    _interleave = MoviePlayerInterleaveCoordinator()
      ..addListener(_refreshState);
    _subtitles = MoviePlayerSubtitleCoordinator(
      initialState:
          _playerState?.subtitleState ?? MoviePlayerSubtitleState.empty,
      setSubtitleTrack: _player.setSubtitleTrack,
      loadSubtitleText: _loadSubtitleText,
      setSubtitleDelay: (offsetSeconds) =>
          _setNativeProperty('sub-delay', offsetSeconds.toStringAsFixed(2)),
      onSearchOnlineSubtitles: _resolveOnlineSubtitleSearchHandler(),
      onError: () {
        if (mounted) {
          showToast(
            AppLocalizations.of(context).widgetMoviePlayerSubtitleLoadFailed,
            tone: AppToastTone.error,
          );
        }
      },
      onApplied: (subtitleId) {
        if (mounted) _playerNotifier?.setSelectedSubtitleId(subtitleId);
      },
    );
    _playbackRate = MoviePlayerPlaybackRateCoordinator(
      setRate: _player.setRate,
      initialRate: _player.state.rate,
    )..addListener(_refreshState);
    _systemControls = PlayerSystemControls();
    _initializeSystemControls();
    _bindSurfaceController();
    _playerSubscriptions.addAll([
      _player.stream.position.listen(_handlePlayerPosition),
      _player.stream.playing.listen(
        (playing) => _playerNotifier?.handlePlaybackPlayingChanged(playing),
      ),
      _player.stream.track.listen(_statsSampler.updateTrack),
      _player.stream.tracks.listen(_interleave.onTracksChanged),
      _player.stream.videoParams.listen(_statsSampler.updateVideoParams),
      _player.stream.audioParams.listen(_statsSampler.updateAudioParams),
      _player.stream.audioBitrate.listen(_statsSampler.updateAudioBitrate),
      _player.interleaveSignals.listen(_handleInterleaveSignal),
      _player.stream.rate.listen(_playbackRate.onRateStreamEvent),
      _player.stream.error.listen(_markPlaybackFailed),
    ]);
    _openMedia();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _statsSampler.l10n = AppLocalizations.of(context);
  }

  @override
  void didUpdateWidget(covariant MoviePlayerSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerScope != widget.playerScope) {
      _subtitles.onSearchOnlineSubtitles =
          _resolveOnlineSubtitleSearchHandler();
      _subtitles.updateState(
        _playerState?.subtitleState ?? MoviePlayerSubtitleState.empty,
        isSurfaceReady: _isSurfaceReady.value,
      );
    }
    if (oldWidget.surfaceController != widget.surfaceController) {
      _bindSurfaceController();
    }
    if (oldWidget.resolvedUrl != widget.resolvedUrl ||
        oldWidget.playerProviderKey != widget.playerProviderKey) {
      _statsSampler.updateContext(originalUrl: widget.resolvedUrl);
      _statsSampler.updateInterleaveSignal(null);
      _interleave.resetForNewMedia();
      _playbackRate.resetForNewMedia(_player.state.rate);
      _setDrawers(activeDrawer: null, infoSideOpen: false);
      _hasPlaybackError = false;
      _retryInFlight = false;
      _quickRetryAttempted = false;
      _openMedia(resetSubtitleOffset: true);
    }
    if (oldWidget.useTouchOptimizedControls !=
        widget.useTouchOptimizedControls) {
      if (widget.useTouchOptimizedControls) {
        _systemControlsReady = false;
        _initializeSystemControls();
      } else {
        _setDrawers(activeDrawer: null, infoSideOpen: _isInfoSideOpen);
        _systemControlsReady = true;
      }
    }
  }

  @override
  void dispose() {
    _seekSubscription?.cancel();
    _playSubscription?.cancel();
    for (final subscription in _playerSubscriptions) {
      subscription.cancel();
    }
    _statsSampler.dispose();
    _interleave
      ..removeListener(_refreshState)
      ..dispose();
    _resumePrompt
      ..removeListener(_refreshState)
      ..dispose();
    _playbackRate
      ..removeListener(_refreshState)
      ..dispose();
    _subtitles.dispose();
    _quickActions.dispose();
    _isSurfaceReady.dispose();
    _systemControls.resetBrightness();
    _player.dispose();
    super.dispose();
  }

  void _refreshState() {
    if (mounted) setState(() {});
  }

  void _handlePlayerPosition(Duration position) {
    _playerNotifier?.handlePlaybackPosition(position);
    final retrySeek = _startupSeek.onPosition(
      position,
      isSurfaceReady: _isSurfaceReady.value,
    );
    if (retrySeek != null) _player.seek(retrySeek, immediate: true);
    if (_resumePrompt.onPosition(position, playbackRate: _player.state.rate)) {
      _playerNotifier?.resolveResumePrompt();
    }
  }

  void _bindSurfaceController() {
    _seekSubscription?.cancel();
    _playSubscription?.cancel();
    _seekSubscription = widget.surfaceController.seekStream.listen(
      _handleSurfaceSeekRequested,
    );
    _playSubscription = widget.surfaceController.playStream.listen((_) {
      _player.play();
    });
  }

  void _initializeSystemControls() {
    if (!widget.useTouchOptimizedControls) {
      _systemControlsReady = true;
      return;
    }
    _systemControls.initialize().whenComplete(() {
      if (mounted && widget.useTouchOptimizedControls) {
        setState(() => _systemControlsReady = true);
      }
    });
  }

  Future<void> _openMedia({
    Duration? retryPosition,
    bool preserveInterleaveSignal = false,
    bool resetSubtitleOffset = false,
  }) async {
    final requestId = ++_openRequestId;
    _subtitles.resetApplied();
    final playbackUrl = withPlaybackAttemptId(widget.resolvedUrl);
    final playbackAttemptId = Uri.tryParse(
      playbackUrl,
    )?.queryParameters['playback_attempt_id'];
    final playerState = _playerState;
    final retryingFromPlayback =
        retryPosition != null && retryPosition > Duration.zero;
    final startupPosition = retryingFromPlayback
        ? retryPosition
        : playerState?.startupPlaybackPosition;
    _interleave.beginOpen(preserveSignal: preserveInterleaveSignal);
    _statsSampler.reset();
    _statsSampler.updateInterleaveMode(_interleave.mode);
    if (_interleave.signal != null) {
      _statsSampler.updateInterleaveSignal(_interleave.signal!);
    }
    _startupSeek.begin(startupPosition);
    _pendingInitialSeek = null;
    _resumePrompt.beginSession(
      hasResumePosition:
          playerState?.resumePlaybackPosition != null && !retryingFromPlayback,
    );
    _isSurfaceReady.value = false;
    final autoplayCompleter = kIsWeb ? Completer<void>() : null;
    _webAutoplayBlockedCompleter = autoplayCompleter;
    await _interleave.configureAudioTrackBeforeOpen(_player);
    await _setNativeProperty('hr-seek-framedrop', 'yes');
    if (resetSubtitleOffset) {
      await _subtitles.resetForNewMedia();
    }
    if (!mounted || requestId != _openRequestId) return;
    try {
      await openMoviePlayerSurface(
        open: (url, {required startPosition, required play}) => _player.open(
          buildMoviePlayerMedia(
            url,
            startPosition: startPosition,
            userAgent: playbackUserAgentForProvider(widget.playerProviderKey),
            providerKey: widget.playerProviderKey,
          ),
          play: play,
        ),
        play: _player.play,
        seek: (position) => _player.seek(position, immediate: true),
        waitUntilFirstFrameRendered: () => autoplayCompleter == null
            ? _controller.waitUntilFirstFrameRendered
            : Future.any<void>([
                _controller.waitUntilFirstFrameRendered,
                autoplayCompleter.future,
              ]),
        resolvedUrl: playbackUrl,
        initialPosition: startupPosition,
        shouldContinue: () => mounted && requestId == _openRequestId,
        waitUntilSeekReady: kIsWeb
            ? null
            : () => waitUntilInitialSeekReady(
                firstFrame: _controller.waitUntilFirstFrameRendered,
                positionStream: _player.stream.position,
                currentPosition: () => _player.state.position,
                isPlaying: () => _player.state.playing,
                isBuffering: () => _player.state.buffering,
              ),
        onBeforeStartupSeek: () => _interleave.attachSplitAudioTrackIfNeeded(
          _player,
          resolvedUrl: widget.resolvedUrl,
          shouldContinue: () => mounted && requestId == _openRequestId,
        ),
        markReady: _markSurfaceReady,
      );
    } catch (error) {
      if (mounted && requestId == _openRequestId) {
        _markPlaybackFailed(error.toString());
      }
      return;
    }
    if (playbackAttemptId != null && playbackAttemptId.isNotEmpty) {
      _refreshPlaybackMode(
        requestId: requestId,
        playbackAttemptId: playbackAttemptId,
      );
    }
    if (_isInfoSideOpen) {
      _statsSampler.refreshNative();
    }
  }

  Future<void> _refreshPlaybackMode({
    required int requestId,
    required String playbackAttemptId,
  }) async {
    final l10n = AppLocalizations.of(context);
    final label = await resolvePlaybackAttemptModeLabel(
      apiClient: ref.read(apiClientProvider),
      attemptId: playbackAttemptId,
      l10n: l10n,
      shouldContinue: () => mounted && requestId == _openRequestId,
    );
    if (mounted && requestId == _openRequestId) {
      _statsSampler.updatePlaybackModeLabel(
        label ?? l10n.widgetMoviePlayerModeUnconfirmed,
      );
    }
  }

  Future<bool> _setNativeProperty(String name, String value) async {
    final platformPlayer = _player.platform;
    if (platformPlayer == null) return false;
    try {
      await (platformPlayer as dynamic).setProperty(name, value);
      return true;
    } catch (_) {
      // 非 mpv 后端不支持该属性时忽略。
      return false;
    }
  }

  void _resolveResumePrompt() {
    if (_resumePrompt.resolve()) {
      _playerNotifier?.resolveResumePrompt();
    }
  }

  Future<void> _resumePlayback(Duration position) {
    _resumePrompt.markResumed();
    return resumePlaybackToPosition(
      player: _player,
      position: position,
      onResolved: () => _playerNotifier?.resolveResumePrompt(),
      isActive: () => mounted,
    );
  }

  void _handleSurfaceSeekRequested(Duration position) {
    _resolveResumePrompt();
    if (!_isSurfaceReady.value) {
      _pendingInitialSeek = position;
      return;
    }
    _player.seek(position);
  }

  void _markSurfaceReady() {
    _quickRetryAttempted = false;
    if (_hasPlaybackError) {
      _hasPlaybackError = false;
      _refreshState();
    }
    _isSurfaceReady.value = true;
    final pendingSeek = _pendingInitialSeek;
    _pendingInitialSeek = null;
    if (pendingSeek != null) _player.seek(pendingSeek);
    if (!_resumePrompt.isResolved &&
        _playerState?.resumePlaybackPosition != null) {
      _resumePrompt.show(_player.state.position);
    }
    _subtitles.maybeApplySelected(isSurfaceReady: true);
  }

  void _handleInterleaveSignal(PlaybackInterleaveSignal signal) {
    if (!mounted) return;
    final activeKey = _player.activePlaybackProxyKey;
    if (activeKey == null || signal.cacheKey != activeKey) return;
    _statsSampler.updateInterleaveSignal(signal);
    _interleave.acceptFirstSignal(signal);
  }

  void _markPlaybackFailed(String error) {
    if (!mounted) return;
    if (kIsWeb && isWebAutoplayBlockedError(error)) {
      final completer = _webAutoplayBlockedCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
      _markSurfaceReady();
      return;
    }
    if (_hasPlaybackError) return;
    _setDrawers(activeDrawer: null, infoSideOpen: false);
    setState(() => _hasPlaybackError = true);
  }

  Future<void> _retryPlayback() async {
    if (_retryInFlight) return;
    final position = _player.state.position;
    final notifier = _playerNotifier;
    if (_quickRetryAttempted && notifier != null) {
      notifier.load(
        startupPosition: position > Duration.zero ? position : null,
      );
      return;
    }
    _quickRetryAttempted = true;
    _retryInFlight = true;
    setState(() => _hasPlaybackError = false);
    try {
      await _openMedia(
        retryPosition: position,
        preserveInterleaveSignal: _interleave.signal != null,
      );
    } finally {
      _retryInFlight = false;
    }
  }

  Future<void> _reloadWithInterleaveMode(MoviePlayerInterleaveMode mode) async {
    if (_interleave.mode == mode &&
        !_hasPlaybackError &&
        !_interleave.splitAudioFailed) {
      return;
    }
    final currentPosition = _player.state.position;
    final retryPosition = currentPosition > Duration.zero
        ? currentPosition
        : null;
    if (retryPosition != null && !_resumePrompt.isResolved) {
      _resolveResumePrompt();
    }
    _retryInFlight = false;
    _quickRetryAttempted = false;
    setState(() => _hasPlaybackError = false);
    _interleave.prepareReload(mode);
    await _openMedia(
      retryPosition: retryPosition,
      preserveInterleaveSignal: _interleave.signal != null,
    );
  }

  VoidCallback? _resolveOnlineSubtitleSearchHandler() =>
      kIsWeb || widget.playerScope == null
      ? null
      : () => _playerNotifier?.searchOnlineSubtitles();

  Future<String> _loadSubtitleText(MoviePlayerSubtitleOption option) async {
    final bytes = await ref
        .read(apiClientProvider)
        .getBytes(option.resolvedUrl, requiresAuth: !option.isOnline);
    return decodeSubtitleBytes(bytes);
  }

  void _setDrawers({
    required MoviePlayerMobileDrawerType? activeDrawer,
    required bool infoSideOpen,
  }) {
    if (_activeDrawer == activeDrawer && _isInfoSideOpen == infoSideOpen) {
      return;
    }
    if (infoSideOpen != _isInfoSideOpen) {
      if (infoSideOpen) {
        _statsSampler.start();
      } else {
        _statsSampler.stop();
      }
    }
    setState(() {
      _activeDrawer = activeDrawer;
      _isInfoSideOpen = infoSideOpen;
    });
  }

  void _toggleMobileDrawer(MoviePlayerMobileDrawerType type) {
    _setDrawers(
      activeDrawer: _activeDrawer == type ? null : type,
      infoSideOpen: false,
    );
  }

  Future<void> _toggleInfoSideDrawer() async {
    if (_isInfoSideOpen) {
      _setDrawers(activeDrawer: _activeDrawer, infoSideOpen: false);
      return;
    }
    await _statsSampler.refreshNative();
    if (mounted) {
      _setDrawers(activeDrawer: null, infoSideOpen: true);
    }
  }

  int _currentPlaybackSeconds() {
    final liveSeconds = _player.state.position.inSeconds;
    if (liveSeconds > 0) return liveSeconds;
    return _playerNotifier?.currentPlaybackSeconds ?? 0;
  }

  MovieMediaThumbnailDto? _resolveCurrentThumbnail() {
    final thumbnails = _playerState?.thumbnails;
    if (thumbnails == null || thumbnails.isEmpty) return null;
    final activeIndex =
        _playerNotifier?.activeThumbnailIndexListenable.value ??
        resolveActiveThumbnailIndex(thumbnails, _currentPlaybackSeconds());
    if (activeIndex == null ||
        activeIndex < 0 ||
        activeIndex >= thumbnails.length) {
      return null;
    }
    return thumbnails[activeIndex];
  }

  void _handleAddCurrentMoment() {
    _quickActions.addCurrentMoment(
      context: context,
      ref: ref,
      resolveThumbnail: _resolveCurrentThumbnail,
      onMomentSaved: (thumbnail) => _playerNotifier?.setThumbnailMarked(
        thumbnail.thumbnailId,
        marked: true,
      ),
      thumbnailGenerationState:
          _playerState?.selectedMedia?.thumbnailGenerationState ??
          MediaThumbnailGenerationState.unknown,
    );
  }

  void _handleSearchCurrentFrame() {
    final mobile = widget.useTouchOptimizedControls;
    _quickActions.searchCurrentFrame(
      context: context,
      ref: ref,
      resolvePlayer: () => _player,
      resolveFallbackThumbnail: _resolveCurrentThumbnail,
      routePath: mobile ? mobileImageSearchPath : desktopImageSearchPath,
      resolveFallbackPath: () => AppPaths.moviePlayer(
        movieNumber: widget.movieNumber,
        mediaId: _playerState?.selectedMedia?.mediaId,
        positionSeconds: _currentPlaybackSeconds(),
        mobile: mobile,
      ),
      resolveFileNamePrefix: () =>
          'movie_player_${widget.movieNumber}_${_currentPlaybackSeconds()}s',
      resolveCurrentMovieNumber: () => widget.movieNumber,
    );
  }

  void _listenScopeChanges(MoviePlayerScope scope) {
    ref.listen(moviePlayerProvider(scope).select((s) => s.subtitleState), (
      previous,
      next,
    ) {
      if (!identical(previous, next)) {
        _subtitles.updateState(next, isSurfaceReady: _isSurfaceReady.value);
      }
    });
    ref.listen(
      moviePlayerProvider(scope).select((s) => s.resumePlaybackPosition),
      (previous, next) {
        if (previous == next) return;
        if (next == null) {
          _resumePrompt.cancel();
        } else {
          _resumePrompt.rearm(
            surfaceReady: _isSurfaceReady.value,
            currentPosition: _player.state.position,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.playerScope;
    final playerState = scope == null
        ? null
        : ref.watch(moviePlayerProvider(scope));
    if (scope != null) _listenScopeChanges(scope);

    final subtitlePreference =
        ref.watch(playerSubtitlePreferenceControllerProvider).value ??
        const PlayerSubtitlePreference();
    final videoFitMode =
        ref.watch(playerVideoFitPreferenceControllerProvider).value ??
        PlayerVideoFitMode.contain;
    final backgroundColor = context.appColors.movieDetailHeroBackgroundStart;

    return MoviePlayerStatusOverlayLayer(
      isSurfaceReadyListenable: _isSurfaceReady,
      hasPlaybackError: _hasPlaybackError,
      interleave: _interleave,
      overlaysOpen: _isInfoSideOpen || _activeDrawer != null,
      compactControls: widget.compactControls,
      backgroundColor: backgroundColor,
      onBackPressed: widget.onBackPressed,
      onRetryPlayback: _retryPlayback,
      onReloadInterleaveMode: _reloadWithInterleaveMode,
      child: _buildPlayerStage(
        context,
        backgroundColor: backgroundColor,
        playerState: playerState,
        subtitlePreference: subtitlePreference,
        videoFitMode: videoFitMode,
      ),
    );
  }

  Widget _buildPlayerStage(
    BuildContext context, {
    required Color backgroundColor,
    required MoviePlayerState? playerState,
    required PlayerSubtitlePreference subtitlePreference,
    required PlayerVideoFitMode videoFitMode,
  }) {
    final theme = Theme.of(context);
    final resumePosition = playerState?.resumePlaybackPosition;
    final thumbnails =
        playerState?.thumbnails ?? const <MovieMediaThumbnailDto>[];
    List<Widget> topControlsFor({required bool includeInfo}) =>
        buildMoviePlayerTopControls(
          movieNumber: widget.movieNumber,
          onBackPressed: widget.onBackPressed,
          onInfoPressed: includeInfo ? _toggleInfoSideDrawer : null,
          compact: widget.compactControls,
          trailingControls: const <Widget>[MoviePlayerVideoFitButton()],
          orientationLock: widget.orientationLock,
        );
    List<Widget> mobileBottomFor({required bool includeDrawers}) =>
        buildMoviePlayerMobileBottomControls(
          activeDrawer: _activeDrawer,
          speedDisplayListenable: _playbackRate,
          onSpeedButtonPressed: includeDrawers
              ? () => _toggleMobileDrawer(MoviePlayerMobileDrawerType.speed)
              : () {},
          onSubtitleButtonPressed: includeDrawers
              ? () => _toggleMobileDrawer(MoviePlayerMobileDrawerType.subtitle)
              : () {},
          includeDrawerButtons: includeDrawers,
          compact: widget.compactControls,
        );
    final desktopTopControls = topControlsFor(includeInfo: true);
    final quickActionControls = _quickActions.buildControls(
      imageSearchEnabled: ref.watch(imageSearchEnabledProvider),
      onAddMoment: _handleAddCurrentMoment,
      onSearchFrame: _handleSearchCurrentFrame,
    );
    final desktopBottomControls = buildMoviePlayerDesktopBottomControls(
      currentRate: _playbackRate.currentRate,
      hasExplicitSelection: _playbackRate.hasExplicitSelection,
      onRateSelected: _playbackRate.select,
      subtitleCoordinator: _subtitles,
      quickActions: quickActionControls.desktopButtons,
    );
    final reserveTopRightToggle = widget.mediaInfo != null;
    Future<void> applyOrientationLock() => applyPlayerOrientationLock(
      locked: widget.orientationLock?.isLocked ?? true,
    );

    return MaterialVideoControlsTheme(
      normal: buildMoviePlayerMobileControlsThemeData(
        theme: theme,
        systemControls: _systemControls,
        topControls: desktopTopControls,
        bottomControls: mobileBottomFor(includeDrawers: true),
        primaryButtonBar: quickActionControls.mobilePrimaryButtonBar,
        reserveTopRightToggle: reserveTopRightToggle,
      ),
      fullscreen: buildMoviePlayerMobileControlsThemeData(
        theme: theme,
        systemControls: _systemControls,
        topControls: topControlsFor(includeInfo: false),
        bottomControls: mobileBottomFor(includeDrawers: false),
        primaryButtonBar: quickActionControls.mobilePrimaryButtonBar,
      ),
      child: MaterialDesktopVideoControlsTheme(
        normal: _desktopControlsTheme(
          theme,
          desktopTopControls,
          desktopBottomControls,
          thumbnails: thumbnails,
          reserveTopRightToggle: reserveTopRightToggle,
        ),
        fullscreen: _desktopControlsTheme(
          theme,
          desktopTopControls,
          desktopBottomControls,
          thumbnails: thumbnails,
        ),
        child: ColoredBox(
          color: backgroundColor,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SakuraDesktopVideoControlsExtraShortcutsScope(
                shortcuts: quickActionControls.shortcuts,
                child: Video(
                  controller: _controller,
                  width: double.infinity,
                  height: double.infinity,
                  fit: videoFitMode.boxFit,
                  fill: backgroundColor,
                  subtitleViewConfiguration:
                      buildPlayerSubtitleViewConfiguration(
                        context: context,
                        preference: subtitlePreference,
                        visible: !kIsWeb,
                      ),
                  controls: resolveMoviePlayerVideoControlsBuilder(
                    useTouchOptimizedControls: widget.useTouchOptimizedControls,
                    mobileControlsReady: _systemControlsReady,
                  ),
                  onEnterFullscreen: () async {
                    if (!_player.state.playing) await _player.play();
                    if (widget.useTouchOptimizedControls) {
                      await applyOrientationLock();
                    } else {
                      await defaultEnterNativeFullscreen();
                    }
                  },
                  onExitFullscreen: widget.useTouchOptimizedControls
                      ? applyOrientationLock
                      : defaultExitNativeFullscreen,
                ),
              ),
              if (_resumePrompt.isVisible && resumePosition != null)
                PlaybackResumePromptOverlay(
                  position: resumePosition,
                  onResume: () => _resumePlayback(resumePosition),
                  onStartOver: _resolveResumePrompt,
                ),
              if (widget.useTouchOptimizedControls)
                buildMoviePlayerMobileDrawerOverlay(
                  context: context,
                  activeDrawer: _activeDrawer,
                  currentRate: _playbackRate.currentRate,
                  subtitleCoordinator: _subtitles,
                  onDismiss: () => _setDrawers(
                    activeDrawer: null,
                    infoSideOpen: _isInfoSideOpen,
                  ),
                  onRateSelected: (rate) async {
                    _setDrawers(
                      activeDrawer: null,
                      infoSideOpen: _isInfoSideOpen,
                    );
                    await _playbackRate.select(rate);
                  },
                  onSubtitleSelected: (subtitleId) async {
                    _setDrawers(
                      activeDrawer: null,
                      infoSideOpen: _isInfoSideOpen,
                    );
                    await _subtitles.select(subtitleId);
                  },
                ),
              buildMoviePlayerInfoSideDrawerOverlay(
                context: context,
                isOpen: _isInfoSideOpen,
                onDismiss: () => _setDrawers(
                  activeDrawer: _activeDrawer,
                  infoSideOpen: false,
                ),
                infoListenable: _statsSampler.snapshot,
                mediaInfo: widget.mediaInfo,
              ),
            ],
          ),
        ),
      ),
    );
  }

  MaterialDesktopVideoControlsThemeData _desktopControlsTheme(
    ThemeData theme,
    List<Widget> topControls,
    List<Widget> bottomControls, {
    required List<MovieMediaThumbnailDto> thumbnails,
    bool reserveTopRightToggle = false,
  }) {
    return buildMoviePlayerDesktopControlsThemeData(
      theme: theme,
      topControls: topControls,
      bottomControls: bottomControls,
      reserveTopRightToggle: reserveTopRightToggle,
      toggleFullscreenOnDoublePress: false,
      bottomSeekBar: widget.useTouchOptimizedControls
          ? null
          : MoviePlayerSeekBarPreview(
              thumbnails: thumbnails,
              readDuration: () => _player.state.duration,
              seekBar: const MaterialDesktopSeekBar(),
            ),
    );
  }
}
