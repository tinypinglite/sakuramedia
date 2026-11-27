import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_menu_widgets.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

enum MoviePlayerMobileDrawerType { speed, subtitle }

class MoviePlayerMobileSpeedDisplayState {
  const MoviePlayerMobileSpeedDisplayState({
    required this.rate,
    required this.hasExplicitSelection,
  });

  final double rate;
  final bool hasExplicitSelection;
}

const Duration _moviePlayerMobileDrawerAnimationDuration = Duration(
  milliseconds: 220,
);

List<Widget> buildMoviePlayerMobileDrawerToggleButtons({
  required MoviePlayerMobileDrawerType? activeDrawer,
  required ValueListenable<MoviePlayerMobileSpeedDisplayState>
  speedDisplayListenable,
  required VoidCallback onSpeedButtonPressed,
  required VoidCallback onSubtitleButtonPressed,
}) {
  return <Widget>[
    ValueListenableBuilder<MoviePlayerMobileSpeedDisplayState>(
      valueListenable: speedDisplayListenable,
      builder: (context, speedDisplay, _) {
        final showsRateLabel =
            speedDisplay.hasExplicitSelection ||
            (speedDisplay.rate - 1.0).abs() >= 0.001;
        return MoviePlayerControlTextButton(
          key: const Key('movie-player-mobile-speed-button'),
          label: showsRateLabel
              ? formatMoviePlayerPlaybackRateLabel(speedDisplay.rate)
              : AppLocalizations.of(context).widgetMoviePlayerSpeed,
          active: activeDrawer == MoviePlayerMobileDrawerType.speed,
          onTap: onSpeedButtonPressed,
        );
      },
    ),
    Builder(
      builder: (context) => MoviePlayerControlTextButton(
        key: const Key('movie-player-mobile-subtitle-button'),
        label: AppLocalizations.of(context).widgetMoviePlayerSubtitle,
        active: activeDrawer == MoviePlayerMobileDrawerType.subtitle,
        onTap: onSubtitleButtonPressed,
      ),
    ),
  ];
}

Widget buildMoviePlayerMobileDrawerOverlay({
  required BuildContext context,
  required MoviePlayerMobileDrawerType? activeDrawer,
  required MoviePlayerSubtitleState subtitleState,
  required double currentRate,
  required ValueListenable<bool> isApplyingSubtitleListenable,
  required VoidCallback onDismiss,
  required Future<void> Function(double rate) onRateSelected,
  required Future<void> Function(int subtitleId) onSubtitleSelected,
}) {
  final overlayTokens = context.appOverlayTokens;
  return _buildSideDrawerHost(
    context: context,
    layerKey: const Key('movie-player-mobile-drawer-layer'),
    dismissAreaKey: const Key('movie-player-mobile-drawer-dismiss-area'),
    ignoring: activeDrawer == null,
    onDismiss: onDismiss,
    child: switch (activeDrawer) {
      MoviePlayerMobileDrawerType.speed => _MoviePlayerSideDrawerSurface(
        key: const ValueKey<String>('movie-player-mobile-speed-drawer'),
        width: overlayTokens.playerDrawerWidth,
        scrollable: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: overlayTokens.drawerVerticalPadding,
          ),
          child: MoviePlayerSpeedOptionList(
            keyPrefix: 'movie-player-mobile-speed-drawer',
            currentRate: currentRate,
            focusRing: false,
            onRateSelected: (rate) => unawaited(onRateSelected(rate)),
          ),
        ),
      ),
      MoviePlayerMobileDrawerType.subtitle => AppSurfaceStyleScope(
        key: const ValueKey<String>('movie-player-mobile-subtitle-drawer'),
        style: AppSurfaceStyle.flat,
        child: _MoviePlayerSideDrawerSurface(
          width: overlayTokens.playerDrawerWidth,
          scrollable: true,
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: overlayTokens.drawerVerticalPadding,
            ),
            child: MoviePlayerSubtitleMenuBody(
              keyPrefix: 'movie-player-mobile-subtitle-drawer',
              subtitleState: subtitleState,
              isApplyingListenable: isApplyingSubtitleListenable,
              focusRing: false,
              disableSettingsWhileApplying: false,
              onSubtitleSelected: (id) => unawaited(onSubtitleSelected(id)),
            ),
          ),
        ),
      ),
      null => const SizedBox.shrink(
        key: ValueKey<String>('movie-player-mobile-drawer-closed'),
      ),
    },
  );
}

Widget buildMoviePlayerInfoSideDrawerOverlay({
  required BuildContext context,
  required bool isOpen,
  required VoidCallback onDismiss,
  required ValueListenable<MoviePlayerPlaybackInfoSnapshot> infoListenable,
  MoviePlayerMediaInfo? mediaInfo,
}) {
  final overlayTokens = context.appOverlayTokens;
  return _buildSideDrawerHost(
    context: context,
    layerKey: const Key('movie-player-info-side-drawer-layer'),
    dismissAreaKey: const Key('movie-player-info-side-drawer-dismiss-area'),
    ignoring: !isOpen,
    onDismiss: onDismiss,
    child: isOpen
        ? _MoviePlayerSideDrawerSurface(
            key: const ValueKey<String>('movie-player-info-side-drawer'),
            width: overlayTokens.playerInfoDrawerWidth,
            padding: EdgeInsets.all(context.appSpacing.md),
            child: MoviePlayerPlaybackInfoPanel(
              infoListenable: infoListenable,
              mediaInfo: mediaInfo,
            ),
          )
        : const SizedBox.shrink(
            key: ValueKey<String>('movie-player-info-side-drawer-closed'),
          ),
  );
}

Widget _buildSideDrawerHost({
  required BuildContext context,
  required Key layerKey,
  required Key dismissAreaKey,
  required bool ignoring,
  required VoidCallback onDismiss,
  required Widget child,
}) {
  final overlayTokens = context.appOverlayTokens;
  return IgnorePointer(
    key: layerKey,
    ignoring: ignoring,
    child: GestureDetector(
      key: dismissAreaKey,
      behavior: HitTestBehavior.opaque,
      onTap: onDismiss,
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: overlayTokens.playerDrawerHorizontalInset,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: AnimatedSwitcher(
              duration: _moviePlayerMobileDrawerAnimationDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class _MoviePlayerSideDrawerSurface extends StatelessWidget {
  const _MoviePlayerSideDrawerSurface({
    super.key,
    required this.width,
    required this.child,
    this.padding,
    this.scrollable = false,
  });

  final double width;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return AppSurface(
      width: width,
      height: double.infinity,
      borderRadius: BorderRadius.horizontal(
        left: Radius.circular(overlayTokens.surfaceRadius),
      ),
      role: AppSurfaceRole.popover,
      padding: padding,
      child: scrollable ? SingleChildScrollView(child: child) : child,
    );
  }
}
