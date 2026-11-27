import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';
import 'package:sakuramedia/widgets/domain/movies/player/movie_player_menu_widgets.dart';

const List<double> kMoviePlayerPlaybackRates = <double>[
  2.0,
  1.75,
  1.5,
  1.25,
  1.0,
  0.75,
  0.5,
];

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

class _MoviePlayerSpeedButtonState extends State<MoviePlayerSpeedButton> {
  final AppGlassAnchoredMenuController _menuController =
      AppGlassAnchoredMenuController();

  SakuraDesktopVideoControlsOverlayLockScope? _overlayLockScope;
  bool _holdsOverlayLock = false;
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overlayLockScope = SakuraDesktopVideoControlsOverlayLockScope.maybeOf(
      context,
    );
  }

  @override
  void didUpdateWidget(covariant MoviePlayerSpeedButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _displayRate = widget.currentRate;
    _displayHasExplicitSelection = widget.hasExplicitSelection;
  }

  @override
  void dispose() {
    _releaseOverlayLock();
    super.dispose();
  }

  void _handleMenuOpen() {
    if (_holdsOverlayLock) {
      return;
    }
    _overlayLockScope?.acquire();
    _holdsOverlayLock = _overlayLockScope != null;
  }

  void _handleMenuClose() {
    _releaseOverlayLock();
  }

  void _releaseOverlayLock() {
    if (!_holdsOverlayLock) {
      return;
    }
    _holdsOverlayLock = false;
    _overlayLockScope?.release();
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
        setState(() {
          _isSelectingRate = false;
        });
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
      onOpen: _handleMenuOpen,
      onClose: _handleMenuClose,
      triggerBuilder: (context, isOpen, toggle) {
        final label = _displayHasExplicitSelection
            ? formatMoviePlayerPlaybackRateLabel(_displayRate)
            : AppLocalizations.of(context).widgetMoviePlayerSpeed;
        return AppInteractiveSurface(
          enabled: _canOpenMenu,
          onTap: _canOpenMenu ? toggle : null,
          child: Container(
            constraints: BoxConstraints(
              minWidth: overlayTokens.controlMinWidth,
              minHeight: overlayTokens.controlMinHeight,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: overlayTokens.controlHorizontalPadding,
              vertical: overlayTokens.controlVerticalPadding,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              key: const Key('movie-player-speed-button'),
              style: context.appText.body.copyWith(
                color: isOpen
                    ? context.appTextPalette.accent
                    : context.appTextPalette.onMedia,
              ),
            ),
          ),
        );
      },
      contentBuilder: (context, close) {
        return Padding(
          padding: EdgeInsets.symmetric(
            vertical: overlayTokens.menuVerticalPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: kMoviePlayerPlaybackRates
                .map(
                  (rate) => _MoviePlayerSpeedMenuItem(
                    rate: rate,
                    selected: (_displayRate - rate).abs() < 0.001,
                    onTap: () => _handleRateSelected(rate),
                  ),
                )
                .toList(growable: false),
          ),
        );
      },
    );
  }
}

class _MoviePlayerSpeedMenuItem extends StatelessWidget {
  const _MoviePlayerSpeedMenuItem({
    required this.rate,
    required this.selected,
    required this.onTap,
  });

  final double rate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = formatMoviePlayerPlaybackRateLabel(rate);
    final rateKey = _rateKey(rate);

    return AppInteractiveSurface(
      key: Key('movie-player-speed-menu-item-$rateKey'),
      onTap: onTap,
      focusRingRadius: context.appRadius.smBorder,
      child: MoviePlayerMenuItemRow(
        label: label,
        selected: selected,
        checkColor: context.appTextPalette.colorFor(AppTextTone.accent),
        labelKey: Key('movie-player-speed-menu-item-label-$rateKey'),
        checkKey: Key('movie-player-speed-menu-item-check-$rateKey'),
        checkSlotKey: Key('movie-player-speed-menu-item-check-slot-$rateKey'),
      ),
    );
  }
}

/// 播放速率 label 格式化: 0.5x / 1.0x / 1.75x。
///
/// 供 speed 按钮 / surface 的桌面 pill / 移动抽屉共用。
String formatMoviePlayerPlaybackRateLabel(double rate) {
  final hundredths = (rate * 100).round();
  if (hundredths % 100 == 0 || hundredths % 50 == 0) {
    return '${rate.toStringAsFixed(1)}x';
  }
  return '${rate.toStringAsFixed(2)}x';
}

String _rateKey(double rate) => rate.toString().replaceAll('.', '_');
