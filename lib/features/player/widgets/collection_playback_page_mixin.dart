import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/features/player/widgets/collapsible_player_split_view.dart';
import 'package:sakuramedia/features/player/widgets/collection_filmstrip_controller.dart';
import 'package:sakuramedia/features/player/widgets/episode_selector_overlay.dart';
import 'package:sakuramedia/features/player/widgets/merged_position_indicator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_video_fit_button.dart';
import 'package:sakuramedia/features/player/widgets/player_quick_actions.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';

/// 合集连播底栏：含上一首 / 下一首 + 全屏左侧的「选集」按钮。
List<Widget> buildCollectionPlayBottomControls({
  required bool useTouchOptimizedControls,
  required VoidCallback onOpenEpisodes,
  bool includeEpisodeButton = true,
  Widget? progressIndicator,
  List<Widget> desktopQuickActions = const <Widget>[],
}) {
  final middle = progressIndicator != null
      ? <Widget>[progressIndicator]
      : const <Widget>[MaterialPositionIndicator(), Spacer()];
  if (useTouchOptimizedControls) {
    return <Widget>[
      const MaterialSkipPreviousButton(),
      const MaterialPlayOrPauseButton(),
      const MaterialSkipNextButton(),
      ...middle,
      if (includeEpisodeButton)
        MaterialCustomButton(
          onPressed: onOpenEpisodes,
          icon: const Icon(Icons.playlist_play_rounded),
        ),
    ];
  }
  return <Widget>[
    const MaterialDesktopSkipPreviousButton(),
    const SakuraDesktopPlayOrPauseButton(),
    const MaterialDesktopSkipNextButton(),
    const SakuraDesktopVolumeButton(),
    ...middle,
    ...desktopQuickActions,
    if (includeEpisodeButton)
      MaterialDesktopCustomButton(
        onPressed: onOpenEpisodes,
        icon: const Icon(Icons.playlist_play_rounded),
      ),
    const PlayerAppFullscreenButton(),
  ];
}

/// 合集连播与影片合播共享的播放装配与「整部合集」关键帧面板接线。
mixin CollectionPlaybackPageMixin<T extends StatefulWidget> on State<T> {
  final PlayerQuickActionController quickActions =
      PlayerQuickActionController();
  bool playbackMutationInProgress = false;

  Player? player;
  VideoController? videoController;
  CollectionFilmstripController? filmstrip;
  int currentIndex = 0;
  bool isEpisodePanelOpen = false;
  List<int> episodeDurationsSeconds = const <int>[];

  StreamSubscription<Playlist>? _playlistSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _pendingSeekSub;
  ({int episodeIndex, int offsetSeconds})? _pendingSeek;

  void openEpisodePanel() {
    if (isEpisodePanelOpen) return;
    setState(() => isEpisodePanelOpen = true);
  }

  void closeEpisodePanel() {
    if (!isEpisodePanelOpen) return;
    setState(() => isEpisodePanelOpen = false);
  }

  void attachPlayback({
    required Player player,
    required VideoController videoController,
    required CollectionFilmstripController filmstrip,
    required int startIndex,
    List<int> episodeDurationsSeconds = const <int>[],
  }) {
    this.player = player;
    this.videoController = videoController;
    this.filmstrip = filmstrip;
    this.episodeDurationsSeconds = episodeDurationsSeconds;
    currentIndex = startIndex;
    _playlistSub = player.stream.playlist.listen(_handlePlaylist);
    _positionSub = player.stream.position.listen((position) {
      if (!playbackMutationInProgress) {
        filmstrip.updatePosition(
          player.state.playlist.index,
          position.inSeconds,
        );
      }
    });
  }

  void disposePlayback() {
    quickActions.dispose();
    _playlistSub?.cancel();
    _positionSub?.cancel();
    _pendingSeekSub?.cancel();
    filmstrip?.dispose();
    player?.dispose();
    player = null;
    videoController = null;
    filmstrip = null;
  }

  void addCurrentFilmstripMoment(WidgetRef ref) {
    quickActions.addCurrentMoment(
      context: context,
      ref: ref,
      resolveThumbnail: () => filmstrip?.currentThumbnail,
    );
  }

  Future<void> jumpTo(int index) async {
    if (playbackMutationInProgress) return;
    _clearPendingSeek();
    await player?.jump(index);
  }

  void _handlePlaylist(Playlist playlist) {
    if (!mounted || playbackMutationInProgress) {
      return;
    }
    if (playlist.index != currentIndex) {
      setState(() => currentIndex = playlist.index);
    }
    final pending = _pendingSeek;
    final activePlayer = player;
    if (pending != null &&
        activePlayer != null &&
        playlist.index == pending.episodeIndex) {
      _pendingSeek = null;
      _armPendingSeek(activePlayer, pending.offsetSeconds);
    }
  }

  void _armPendingSeek(Player activePlayer, int offsetSeconds) {
    _pendingSeekSub?.cancel();
    _pendingSeekSub = activePlayer.stream.position.listen((_) {
      _pendingSeekSub?.cancel();
      _pendingSeekSub = null;
      activePlayer.seek(Duration(seconds: offsetSeconds));
    });
  }

  /// 持久化成功后原位更新队列；仅删除正在使用的媒体时先释放源。
  Future<void> removePlaybackEpisode(
    int index, {
    required bool deleteMedia,
    required Future<void> Function() persist,
    required VoidCallback onRemoved,
  }) async {
    final activePlayer = player!;
    if (playbackMutationInProgress) return;
    playbackMutationInProgress = true;
    _clearPendingSeek();
    final original = activePlayer.state.playlist;
    final originalPosition = activePlayer.state.position;
    final wasPlaying = activePlayer.state.playing;
    final releaseSource = deleteMedia && original.index == index;
    var committed = false;
    try {
      if (releaseSource) await activePlayer.stop();
      await persist();
      committed = true;
      onRemoved();
      if (!mounted) return;
      final current = releaseSource
          ? original.index
          : activePlayer.state.playlist.index;
      final removingCurrent = current == index;
      final remaining = original.medias.toList()..removeAt(index);
      if (remaining.isEmpty) {
        if (!releaseSource) await activePlayer.stop();
      } else if (releaseSource) {
        await activePlayer.open(
          Playlist(remaining, index: index.clamp(0, remaining.length - 1)),
          play: wasPlaying && index < remaining.length,
        );
      } else {
        final keepPlaying = activePlayer.state.playing;
        await activePlayer.remove(index);
        if (removingCurrent) {
          if (index == remaining.length) {
            await activePlayer.jump(remaining.length - 1);
            await activePlayer.pause();
          } else if (keepPlaying) {
            await activePlayer.play();
          } else {
            await activePlayer.pause();
          }
        }
      }
    } catch (_) {
      if (!committed && releaseSource && mounted) {
        await activePlayer.open(original, play: wasPlaying);
        if (mounted && originalPosition > Duration.zero) {
          if (activePlayer.state.duration > Duration.zero) {
            await activePlayer.seek(originalPosition);
          } else {
            _pendingSeekSub = activePlayer.stream.duration.listen((duration) {
              if (duration <= Duration.zero) return;
              _clearPendingSeek();
              activePlayer.seek(originalPosition);
            });
          }
        }
      }
      rethrow;
    } finally {
      if (committed && mounted) {
        episodeDurationsSeconds = episodeDurationsSeconds.toList()
          ..removeAt(index);
        filmstrip?.removeEpisode(index);
      }
      playbackMutationInProgress = false;
      if (mounted) {
        currentIndex = activePlayer.state.playlist.index;
        filmstrip?.updatePosition(
          currentIndex,
          activePlayer.state.position.inSeconds,
        );
        setState(() {});
      }
    }
  }

  /// 点击「整部合集」缩略图：定位到该帧所属集的对应时间（必要时跨集）。
  void seekToFrame(int globalIndex) {
    final target = filmstrip?.resolveTarget(globalIndex);
    if (target == null) {
      return;
    }
    _seekToEpisodeOffset(target.episodeIndex, target.offsetSeconds);
  }

  /// 合并模式拖进度条：把「虚拟总秒」解到目标集 + 集内 offset 并跳转。
  void seekToGlobalSeconds(int globalSeconds) {
    final durations = episodeDurationsSeconds;
    if (durations.isEmpty) {
      return;
    }
    final clamped = globalSeconds < 0 ? 0 : globalSeconds;
    var cumulative = 0;
    var targetEpisode = durations.length - 1;
    var offsetSeconds = 0;
    for (var i = 0; i < durations.length; i++) {
      final duration = durations[i] > 0 ? durations[i] : 0;
      if (clamped < cumulative + duration) {
        targetEpisode = i;
        offsetSeconds = clamped - cumulative;
        break;
      }
      cumulative += duration;
      if (i == durations.length - 1) {
        offsetSeconds = duration > 0 ? duration - 1 : 0;
      }
    }
    _seekToEpisodeOffset(targetEpisode, offsetSeconds);
  }

  void _seekToEpisodeOffset(int episodeIndex, int offsetSeconds) {
    final activePlayer = player;
    if (activePlayer == null || playbackMutationInProgress) {
      return;
    }
    final target = (episodeIndex: episodeIndex, offsetSeconds: offsetSeconds);
    final currentEpisode =
        _pendingSeek?.episodeIndex ?? activePlayer.state.playlist.index;
    if (episodeIndex == currentEpisode) {
      if (_pendingSeek != null) {
        _pendingSeek = target;
      } else {
        _clearPendingSeek();
        activePlayer.seek(Duration(seconds: offsetSeconds));
      }
      return;
    }
    _clearPendingSeek();
    _pendingSeek = target;
    activePlayer.jump(episodeIndex);
  }

  void _clearPendingSeek() {
    _pendingSeek = null;
    _pendingSeekSub?.cancel();
    _pendingSeekSub = null;
  }

  Future<void> openAnchoredEpisodeSelector({
    required GlobalKey<VideoState> videoKey,
    required int Function() itemCount,
    required int Function() currentIndex,
    required String Function(BuildContext panelContext) titleBuilder,
    required Widget Function(BuildContext panelContext, int index) itemBuilder,
    ValueListenable<int>? revisionListenable,
  }) async {
    if (isEpisodePanelOpen) return;
    isEpisodePanelOpen = true;
    try {
      await showAnchoredEpisodeSelectorDialog(
        context: context,
        videoKey: videoKey,
        player: player!,
        revisionListenable: revisionListenable,
        itemCount: itemCount,
        currentIndex: currentIndex,
        titleBuilder: titleBuilder,
        itemBuilder: itemBuilder,
      );
    } finally {
      isEpisodePanelOpen = false;
    }
  }

  Widget buildCollectionSplitView({
    required bool mobile,
    required Widget left,
    void Function(int index, Offset globalPosition)? onThumbnailMenuRequested,
    ThumbnailGridLayout filmstripLayout = ThumbnailGridLayout.uniform16x9,
  }) {
    return PlayerSplitLayout(
      leftBackgroundColor: Colors.black,
      collapsible: true,
      panelAvailable: filmstrip != null,
      collapseWhenPortrait: mobile,
      left: left,
      right: buildFilmstripPanel(
        onThumbnailMenuRequested: onThumbnailMenuRequested,
        layout: filmstripLayout,
      ),
    );
  }

  Widget buildMergedThemedVideoPlayer({
    required BuildContext context,
    required GlobalKey<VideoState> videoKey,
    required bool mobile,
    required PlayerOrientationLock? orientationLock,
    required Object? playbackSessionKey,
    required VoidCallback onBackPressed,
    required String Function() titleBuilder,
    required VoidCallback onOpenEpisodes,
    List<Widget> trailingControls = const <Widget>[],
    PlayerQuickActionControls? quickActionControls,
    ValueListenable<int>? progressRevision,
  }) {
    Widget buildTitle() => StreamBuilder<Playlist>(
      stream: player!.stream.playlist,
      builder: (_, _) => Text(
        titleBuilder(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.appText.body.copyWith(
          color: context.appTextPalette.onMedia,
        ),
      ),
    );
    Widget buildProgressIndicator() => MergedPositionIndicator(
      player: player!,
      episodeDurationsSeconds: episodeDurationsSeconds,
      onSeekGlobalSeconds: seekToGlobalSeconds,
    );
    return ThemedVideoPlayer(
      videoStateKey: videoKey,
      videoController: videoController!,
      useTouchOptimizedControls: mobile,
      guardInitialSeek: true,
      hasRightPanel: true,
      orientationLock: orientationLock,
      playbackSessionKey: playbackSessionKey,
      displaySeekBar: false,
      mobilePrimaryButtonBar: quickActionControls?.mobilePrimaryButtonBar,
      extraKeyboardShortcuts: quickActionControls?.shortcuts,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: '',
          onBackPressed: onBackPressed,
          includeShortcutsButton: false,
        ),
        Expanded(
          child: progressRevision == null
              ? buildTitle()
              : ValueListenableBuilder<int>(
                  valueListenable: progressRevision,
                  builder: (_, _, _) => buildTitle(),
                ),
        ),
        ...trailingControls,
        const MoviePlayerVideoFitButton(),
        const MoviePlayerShortcutsButton(),
        if (orientationLock != null)
          MoviePlayerOrientationLockButton(lock: orientationLock),
      ],
      bottomControls: buildCollectionPlayBottomControls(
        useTouchOptimizedControls: mobile,
        onOpenEpisodes: onOpenEpisodes,
        desktopQuickActions:
            quickActionControls?.desktopButtons ?? const <Widget>[],
        progressIndicator: progressRevision == null
            ? buildProgressIndicator()
            : ValueListenableBuilder<int>(
                valueListenable: progressRevision,
                builder: (_, _, _) => buildProgressIndicator(),
              ),
      ),
    );
  }

  Widget buildFilmstripPanel({
    void Function(int index, Offset globalPosition)? onThumbnailMenuRequested,
    ThumbnailGridLayout layout = ThumbnailGridLayout.uniform16x9,
  }) {
    final activeFilmstrip = filmstrip;
    if (activeFilmstrip == null) {
      return const SizedBox.expand();
    }
    return AnimatedBuilder(
      animation: activeFilmstrip,
      builder: (context, _) {
        return ValueListenableBuilder<int?>(
          valueListenable: activeFilmstrip.activeIndex,
          builder: (context, activeIndex, _) {
            return ThumbnailClipSelectionSection(
              showUsageHint: onThumbnailMenuRequested != null,
              state: ThumbnailSectionState(
                thumbnails: activeFilmstrip.thumbnails,
                isLoading: activeFilmstrip.isLoading,
                errorMessage: null,
                columns: activeFilmstrip.columns,
                activeIndex: activeIndex,
                isScrollLocked: activeFilmstrip.isScrollLocked,
                usesAutoColumns: activeFilmstrip.usesAutoColumns,
              ),
              style: ThumbnailSectionStyle(layout: layout),
              onAutoColumnsResolved: activeFilmstrip.applyAutoColumns,
              onColumnsChanged: activeFilmstrip.setColumns,
              onToggleScrollLock: activeFilmstrip.toggleScrollLock,
              onThumbnailTap: seekToFrame,
              onThumbnailMenuRequested: onThumbnailMenuRequested,
            );
          },
        );
      },
    );
  }
}
