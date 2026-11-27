import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_menu_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

class MoviePlayerSubtitleButton extends StatefulWidget {
  const MoviePlayerSubtitleButton({
    super.key,
    required this.subtitleStateListenable,
    required this.isApplyingListenable,
    required this.onSubtitleSelected,
  });

  final ValueListenable<MoviePlayerSubtitleState> subtitleStateListenable;
  final ValueListenable<bool> isApplyingListenable;
  final Future<void> Function(int? subtitleId) onSubtitleSelected;

  @override
  State<MoviePlayerSubtitleButton> createState() =>
      _MoviePlayerSubtitleButtonState();
}

class _MoviePlayerSubtitleButtonState extends State<MoviePlayerSubtitleButton>
    with MoviePlayerOverlayLockMixin<MoviePlayerSubtitleButton> {
  final AppGlassAnchoredMenuController _menuController =
      AppGlassAnchoredMenuController();

  bool _isSelectingSubtitle = false;
  late bool _isApplying;

  bool get _canOpenMenu => !_isSelectingSubtitle && !_isApplying;

  @override
  void initState() {
    super.initState();
    _isApplying = widget.isApplyingListenable.value;
    widget.isApplyingListenable.addListener(_handleApplyingStateChanged);
  }

  @override
  void didUpdateWidget(covariant MoviePlayerSubtitleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isApplyingListenable != widget.isApplyingListenable) {
      oldWidget.isApplyingListenable.removeListener(
        _handleApplyingStateChanged,
      );
      _isApplying = widget.isApplyingListenable.value;
      widget.isApplyingListenable.addListener(_handleApplyingStateChanged);
    }
  }

  @override
  void dispose() {
    widget.isApplyingListenable.removeListener(_handleApplyingStateChanged);
    super.dispose();
  }

  void _handleApplyingStateChanged() {
    _isApplying = widget.isApplyingListenable.value;
    if (_isApplying) {
      _menuController.close();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleSubtitleSelected(int subtitleId) async {
    if (!_canOpenMenu) {
      return;
    }
    setState(() => _isSelectingSubtitle = true);
    try {
      await widget.onSubtitleSelected(subtitleId);
    } finally {
      _menuController.close();
      if (mounted) {
        setState(() => _isSelectingSubtitle = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return AppGlassAnchoredMenu(
      controller: _menuController,
      panelKey: const Key('movie-player-subtitle-menu'),
      width: overlayTokens.playerSubtitleMenuWidth,
      minWidth: overlayTokens.menuWidthMd,
      maxWidth: overlayTokens.playerSubtitleMenuWidth,
      surfaceStyle: AppSurfaceStyle.flat,
      estimatedHeight: context.appFormTokens.menuMaxHeight,
      maxHeight: context.appFormTokens.menuMaxHeight,
      gap: overlayTokens.menuGap,
      openOnHover: _canOpenMenu,
      onOpen: acquireOverlayLock,
      onClose: releaseOverlayLock,
      triggerBuilder: (context, isOpen, toggle) => MoviePlayerControlTextButton(
        key: const Key('movie-player-subtitle-button'),
        label: AppLocalizations.of(context).widgetMoviePlayerSubtitle,
        active: isOpen,
        enabled: _canOpenMenu,
        onTap: toggle,
      ),
      contentBuilder: (context, close) => Padding(
        padding: EdgeInsets.symmetric(
          vertical: overlayTokens.menuVerticalPadding,
        ),
        child: MoviePlayerSubtitleMenuBody(
          keyPrefix: 'movie-player-subtitle-menu',
          subtitleStateListenable: widget.subtitleStateListenable,
          isApplyingListenable: widget.isApplyingListenable,
          onSubtitleSelected: (id) => unawaited(_handleSubtitleSelected(id)),
        ),
      ),
    );
  }
}
