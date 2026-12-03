import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_mobile_drawers.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_speed_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_subtitle_button.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';

/// 播放器窗口态顶栏：左「返回 + 番号」，右「视频信息」/方向锁。
List<Widget> buildMoviePlayerTopControls({
  required String movieNumber,
  required VoidCallback? onBackPressed,
  VoidCallback? onInfoPressed,
  bool compact = false,
  List<Widget> trailingControls = const <Widget>[],
  PlayerOrientationLock? orientationLock,
}) {
  if (onBackPressed == null &&
      onInfoPressed == null &&
      trailingControls.isEmpty &&
      orientationLock == null) {
    return const <Widget>[];
  }
  final resolvedTrailing = <Widget>[
    if (onInfoPressed != null) MoviePlayerInfoButton(onPressed: onInfoPressed),
    ...trailingControls,
    if (orientationLock != null)
      MoviePlayerOrientationLockButton(lock: orientationLock),
  ];

  if (resolvedTrailing.isEmpty) {
    return <Widget>[
      if (onBackPressed != null)
        MoviePlayerBackWithNumberControl(
          onPressed: onBackPressed,
          movieNumber: movieNumber,
          compact: compact,
        ),
    ];
  }

  return <Widget>[
    if (onBackPressed != null)
      Expanded(
        child: MoviePlayerBackWithNumberControl(
          onPressed: onBackPressed,
          movieNumber: movieNumber,
          compact: compact,
          flexibleNumber: true,
        ),
      )
    else
      const Spacer(),
    ...resolvedTrailing,
  ];
}

List<Widget> buildMoviePlayerMobileBottomControls({
  required MoviePlayerMobileDrawerType? activeDrawer,
  required ValueListenable<MoviePlayerMobileSpeedDisplayState>
  speedDisplayListenable,
  required VoidCallback onSpeedButtonPressed,
  required VoidCallback onSubtitleButtonPressed,
  bool includeDrawerButtons = true,
  bool compact = false,
}) {
  return <Widget>[
    const MaterialPlayOrPauseButton(),
    if (!compact) const MaterialDesktopVolumeButton(),
    const MaterialPositionIndicator(),
    const Spacer(),
    if (includeDrawerButtons)
      ...buildMoviePlayerMobileDrawerToggleButtons(
        activeDrawer: activeDrawer,
        speedDisplayListenable: speedDisplayListenable,
        onSpeedButtonPressed: onSpeedButtonPressed,
        onSubtitleButtonPressed: onSubtitleButtonPressed,
      ),
  ];
}

List<Widget> buildMoviePlayerDesktopBottomControls({
  required double currentRate,
  required bool hasExplicitSelection,
  required Future<void> Function(double rate) onRateSelected,
  required ValueListenable<MoviePlayerSubtitleState> subtitleStateListenable,
  required ValueListenable<bool> isApplyingListenable,
  required Future<void> Function(int? subtitleId) onSubtitleSelected,
  List<Widget> quickActions = const <Widget>[],
}) {
  return <Widget>[
    const MaterialPlayOrPauseButton(),
    const MaterialDesktopVolumeButton(),
    const MaterialPositionIndicator(),
    const Spacer(),
    ...quickActions,
    MoviePlayerSpeedButton(
      currentRate: currentRate,
      hasExplicitSelection: hasExplicitSelection,
      onRateSelected: onRateSelected,
    ),
    MoviePlayerSubtitleButton(
      subtitleStateListenable: subtitleStateListenable,
      isApplyingListenable: isApplyingListenable,
      onSubtitleSelected: onSubtitleSelected,
    ),
    const PlayerAppFullscreenButton(),
  ];
}
