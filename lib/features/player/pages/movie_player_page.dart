import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/clips/presentation/widgets/create_clip_dialog.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/player_viewport.dart';

const double _mobileDividerHandleBuffer = 12;

/// 影片应用内播放页（桌面 / 移动双端共用，通过 [mobile] 表达平台差异）。
class MoviePlayerPage extends ConsumerStatefulWidget {
  const MoviePlayerPage({
    super.key,
    required this.movieNumber,
    this.initialMediaId,
    this.initialPositionSeconds,
    this.fallbackPath,
    this.mobile = false,
  });

  final String movieNumber;
  final int? initialMediaId;
  final int? initialPositionSeconds;
  final String? fallbackPath;
  final bool mobile;

  @override
  ConsumerState<MoviePlayerPage> createState() => _MoviePlayerPageState();
}

class _MoviePlayerPageState extends ConsumerState<MoviePlayerPage> {
  late final MoviePlayerScope _scope;
  late final MoviePlayer _controller;
  late final MoviePlayerSurfaceController _surfaceController;

  MoviePlayerState get _playerState => ref.read(moviePlayerProvider(_scope));
  String get _imageSearchRoutePath =>
      widget.mobile ? mobileImageSearchPath : desktopImageSearchPath;

  @override
  void initState() {
    super.initState();
    _scope = MoviePlayerScope(
      movieNumber: widget.movieNumber,
      initialMediaId: widget.initialMediaId,
      initialPositionSeconds: widget.initialPositionSeconds,
      baseUrl: ref.read(sessionStoreProvider).baseUrl,
    );
    _controller = ref.read(moviePlayerProvider(_scope).notifier);
    _surfaceController = MoviePlayerSurfaceController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  @override
  void dispose() {
    unawaited(_controller.flushPlaybackProgress());
    _surfaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final playerState = ref.watch(moviePlayerProvider(_scope));

    return PlayerPageShell(
      mobile: widget.mobile,
      onBack: _handleBack,
      backgroundColorBuilder: (_, isAppFullscreen) =>
          (isAppFullscreen || widget.mobile)
          ? Colors.black
          : colors.movieDetailHeroBackgroundStart,
      builder: (context, orientationLock, isAppFullscreen, _) {
        final fullBleed = isAppFullscreen || widget.mobile;
        final content = _buildContent(context, playerState, orientationLock);
        // 进/退全屏保持同一种 widget 类型与 Key，避免 PlayerSurface 重建从头起播。
        return DecoratedBox(
          key: const Key('movie-player-page-frame'),
          decoration: BoxDecoration(
            color: fullBleed
                ? Colors.black
                : colors.movieDetailHeroBackgroundStart.withValues(alpha: 0.92),
            borderRadius: fullBleed
                ? BorderRadius.zero
                : context.appRadius.lgBorder,
          ),
          child: content,
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    MoviePlayerState playerState,
    PlayerOrientationLock? orientationLock,
  ) {
    if (playerState.isLoading) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: const MoviePlayerLoadingState(),
      );
    }
    if (playerState.errorMessage != null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: MoviePlayerErrorState(
          message: playerState.errorMessage!,
          onRetry: _controller.load,
        ),
      );
    }
    final primaryResolvedUrl = playerState.resolvedPlayUrl(_scope.baseUrl);
    final rightChild = playerState.selectedMedia == null
        ? const SizedBox.expand()
        : _buildThumbnailPanel();
    if (primaryResolvedUrl == null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        child: _buildSplitLayout(
          panelAvailable: playerState.selectedMedia != null,
          left: const MoviePlayerEmptyState(),
          right: rightChild,
        ),
      );
    }
    return _buildSplitLayout(
      panelAvailable: playerState.selectedMedia != null,
      left: PlayerAppFullscreenDoubleTap(
        enabled: !widget.mobile,
        child: LayoutBuilder(
          builder: (context, constraints) => _buildPlayerSurface(
            context,
            primaryResolvedUrl,
            orientationLock: orientationLock,
            compactControls: shouldUseCompactPlayerControls(
              constraints: constraints,
            ),
          ),
        ),
      ),
      right: rightChild,
    );
  }

  Widget _buildSplitLayout({
    required bool panelAvailable,
    required Widget left,
    required Widget right,
  }) {
    return PlayerSplitLayout(
      handleKey: const Key('movie-player-panel-handle'),
      leftPanelKey: const Key('movie-player-left-panel'),
      rightPanelKey: const Key('movie-player-thumbnail-panel'),
      dividerHandleBuffer: widget.mobile ? _mobileDividerHandleBuffer : 0,
      collapsible: true,
      panelAvailable: panelAvailable,
      collapseWhenPortrait: widget.mobile,
      left: left,
      right: right,
    );
  }

  Widget _buildPlayerSurface(
    BuildContext context,
    String resolvedUrl, {
    required PlayerOrientationLock? orientationLock,
    required bool compactControls,
  }) {
    final providerKey = _playerState.selectedMedia?.providerKey;
    return MoviePlayerSurface(
      movieNumber: widget.movieNumber,
      resolvedUrl: resolvedUrl,
      surfaceController: _surfaceController,
      initialPosition: _playerState.startupPlaybackPosition,
      resumePosition: _playerState.resumePlaybackPosition,
      onResumePromptResolved: _controller.resolveResumePrompt,
      onPositionChanged: _controller.handlePlaybackPosition,
      onPlayingChanged: _controller.handlePlaybackPlayingChanged,
      subtitleState: _playerState.subtitleState,
      onSubtitleSelectionChanged: _controller.setSelectedSubtitleId,
      onReloadRequested: (position) {
        unawaited(
          _controller.load(
            startupPosition: position > Duration.zero ? position : null,
          ),
        );
      },
      onBackPressed: _handleBack,
      compactControls: compactControls,
      useTouchOptimizedControls: widget.mobile,
      orientationLock: orientationLock,
      mediaInfo: _buildMediaInfo(),
      thumbnails: _playerState.thumbnails,
      playerProviderKey: providerKey,
    );
  }

  MoviePlayerMediaInfo? _buildMediaInfo() {
    final media = _playerState.selectedMedia;
    if (media == null) return null;
    final l10n = AppLocalizations.of(context);
    final source = media.providerKey?.trim();
    final resolution = media.resolution?.trim();
    return MoviePlayerMediaInfo(
      sourceLabel: (source != null && source.isNotEmpty) ? source : '--',
      libraryLabel: media.libraryId == null
          ? '--'
          : l10n.moviePageMediaLibraryLabel(media.libraryId!),
      fileSizeLabel: media.fileSizeBytes > 0
          ? formatFileSize(media.fileSizeBytes)
          : '--',
      durationLabel: media.durationSeconds > 0
          ? formatMediaTimecode(media.durationSeconds)
          : '--',
      resolutionLabel: (resolution != null && resolution.isNotEmpty)
          ? resolution
          : '--',
    );
  }

  Widget _buildThumbnailPanel() {
    return ValueListenableBuilder<int?>(
      valueListenable: _controller.activeThumbnailIndexListenable,
      builder: (context, activeIndex, _) {
        final state = _playerState;
        return ThumbnailClipSelectionSection(
          thumbnails: state.thumbnails,
          isLoading: state.isThumbnailLoading,
          errorMessage: state.thumbnailErrorMessage,
          columns: state.thumbnailColumns,
          activeIndex: activeIndex,
          isScrollLocked: state.isThumbnailScrollLocked,
          usesAutoColumns: state.usesAutoThumbnailColumns,
          onAutoColumnsResolved: _controller.applyAutoThumbnailColumns,
          onColumnsChanged: _controller.setThumbnailColumns,
          onToggleScrollLock: _controller.toggleThumbnailScrollLock,
          onThumbnailTap: (index) {
            if (_playerState.clipSelectionMode) {
              _controller.handleClipSelectionTap(index);
              return;
            }
            _controller.handleThumbnailTap(index);
            final item = _playerState.thumbnails[index];
            _surfaceController.seekTo(Duration(seconds: item.offsetSeconds));
          },
          onThumbnailMenuRequested: _showThumbnailActions,
          onRetry: _controller.loadThumbnails,
          clipSelection: ThumbnailClipSelection(
            active: state.clipSelectionMode,
            startIndex: state.clipStartIndex,
            endIndex: state.clipEndIndex,
            startSeconds: state.clipStartThumbnail?.offsetSeconds,
            endSeconds: state.clipEndThumbnail?.offsetSeconds,
            durationSeconds: state.clipSelectionDurationSeconds,
            canCreate: state.canCreateClip,
            onToggleMode: _controller.toggleClipSelectionMode,
            onCreate: _handleCreateClip,
            onClear: _controller.clearClipSelection,
          ),
        );
      },
    );
  }

  Future<void> _handleCreateClip() async {
    final media = _playerState.selectedMedia;
    final start = _playerState.clipStartThumbnail;
    final end = _playerState.clipEndThumbnail;
    if (media == null || start == null || end == null) return;
    final created = await showCreateClipDialog(
      context,
      mediaId: media.mediaId,
      movieNumber: widget.movieNumber,
      startThumbnailId: start.thumbnailId,
      endThumbnailId: end.thumbnailId,
      startSeconds: start.offsetSeconds,
      endSeconds: end.offsetSeconds,
    );
    if (!mounted || created == null) return;
    showToast(
      AppLocalizations.of(context).moviePageClipCreated,
      tone: AppToastTone.success,
    );
    _controller.toggleClipSelectionMode();
  }

  void _handleBack() {
    popPlayerRoute(
      context,
      fallbackPath:
          widget.fallbackPath ??
          DesktopRoutes.movieDetail(movieNumber: widget.movieNumber).location,
    );
  }

  Future<void> _showThumbnailActions(int index, Offset globalPosition) async {
    final thumbnails = _playerState.thumbnails;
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
      imageSearchFallbackPath: DesktopRoutes.moviePlayer(
        movieNumber: widget.movieNumber,
        mediaId: _playerState.selectedMedia?.mediaId,
        positionSeconds: _controller.currentPlaybackSeconds,
      ).location,
      onPlay: () async {
        _controller.handleThumbnailTap(index);
        _surfaceController.seekTo(Duration(seconds: thumbnail.offsetSeconds));
        _surfaceController.play();
      },
    );
  }
}
