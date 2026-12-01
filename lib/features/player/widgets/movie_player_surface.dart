import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/media/providers/player_subtitle_preference_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_native_stats_sampler.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_seek_preview.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/video/initial_seek_guard.dart';
import 'package:sakuramedia/widgets/base/media/video/playback_resume_prompt.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/player_screen_orientation.dart';
import 'package:sakuramedia/widgets/base/media/video/player_subtitle_view_configuration.dart';
import 'package:sakuramedia/widgets/base/media/video/player_system_controls.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

const String moviePlayerUserAgent = defaultPlaybackUserAgent;

Media buildMoviePlayerMedia(
  String resolvedUrl, {
  Duration? startPosition,
  String userAgent = moviePlayerUserAgent,
  String? providerKey,
}) => Media(
  resolvedUrl,
  start: startPosition,
  extras: playbackExtrasForProvider(providerKey),
  httpHeaders: <String, String>{'User-Agent': userAgent},
);

/// 所有平台统一使用 media_kit 的 Flutter 字幕渲染层。
PlayerConfiguration buildMoviePlayerConfiguration() =>
    const PlayerConfiguration();

class MoviePlayerSurfaceController {
  final _seekController = StreamController<Duration>.broadcast();
  final _playController = StreamController<void>.broadcast();

  Stream<Duration> get seekStream => _seekController.stream;
  Stream<void> get playStream => _playController.stream;

  void seekTo(Duration position) {
    if (!_seekController.isClosed) _seekController.add(position);
  }

  void play() {
    if (!_playController.isClosed) _playController.add(null);
  }

  void dispose() {
    _seekController.close();
    _playController.close();
  }
}

typedef MoviePlayerSurfaceOpen =
    Future<void> Function(
      String resolvedUrl, {
      required Duration? startPosition,
      required bool play,
    });

typedef MoviePlayerPlaybackFactory =
    ({ThrottlingPlayer player, VideoController videoController}) Function();

Future<int?> applyMoviePlayerSubtitleSelection({
  required Future<void> Function(SubtitleTrack track) setSubtitleTrack,
  required MoviePlayerSubtitleOption? selectedOption,
  required Future<String> Function(MoviePlayerSubtitleOption option)
  loadSubtitleText,
  required VoidCallback onError,
}) async {
  try {
    if (selectedOption == null) {
      await setSubtitleTrack(SubtitleTrack.no());
      return null;
    }
    final subtitleText = await loadSubtitleText(selectedOption);
    await setSubtitleTrack(
      SubtitleTrack.data(subtitleText, title: selectedOption.title),
    );
    return selectedOption.subtitleId;
  } catch (_) {
    try {
      await setSubtitleTrack(SubtitleTrack.no());
    } catch (_) {
      // Keep the original failure as the user-visible signal.
    }
    onError();
    return null;
  }
}

Future<void> openMoviePlayerSurface({
  required MoviePlayerSurfaceOpen open,
  required Future<void> Function() play,
  required Future<void> Function(Duration position) seek,
  required Future<void> Function() waitUntilFirstFrameRendered,
  required String resolvedUrl,
  required Duration? initialPosition,
  required bool Function() shouldContinue,
  required VoidCallback markReady,
  Future<void> Function()? waitUntilSeekReady,
  Future<void> Function()? onBeforeStartupSeek,
}) async {
  final startupPosition =
      initialPosition != null && initialPosition > Duration.zero
      ? initialPosition
      : null;
  await open(
    resolvedUrl,
    startPosition: waitUntilSeekReady == null ? startupPosition : null,
    play: false,
  );
  if (!shouldContinue()) return;
  await play();
  if (!shouldContinue()) return;
  await waitUntilFirstFrameRendered();
  if (!shouldContinue()) return;
  if (waitUntilSeekReady != null) {
    await waitUntilSeekReady();
    if (!shouldContinue()) return;
  }
  if (onBeforeStartupSeek != null) {
    await onBeforeStartupSeek();
    if (!shouldContinue()) return;
  }
  if (startupPosition != null) {
    await seek(startupPosition);
    if (!shouldContinue()) return;
  }
  markReady();
}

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
  final ValueNotifier<bool> _isApplyingSubtitleNotifier = ValueNotifier<bool>(
    false,
  );
  final List<StreamSubscription<dynamic>> _playerSubscriptions =
      <StreamSubscription<dynamic>>[];

  late final ThrottlingPlayer _player;
  late final VideoController _controller;
  late final MoviePlayerNativeStatsSampler _statsSampler;
  late final ValueNotifier<MoviePlayerSubtitleState> _subtitleStateNotifier;
  late final MoviePlayerPlaybackRateCoordinator _playbackRate;
  late final PlayerSystemControls _systemControls;
  late final MoviePlayerResumePromptCoordinator _resumePrompt;
  late final MoviePlayerStartupSeekCoordinator _startupSeek;

  StreamSubscription<Duration>? _seekSubscription;
  StreamSubscription<void>? _playSubscription;
  int? _appliedSubtitleId;
  MoviePlayerMobileDrawerType? _activeDrawer;
  bool _isInfoSideOpen = false;
  bool _systemControlsReady = false;
  PlaybackInterleaveSignal? _interleaveSignal;
  bool _interleaveBannerDismissed = false;
  MoviePlayerInterleaveMode _interleaveMode = MoviePlayerInterleaveMode.normal;
  bool _splitAudioFailed = false;
  Tracks _tracks = const Tracks();
  int _openRequestId = 0;
  bool _hasPlaybackError = false;
  bool _retryInFlight = false;
  bool _quickRetryAttempted = false;
  Duration? _pendingInitialSeek;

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
    _resumePrompt = MoviePlayerResumePromptCoordinator()
      ..addListener(_refreshState);
    _startupSeek = MoviePlayerStartupSeekCoordinator();
    _subtitleStateNotifier = ValueNotifier<MoviePlayerSubtitleState>(
      _playerState?.subtitleState ?? MoviePlayerSubtitleState.empty,
    );
    _playbackRate = MoviePlayerPlaybackRateCoordinator(
      setRate: _player.setRate,
      initialRate: _player.state.rate,
    )..addListener(_refreshState);
    _systemControls = PlayerSystemControls();
    _initializeSystemControls();
    _bindSurfaceController();
    _playerSubscriptions.addAll([
      _player.stream.position.listen((position) {
        _playerNotifier?.handlePlaybackPosition(position);
        final retrySeek = _startupSeek.onPosition(
          position,
          isSurfaceReady: _isSurfaceReady.value,
        );
        if (retrySeek != null) _player.seek(retrySeek);
        if (_resumePrompt.onPosition(
          position,
          playbackRate: _player.state.rate,
        )) {
          _playerNotifier?.resolveResumePrompt();
        }
      }),
      _player.stream.playing.listen(
        (playing) => _playerNotifier?.handlePlaybackPlayingChanged(playing),
      ),
      _player.stream.track.listen(_statsSampler.updateTrack),
      _player.stream.tracks.listen(_handleTracksChanged),
      _player.stream.videoParams.listen(_statsSampler.updateVideoParams),
      _player.stream.audioParams.listen(_statsSampler.updateAudioParams),
      _player.stream.audioBitrate.listen(_statsSampler.updateAudioBitrate),
      _player.interleaveSignals.listen(_handleInterleaveSignal),
      _player.stream.rate.listen(_playbackRate.onRateStreamEvent),
      _player.stream.error.listen(_markPlaybackFailed),
    ]);
    _statsSampler.start();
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
      final nextSubtitleState =
          _playerState?.subtitleState ?? MoviePlayerSubtitleState.empty;
      if (!identical(_subtitleStateNotifier.value, nextSubtitleState)) {
        _subtitleStateNotifier.value = nextSubtitleState;
        _maybeApplySelectedSubtitle();
      }
    }
    if (oldWidget.surfaceController != widget.surfaceController) {
      _bindSurfaceController();
    }
    if (oldWidget.resolvedUrl != widget.resolvedUrl ||
        oldWidget.playerProviderKey != widget.playerProviderKey) {
      _statsSampler.updateContext(originalUrl: widget.resolvedUrl);
      _statsSampler.updateInterleaveSignal(null);
      _interleaveSignal = null;
      _interleaveBannerDismissed = false;
      _interleaveMode = MoviePlayerInterleaveMode.normal;
      _splitAudioFailed = false;
      _tracks = const Tracks();
      _playbackRate.resetForNewMedia(_player.state.rate);
      _setDrawers(activeDrawer: null, infoSideOpen: false);
      _hasPlaybackError = false;
      _retryInFlight = false;
      _quickRetryAttempted = false;
      _openMedia();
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
    _resumePrompt
      ..removeListener(_refreshState)
      ..dispose();
    _playbackRate
      ..removeListener(_refreshState)
      ..dispose();
    _subtitleStateNotifier.dispose();
    _isApplyingSubtitleNotifier.dispose();
    _isSurfaceReady.dispose();
    _systemControls.resetBrightness();
    _player.dispose();
    super.dispose();
  }

  void _refreshState() {
    if (mounted) setState(() {});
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
  }) async {
    final requestId = ++_openRequestId;
    _appliedSubtitleId = null;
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
    final preservedSignal = preserveInterleaveSignal ? _interleaveSignal : null;
    if (mounted) {
      setState(() {
        _interleaveSignal = preservedSignal;
        _tracks = const Tracks();
        _splitAudioFailed = false;
        if (!preserveInterleaveSignal) {
          _interleaveBannerDismissed = false;
        }
      });
    }
    _statsSampler.reset();
    _statsSampler.updateInterleaveMode(_interleaveMode);
    if (preservedSignal != null) {
      _statsSampler.updateInterleaveSignal(preservedSignal);
    }
    _startupSeek.begin(startupPosition);
    _pendingInitialSeek = null;
    _resumePrompt.beginSession(
      hasResumePosition:
          playerState?.resumePlaybackPosition != null && !retryingFromPlayback,
    );
    _isSurfaceReady.value = false;
    await _configureAudioTrackBeforeOpen();
    await _configureSeekFramedrop();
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
        seek: _player.seek,
        waitUntilFirstFrameRendered: () =>
            _controller.waitUntilFirstFrameRendered,
        resolvedUrl: playbackUrl,
        initialPosition: startupPosition,
        shouldContinue: () => mounted && requestId == _openRequestId,
        waitUntilSeekReady: () => waitUntilInitialSeekReady(
          firstFrame: _controller.waitUntilFirstFrameRendered,
          positionStream: _player.stream.position,
          currentPosition: () => _player.state.position,
          isPlaying: () => _player.state.playing,
          isBuffering: () => _player.state.buffering,
        ),
        onBeforeStartupSeek: () =>
            _attachSplitAudioTrackIfNeeded(requestId: requestId),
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
    _statsSampler.refreshNative();
  }

  Future<void> _refreshPlaybackMode({
    required int requestId,
    required String playbackAttemptId,
  }) async {
    final l10n = AppLocalizations.of(context);
    var modeLabel = l10n.widgetMoviePlayerModeUnconfirmed;
    try {
      final response = await ref
          .read(apiClientProvider)
          .get(
            '/media/playback-attempts/$playbackAttemptId',
            receiveTimeout: const Duration(seconds: 5),
          );
      modeLabel = switch (response['mode']) {
        'direct' => l10n.widgetMoviePlayerModeDirect,
        'proxy' => l10n.widgetMoviePlayerModeProxy,
        _ => l10n.widgetMoviePlayerModeUnconfirmed,
      };
    } catch (_) {
      // 播放已成功，模式查询失败不影响播放器。
    }
    if (mounted && requestId == _openRequestId) {
      _statsSampler.updatePlaybackModeLabel(modeLabel);
    }
  }

  Future<void> _configureAudioTrackBeforeOpen() async {
    try {
      // mpv 会跨文件保留 aid=no，且 media_kit 的 stop() 不会复位原生 aid；
      // 因此每次 open() 前必须显式声明目标音轨。
      await _player.setAudioTrack(
        _interleaveMode == MoviePlayerInterleaveMode.normal
            ? AudioTrack.auto()
            : AudioTrack.no(),
      );
    } catch (_) {
      // 测试假播放器或特殊平台不支持切换音轨时，不阻断播放流程。
    }
  }

  Future<void> _attachSplitAudioTrackIfNeeded({required int requestId}) async {
    if (_interleaveMode != MoviePlayerInterleaveMode.splitAudio ||
        !mounted ||
        requestId != _openRequestId) {
      return;
    }
    try {
      final audioUrl = _player.resolveSplitAudioTrackUri(widget.resolvedUrl);
      await _player.setAudioTrack(
        AudioTrack.uri(audioUrl, title: 'external', language: 'auto'),
      );
    } catch (_) {
      // 外挂音轨加载失败时保留视频画面，并提示用户手动降级为无音频播放。
      if (mounted && requestId == _openRequestId) {
        setState(() {
          _splitAudioFailed = true;
          _interleaveBannerDismissed = false;
        });
      }
    }
  }

  Future<void> _configureSeekFramedrop() async {
    final platformPlayer = _player.platform;
    if (platformPlayer == null) return;
    try {
      await (platformPlayer as dynamic).setProperty('hr-seek-framedrop', 'yes');
    } catch (_) {
      // 非 mpv 后端不支持该属性时忽略。
    }
  }

  void _handleTracksChanged(Tracks tracks) {
    if (!mounted || _tracks == tracks) {
      return;
    }
    setState(() => _tracks = tracks);
  }

  bool get _hasConfirmedNoAudioTrack {
    final hasVideoTrack = _tracks.video.any(
      (track) => track.id != 'auto' && track.id != 'no',
    );
    if (!hasVideoTrack) {
      return false;
    }
    return !_tracks.audio.any(
      (track) => track.id != 'auto' && track.id != 'no',
    );
  }

  bool get _shouldShowInterleaveBanner {
    if (_hasPlaybackError || _interleaveBannerDismissed) {
      return false;
    }
    if (_isInfoSideOpen || _activeDrawer != null) {
      return false;
    }
    return _interleaveMode != MoviePlayerInterleaveMode.normal ||
        _interleaveSignal != null;
  }

  void _resolveResumePrompt() {
    if (_resumePrompt.resolve()) {
      _playerNotifier?.resolveResumePrompt();
    }
  }

  Future<void> _resumePlayback(Duration position) async {
    _resumePrompt.markResumed();
    try {
      await _player.seek(position);
      await _player.play();
    } finally {
      if (mounted) _playerNotifier?.resolveResumePrompt();
    }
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
    _maybeApplySelectedSubtitle();
  }

  void _handleInterleaveSignal(PlaybackInterleaveSignal signal) {
    if (!mounted) return;
    final activeKey = _player.activePlaybackProxyKey;
    if (activeKey == null || signal.cacheKey != activeKey) return;
    final alreadyHadSignal = _interleaveSignal != null;
    _statsSampler.updateInterleaveSignal(signal);
    if (alreadyHadSignal) return;
    setState(() {
      _interleaveSignal = signal;
      if (_interleaveMode == MoviePlayerInterleaveMode.normal) {
        _interleaveBannerDismissed = false;
      }
    });
  }

  void _markPlaybackFailed(String error) {
    if (!mounted || _hasPlaybackError) return;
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
        preserveInterleaveSignal: _interleaveSignal != null,
      );
    } finally {
      _retryInFlight = false;
    }
  }

  Future<void> _reloadWithInterleaveMode(MoviePlayerInterleaveMode mode) async {
    if (_interleaveMode == mode && !_hasPlaybackError && !_splitAudioFailed) {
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
    setState(() {
      _interleaveMode = mode;
      _splitAudioFailed = false;
      _hasPlaybackError = false;
      _interleaveBannerDismissed = false;
    });
    await _openMedia(
      retryPosition: retryPosition,
      preserveInterleaveSignal: _interleaveSignal != null,
    );
  }

  Future<void> _handleSubtitleSelected(int? subtitleId) async {
    if (_isApplyingSubtitleNotifier.value) return;
    MoviePlayerSubtitleOption? selectedOption;
    if (subtitleId != null) {
      for (final option in _subtitleStateNotifier.value.options) {
        if (option.subtitleId == subtitleId) {
          selectedOption = option;
          break;
        }
      }
      if (selectedOption == null) return;
    }
    _isApplyingSubtitleNotifier.value = true;
    try {
      final nextSubtitleId = await applyMoviePlayerSubtitleSelection(
        setSubtitleTrack: _player.setSubtitleTrack,
        selectedOption: selectedOption,
        loadSubtitleText: _loadSubtitleText,
        onError: () {
          if (mounted) {
            showToast(
              AppLocalizations.of(context).widgetMoviePlayerSubtitleLoadFailed,
              tone: AppToastTone.error,
            );
          }
        },
      );
      _appliedSubtitleId = nextSubtitleId;
      _playerNotifier?.setSelectedSubtitleId(nextSubtitleId);
    } finally {
      if (mounted) _isApplyingSubtitleNotifier.value = false;
    }
  }

  void _maybeApplySelectedSubtitle() {
    if (!mounted ||
        !_isSurfaceReady.value ||
        _isApplyingSubtitleNotifier.value) {
      return;
    }
    final selectedId = _subtitleStateNotifier.value.selectedSubtitleId;
    if (selectedId == null || selectedId == _appliedSubtitleId) return;
    if (_subtitleStateNotifier.value.options.any(
      (option) => option.subtitleId == selectedId,
    )) {
      _handleSubtitleSelected(selectedId);
    }
  }

  Future<String> _loadSubtitleText(MoviePlayerSubtitleOption option) async {
    final bytes = await ref
        .read(apiClientProvider)
        .getBytes(option.resolvedUrl);
    return utf8.decode(bytes);
  }

  void _setDrawers({
    required MoviePlayerMobileDrawerType? activeDrawer,
    required bool infoSideOpen,
  }) {
    if (_activeDrawer == activeDrawer && _isInfoSideOpen == infoSideOpen) {
      return;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = widget.playerScope;
    final playerState = scope == null
        ? null
        : ref.watch(moviePlayerProvider(scope));
    if (scope != null) {
      ref.listen(moviePlayerProvider(scope).select((s) => s.subtitleState), (
        previous,
        next,
      ) {
        if (!identical(previous, next)) {
          _subtitleStateNotifier.value = next;
          _maybeApplySelectedSubtitle();
        }
      });
      ref.listen(
        moviePlayerProvider(scope).select((s) => s.resumePlaybackPosition),
        (previous, next) {
          if (previous != next) {
            if (next == null) {
              _resumePrompt.cancel();
            } else {
              _resumePrompt.rearm(
                surfaceReady: _isSurfaceReady.value,
                currentPosition: _player.state.position,
              );
            }
          }
        },
      );
    }

    final subtitlePreference =
        ref.watch(playerSubtitlePreferenceControllerProvider).value ??
        const PlayerSubtitlePreference();
    final resumePosition = playerState?.resumePlaybackPosition;
    final thumbnails =
        playerState?.thumbnails ?? const <MovieMediaThumbnailDto>[];
    final topControls = buildMoviePlayerTopControls(
      movieNumber: widget.movieNumber,
      onBackPressed: widget.onBackPressed,
      onInfoPressed: _toggleInfoSideDrawer,
      compact: widget.compactControls,
      orientationLock: widget.orientationLock,
    );
    final fullscreenTopControls = buildMoviePlayerTopControls(
      movieNumber: widget.movieNumber,
      onBackPressed: widget.onBackPressed,
      compact: widget.compactControls,
      orientationLock: widget.orientationLock,
    );
    final mobileBottomControls = buildMoviePlayerMobileBottomControls(
      activeDrawer: _activeDrawer,
      speedDisplayListenable: _playbackRate,
      onSpeedButtonPressed: () =>
          _toggleMobileDrawer(MoviePlayerMobileDrawerType.speed),
      onSubtitleButtonPressed: () =>
          _toggleMobileDrawer(MoviePlayerMobileDrawerType.subtitle),
      compact: widget.compactControls,
    );
    final mobileFullscreenBottomControls = buildMoviePlayerMobileBottomControls(
      activeDrawer: _activeDrawer,
      speedDisplayListenable: _playbackRate,
      onSpeedButtonPressed: () {},
      onSubtitleButtonPressed: () {},
      includeDrawerButtons: false,
      compact: widget.compactControls,
    );
    final desktopBottomControls = buildMoviePlayerDesktopBottomControls(
      currentRate: _playbackRate.currentRate,
      hasExplicitSelection: _playbackRate.hasExplicitSelection,
      onRateSelected: _playbackRate.select,
      subtitleStateListenable: _subtitleStateNotifier,
      isApplyingListenable: _isApplyingSubtitleNotifier,
      onSubtitleSelected: _handleSubtitleSelected,
    );
    final backgroundColor = context.appColors.movieDetailHeroBackgroundStart;
    final reserveTopRightToggle = widget.mediaInfo != null;
    Future<void> applyOrientationLock() => applyPlayerOrientationLock(
      locked: widget.orientationLock?.isLocked ?? true,
    );

    final player = MaterialVideoControlsTheme(
      normal: buildMoviePlayerMobileControlsThemeData(
        theme: theme,
        systemControls: _systemControls,
        topControls: topControls,
        bottomControls: mobileBottomControls,
        reserveTopRightToggle: reserveTopRightToggle,
      ),
      fullscreen: buildMoviePlayerMobileControlsThemeData(
        theme: theme,
        systemControls: _systemControls,
        topControls: fullscreenTopControls,
        bottomControls: mobileFullscreenBottomControls,
      ),
      child: MaterialDesktopVideoControlsTheme(
        normal: _desktopControlsTheme(
          theme,
          topControls,
          desktopBottomControls,
          thumbnails: thumbnails,
          reserveTopRightToggle: reserveTopRightToggle,
        ),
        fullscreen: _desktopControlsTheme(
          theme,
          topControls,
          desktopBottomControls,
          thumbnails: thumbnails,
        ),
        child: ColoredBox(
          color: backgroundColor,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Video(
                controller: _controller,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.fitWidth,
                fill: backgroundColor,
                subtitleViewConfiguration: buildPlayerSubtitleViewConfiguration(
                  context: context,
                  preference: subtitlePreference,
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
                  subtitleState: _subtitleStateNotifier.value,
                  currentRate: _playbackRate.currentRate,
                  isApplyingSubtitleListenable: _isApplyingSubtitleNotifier,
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
                    await _handleSubtitleSelected(subtitleId);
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

    return ValueListenableBuilder<bool>(
      valueListenable: _isSurfaceReady,
      child: player,
      builder: (context, isReady, child) => Stack(
        fit: StackFit.expand,
        children: [
          child!,
          if (!isReady)
            Positioned.fill(
              child: ColoredBox(
                key: const Key('movie-player-surface-ready-mask'),
                color: backgroundColor,
                child: Center(
                  child: VideoLoadingIndicator(
                    label: AppLocalizations.of(
                      context,
                    ).widgetMoviePlayerLoading,
                  ),
                ),
              ),
            ),
          if (_hasPlaybackError)
            MoviePlayerPlaybackErrorOverlay(
              onRetry: _retryPlayback,
              interleaveAbnormal: _interleaveSignal != null,
              interleaveMode: _interleaveMode,
              onRetrySplitAudio:
                  _interleaveSignal != null &&
                      _interleaveMode == MoviePlayerInterleaveMode.normal &&
                      !_hasConfirmedNoAudioTrack
                  ? () => _reloadWithInterleaveMode(
                      MoviePlayerInterleaveMode.splitAudio,
                    )
                  : null,
              onRetryWithoutAudio:
                  _interleaveMode == MoviePlayerInterleaveMode.splitAudio
                  ? () => _reloadWithInterleaveMode(
                      MoviePlayerInterleaveMode.audioDisabled,
                    )
                  : null,
              onRetryNormal: _interleaveMode != MoviePlayerInterleaveMode.normal
                  ? () => _reloadWithInterleaveMode(
                      MoviePlayerInterleaveMode.normal,
                    )
                  : null,
            ),
          if ((!isReady || _hasPlaybackError) && widget.onBackPressed != null)
            MoviePlayerBackOverlay(onPressed: widget.onBackPressed!),
          if (_shouldShowInterleaveBanner)
            Positioned(
              top:
                  MediaQuery.of(context).padding.top +
                  context.appOverlayTokens.playerControlBarTopInset +
                  56 +
                  context.appSpacing.sm,
              left: context.appSpacing.md,
              right: context.appSpacing.md,
              child: SafeArea(
                top: false,
                bottom: false,
                child: MoviePlayerInterleaveBanner(
                  interleaveMode: _interleaveMode,
                  splitAudioFailed: _splitAudioFailed,
                  compact: widget.compactControls,
                  onTrySplitAudio:
                      _interleaveMode == MoviePlayerInterleaveMode.normal &&
                          !_hasConfirmedNoAudioTrack
                      ? () => _reloadWithInterleaveMode(
                          MoviePlayerInterleaveMode.splitAudio,
                        )
                      : null,
                  onTryWithoutAudio:
                      _interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
                          _splitAudioFailed
                      ? () => _reloadWithInterleaveMode(
                          MoviePlayerInterleaveMode.audioDisabled,
                        )
                      : null,
                  onRestoreNormal:
                      _interleaveMode != MoviePlayerInterleaveMode.normal
                      ? () => _reloadWithInterleaveMode(
                          MoviePlayerInterleaveMode.normal,
                        )
                      : null,
                  onDismiss: () {
                    if (!_interleaveBannerDismissed) {
                      setState(() => _interleaveBannerDismissed = true);
                    }
                  },
                ),
              ),
            ),
        ],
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

class MoviePlayerInterleaveBanner extends StatelessWidget {
  const MoviePlayerInterleaveBanner({
    super.key,
    required this.interleaveMode,
    required this.onDismiss,
    this.splitAudioFailed = false,
    this.compact = false,
    this.onTrySplitAudio,
    this.onTryWithoutAudio,
    this.onRestoreNormal,
  });

  final MoviePlayerInterleaveMode interleaveMode;
  final bool splitAudioFailed;
  final bool compact;
  final VoidCallback onDismiss;
  final VoidCallback? onTrySplitAudio;
  final VoidCallback? onTryWithoutAudio;
  final VoidCallback? onRestoreNormal;

  bool get _isNeutralStatus =>
      interleaveMode == MoviePlayerInterleaveMode.audioDisabled ||
      (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          !splitAudioFailed);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final colorScheme = Theme.of(context).colorScheme;
    final isNeutral = _isNeutralStatus;
    final foregroundColor = isNeutral
        ? context.appTextPalette.onMedia
        : colorScheme.onErrorContainer;
    final backgroundColor = isNeutral
        ? colors.mediaOverlayStrong
        : colorScheme.errorContainer;
    final message = switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal =>
        l10n.widgetMoviePlayerInterleaveWarning,
      MoviePlayerInterleaveMode.splitAudio =>
        splitAudioFailed
            ? l10n.widgetMoviePlayerInterleaveSplitFailedBanner
            : l10n.widgetMoviePlayerInterleaveSplitActiveBanner,
      MoviePlayerInterleaveMode.audioDisabled =>
        l10n.widgetMoviePlayerInterleaveAudioDisabledBanner,
    };
    final icon = switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal => Icons.warning_amber_rounded,
      MoviePlayerInterleaveMode.splitAudio =>
        splitAudioFailed
            ? Icons.warning_amber_rounded
            : Icons.graphic_eq_rounded,
      MoviePlayerInterleaveMode.audioDisabled => Icons.volume_off_rounded,
    };
    final actionButton = _buildActionButton(l10n);
    final closeButton = IconButton(
      key: const Key('movie-player-interleave-dismiss'),
      tooltip: l10n.widgetMoviePlayerInterleaveDismiss,
      onPressed: onDismiss,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      icon: Icon(
        Icons.close,
        size: context.appComponentTokens.iconSizeXs,
        color: foregroundColor,
      ),
    );
    final text = Text(
      message,
      style: context.appText.body.copyWith(color: foregroundColor),
    );

    return Container(
      key: const Key('movie-player-interleave-warning'),
      padding: EdgeInsets.only(
        left: spacing.md,
        top: spacing.sm,
        bottom: spacing.sm,
        right: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: context.appRadius.mdBorder,
        border: isNeutral ? Border.all(color: colors.mediaOverlayBorder) : null,
      ),
      child: compact && actionButton != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      icon,
                      size: context.appComponentTokens.iconSizeSm,
                      color: foregroundColor,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(child: text),
                    closeButton,
                  ],
                ),
                SizedBox(height: spacing.xs),
                Align(alignment: Alignment.centerRight, child: actionButton),
              ],
            )
          : Row(
              children: [
                Icon(
                  icon,
                  size: context.appComponentTokens.iconSizeSm,
                  color: foregroundColor,
                ),
                SizedBox(width: spacing.sm),
                Expanded(child: text),
                if (actionButton != null) ...[
                  SizedBox(width: spacing.sm),
                  actionButton,
                ],
                SizedBox(width: spacing.xs),
                closeButton,
              ],
            ),
    );
  }

  Widget? _buildActionButton(AppLocalizations l10n) {
    return switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal =>
        onTrySplitAudio == null
            ? null
            : AppButton(
                key: const Key('movie-player-interleave-try-split'),
                label: l10n.widgetMoviePlayerInterleaveTrySplit,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onTrySplitAudio,
              ),
      MoviePlayerInterleaveMode.splitAudio when splitAudioFailed =>
        onTryWithoutAudio == null
            ? null
            : AppButton(
                key: const Key('movie-player-interleave-try-no-audio'),
                label: l10n.widgetMoviePlayerInterleaveTryNoAudio,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onTryWithoutAudio,
              ),
      MoviePlayerInterleaveMode.splitAudio =>
        onRestoreNormal == null
            ? null
            : AppButton(
                label: l10n.widgetMoviePlayerInterleaveRestoreNormal,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onRestoreNormal,
              ),
      MoviePlayerInterleaveMode.audioDisabled =>
        onRestoreNormal == null
            ? null
            : AppButton(
                label: l10n.widgetMoviePlayerInterleaveRestoreAudio,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onRestoreNormal,
              ),
    };
  }
}

class MoviePlayerPlaybackErrorOverlay extends StatelessWidget {
  const MoviePlayerPlaybackErrorOverlay({
    super.key,
    required this.onRetry,
    this.interleaveAbnormal = false,
    this.interleaveMode = MoviePlayerInterleaveMode.normal,
    this.onRetrySplitAudio,
    this.onRetryWithoutAudio,
    this.onRetryNormal,
  });

  final VoidCallback onRetry;
  final bool interleaveAbnormal;
  final MoviePlayerInterleaveMode interleaveMode;
  final VoidCallback? onRetrySplitAudio;
  final VoidCallback? onRetryWithoutAudio;
  final VoidCallback? onRetryNormal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final extraButtons = <Widget>[
      if (interleaveMode == MoviePlayerInterleaveMode.normal &&
          interleaveAbnormal &&
          onRetrySplitAudio != null)
        AppButton(
          key: const Key('movie-player-playback-error-try-split'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveTrySplit,
          onPressed: onRetrySplitAudio,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          onRetryWithoutAudio != null)
        AppButton(
          key: const Key('movie-player-playback-error-try-no-audio'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveTryNoAudio,
          onPressed: onRetryWithoutAudio,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          onRetryNormal != null)
        AppButton(
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveRestoreNormal,
          onPressed: onRetryNormal,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.audioDisabled &&
          onRetryNormal != null)
        AppButton(
          key: const Key('movie-player-playback-error-restore-audio'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveRestoreAudio,
          onPressed: onRetryNormal,
        ),
    ];
    final message = switch (interleaveMode) {
      MoviePlayerInterleaveMode.audioDisabled =>
        l10n.widgetMoviePlayerInterleaveAudioDisabledErrorHint,
      MoviePlayerInterleaveMode.splitAudio =>
        l10n.widgetMoviePlayerInterleaveSplitFailedErrorHint,
      MoviePlayerInterleaveMode.normal =>
        interleaveAbnormal
            ? l10n.widgetMoviePlayerInterleaveErrorHint
            : l10n.widgetMoviePlayerPlaybackUnavailable,
    };

    return ColoredBox(
      key: const Key('movie-player-playback-error-overlay'),
      color: context.appColors.movieDetailHeroBackgroundStart,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: context.appComponentTokens.iconSizeLg,
                color: context.appTextPalette.onMedia,
              ),
              SizedBox(height: context.appSpacing.md),
              Text(
                l10n.widgetMoviePlayerPlaybackFailed,
                textAlign: TextAlign.center,
                style: context.appText.title.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
              SizedBox(height: context.appSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: context.appText.body.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
              SizedBox(height: context.appSpacing.lg),
              Wrap(
                spacing: context.appSpacing.sm,
                runSpacing: context.appSpacing.sm,
                alignment: WrapAlignment.center,
                children: [
                  AppButton(
                    variant: AppButtonVariant.primary,
                    label: l10n.commonRetry,
                    onPressed: onRetry,
                  ),
                  ...extraButtons,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
