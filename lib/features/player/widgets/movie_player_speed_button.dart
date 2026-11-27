import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_menu_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

export 'package:sakuramedia/features/player/widgets/movie_player_menu_widgets.dart'
    show kMoviePlayerPlaybackRates, formatMoviePlayerPlaybackRateLabel;

class MoviePlayerSpeedButton extends StatefulWidget {
  const MoviePlayerSpeedButton({
    super.key,
    required this.currentRate,
    required this.hasExplicitSelection,
    required this.onRateSelected,
  });

  final double currentRate;
  final bool hasExplicitSelection;
  final Future<void> Function(double rate) onRateSelected;

  @override
  State<MoviePlayerSpeedButton> createState() => _MoviePlayerSpeedButtonState();
}

class _MoviePlayerSpeedButtonState extends State<MoviePlayerSpeedButton>
    with MoviePlayerOverlayLockMixin<MoviePlayerSpeedButton> {
  final AppGlassAnchoredMenuController _menuController =
      AppGlassAnchoredMenuController();

  bool _isSelectingRate = false;
  late double _displayRate;
  late bool _displayHasExplicitSelection;

  bool get _canOpenMenu => !_isSelectingRate;

  @override
  void initState() {
    super.initState();
    _displayRate = widget.currentRate;
    _displayHasExplicitSelection = widget.hasExplicitSelection;
  }

  @override
  void didUpdateWidget(covariant MoviePlayerSpeedButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _displayRate = widget.currentRate;
    _displayHasExplicitSelection = widget.hasExplicitSelection;
  }

  Future<void> _handleRateSelected(double rate) async {
    if (_isSelectingRate) {
      return;
    }
    setState(() {
      _isSelectingRate = true;
      _displayRate = rate;
      _displayHasExplicitSelection = true;
    });
    try {
      await widget.onRateSelected(rate);
    } finally {
      _menuController.close();
      if (mounted) {
        setState(() => _isSelectingRate = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    final estimatedHeight =
        (kMoviePlayerPlaybackRates.length * overlayTokens.menuItemHeight) +
        (overlayTokens.menuVerticalPadding * 2);
    return AppGlassAnchoredMenu(
      controller: _menuController,
      panelKey: const Key('movie-player-speed-menu'),
      width: overlayTokens.menuWidthSm,
      minWidth: overlayTokens.menuWidthSm,
      maxWidth: overlayTokens.menuWidthSm,
      surfaceStyle: AppSurfaceStyle.flat,
      estimatedHeight: estimatedHeight,
      gap: overlayTokens.menuGap,
      openOnHover: _canOpenMenu,
      onOpen: acquireOverlayLock,
      onClose: releaseOverlayLock,
      triggerBuilder: (context, isOpen, toggle) {
        final label = _displayHasExplicitSelection
            ? formatMoviePlayerPlaybackRateLabel(_displayRate)
            : AppLocalizations.of(context).widgetMoviePlayerSpeed;
        return MoviePlayerControlTextButton(
          textKey: const Key('movie-player-speed-button'),
          label: label,
          active: isOpen,
          enabled: _canOpenMenu,
          onTap: toggle,
        );
      },
      contentBuilder: (context, close) => Padding(
        padding: EdgeInsets.symmetric(
          vertical: overlayTokens.menuVerticalPadding,
        ),
        child: MoviePlayerSpeedOptionList(
          keyPrefix: 'movie-player-speed-menu',
          currentRate: _displayRate,
          includeLabelKeys: true,
          onRateSelected: (rate) => unawaited(_handleRateSelected(rate)),
        ),
      ),
    );
  }
}
