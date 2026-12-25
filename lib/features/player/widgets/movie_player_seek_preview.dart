import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_bordered_clip.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

const double _cardWidth = 176;
const double _cardHeight = _cardWidth * 9 / 16;
const double _cardGap = 6;

/// 桌面进度条的 hover 预览层：鼠标悬停时在光标上方显示最近一帧缩略图。
class MoviePlayerSeekBarPreview extends StatefulWidget {
  const MoviePlayerSeekBarPreview({
    super.key,
    required this.thumbnails,
    required this.readDuration,
    required this.seekBar,
  });

  final List<MovieMediaThumbnailDto> thumbnails;
  final Duration Function() readDuration;
  final Widget seekBar;

  @override
  State<MoviePlayerSeekBarPreview> createState() =>
      _MoviePlayerSeekBarPreviewState();
}

class _MoviePlayerSeekBarPreviewState extends State<MoviePlayerSeekBarPreview> {
  static const Duration _switchDelay = Duration(milliseconds: 120);

  Timer? _switchTimer;
  MovieMediaThumbnailDto? _pending;
  MovieMediaThumbnailDto? _preview;
  double _cursorX = 0;
  double? _previewLeft;

  @override
  void dispose() {
    _switchTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MoviePlayerSeekBarPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.thumbnails, widget.thumbnails)) {
      _switchTimer?.cancel();
      _pending = null;
      _preview = null;
      _previewLeft = null;
    }
  }

  double _resolveCardLeft(double cursorX, double width) =>
      (cursorX - _cardWidth / 2).clamp(0.0, max(0.0, width - _cardWidth));

  void _handleHover(double localX, double width) {
    if (width <= 0 || widget.thumbnails.isEmpty) {
      return;
    }
    final duration = widget.readDuration();
    if (duration <= Duration.zero) {
      return;
    }
    final fraction = (localX / width).clamp(0.0, 1.0);
    final targetSeconds = duration.inMilliseconds * fraction / 1000;
    final nearest = _nearestThumbnail(targetSeconds.toDouble());
    _cursorX = localX;
    final nextLeft = _resolveCardLeft(localX, width);
    if (nearest.offsetSeconds == (_preview ?? _pending)?.offsetSeconds) {
      if (_preview != null &&
          (_previewLeft == null || (nextLeft - _previewLeft!).abs() >= 0.5)) {
        setState(() => _previewLeft = nextLeft);
      }
      return;
    }
    _pending = nearest;
    _switchTimer?.cancel();
    _switchTimer = Timer(_switchDelay, () {
      if (mounted) {
        setState(() {
          _preview = _pending;
          _previewLeft = _resolveCardLeft(_cursorX, width);
        });
      }
    });
    if (_preview != null &&
        (_previewLeft == null || (nextLeft - _previewLeft!).abs() >= 0.5)) {
      setState(() => _previewLeft = nextLeft);
    }
  }

  void _handleExit() {
    _switchTimer?.cancel();
    _pending = null;
    _previewLeft = null;
    if (_preview != null) {
      setState(() => _preview = null);
    }
  }

  MovieMediaThumbnailDto _nearestThumbnail(double targetSeconds) {
    final items = widget.thumbnails;
    var low = 0;
    var high = items.length - 1;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (items[mid].offsetSeconds < targetSeconds) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low > 0) {
      final prev = items[low - 1];
      final curr = items[low];
      if ((prev.offsetSeconds - targetSeconds).abs() <=
          (curr.offsetSeconds - targetSeconds).abs()) {
        return prev;
      }
    }
    return items[low];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final preview = _preview;
        final cardLeft = _previewLeft ?? _resolveCardLeft(_cursorX, width);
        return MouseRegion(
          onHover: (event) => _handleHover(event.localPosition.dx, width),
          onExit: (_) => _handleExit(),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              widget.seekBar,
              if (preview != null)
                Positioned(
                  top: -(_cardHeight + _cardGap),
                  left: cardLeft,
                  child: IgnorePointer(
                    child: _buildPreviewCard(context, preview),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreviewCard(
    BuildContext context,
    MovieMediaThumbnailDto thumbnail,
  ) {
    final theme = Theme.of(context);
    return AppBorderedClip(
      width: _cardWidth,
      height: _cardHeight,
      borderRadius: theme.appRadius.mdBorder,
      borderColor: Colors.white24,
      boxShadow: const <BoxShadow>[
        BoxShadow(color: Colors.black54, blurRadius: 12),
      ],
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MaskedImage(
            url: thumbnail.image.origin,
            fit: BoxFit.cover,
            memCacheWidth: (_cardWidth * 2).round(),
            animateReveal: false,
            keepPreviousFrame: true,
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: Container(
              margin: EdgeInsets.all(context.appSpacing.xs),
              padding: EdgeInsets.symmetric(
                horizontal: context.appSpacing.xs,
                vertical: context.appSpacing.xs / 2,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.66),
                borderRadius: theme.appRadius.xsBorder,
              ),
              child: Text(
                formatMediaTimecode(thumbnail.offsetSeconds),
                style: context.appText.micro.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
