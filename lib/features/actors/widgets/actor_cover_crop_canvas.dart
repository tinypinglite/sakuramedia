import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_bordered_clip.dart';

const double actorCoverDefaultZoom = 1.35;
const double actorCoverMaxZoom = 4.0;
const double _cornerHitRadius = 22.0;

double maxActorCoverCropWidth(ui.Image image, double aspect) {
  return math.min(image.width.toDouble(), image.height.toDouble() * aspect);
}

double currentActorCoverZoom(ui.Image image, Rect? cropRect, double aspect) {
  if (cropRect == null || cropRect.width <= 0) return actorCoverDefaultZoom;
  return (maxActorCoverCropWidth(image, aspect) / cropRect.width).clamp(
    1.0,
    actorCoverMaxZoom,
  );
}

Rect clampActorCoverCropRect(Rect rect, ui.Image image, double aspect) {
  final imageW = image.width.toDouble();
  final imageH = image.height.toDouble();
  final maxCropW = maxActorCoverCropWidth(image, aspect);
  final minCropW = maxCropW / actorCoverMaxZoom;
  final width = rect.width.clamp(minCropW, maxCropW).toDouble();
  final height = width / aspect;
  final left = rect.left.clamp(0.0, math.max(0.0, imageW - width)).toDouble();
  final top = rect.top.clamp(0.0, math.max(0.0, imageH - height)).toDouble();
  return Rect.fromLTWH(left, top, width, height);
}

Rect defaultActorCoverCropRect(ui.Image image, double aspect) {
  final imageW = image.width.toDouble();
  final imageH = image.height.toDouble();
  final maxCropW = maxActorCoverCropWidth(image, aspect);
  final cropW = maxCropW / actorCoverDefaultZoom;
  final cropH = cropW / aspect;
  // 横版封面人物多在右侧偏上，竖版/方图水平居中偏上，同时保证上下左右均有调整余量。
  final left = imageW > imageH ? (imageW - cropW) * 0.85 : (imageW - cropW) / 2;
  final top = imageW > imageH
      ? (imageH - cropH) * 0.25
      : (imageH - cropH) * 0.15;
  return clampActorCoverCropRect(
    Rect.fromLTWH(left, top, cropW, cropH),
    image,
    aspect,
  );
}

/// 封面裁切画布：支持拖拽选区、四角等比缩放、滚轮/双指缩放。
class ActorCoverCropCanvas extends StatefulWidget {
  const ActorCoverCropCanvas({
    super.key,
    required this.image,
    required this.cropRect,
    required this.aspectRatio,
    required this.onCropRectChanged,
    required this.onZoomChanged,
  });

  final ui.Image image;
  final Rect cropRect;
  final double aspectRatio;
  final ValueChanged<Rect> onCropRectChanged;
  final ValueChanged<double> onZoomChanged;

  @override
  State<ActorCoverCropCanvas> createState() => _ActorCoverCropCanvasState();
}

class _ActorCoverCropCanvasState extends State<ActorCoverCropCanvas> {
  _CropCorner? _activeCorner;
  _CropCorner? _hoverCorner;
  Offset? _cornerAnchor;
  double _gestureStartZoom = actorCoverDefaultZoom;
  Offset _gestureLastFocal = Offset.zero;

  @override
  void didUpdateWidget(covariant ActorCoverCropCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _activeCorner = null;
      _hoverCorner = null;
      _cornerAnchor = null;
    }
  }

  _CropCorner? _hitTestCorner(Offset localPos, Rect screenRect) {
    final hitRadius = math.max(
      10.0,
      math.min(
        _cornerHitRadius,
        math.min(screenRect.width, screenRect.height) * 0.28,
      ),
    );
    final corners = <(_CropCorner, Offset)>[
      (_CropCorner.topLeft, screenRect.topLeft),
      (_CropCorner.topRight, screenRect.topRight),
      (_CropCorner.bottomLeft, screenRect.bottomLeft),
      (_CropCorner.bottomRight, screenRect.bottomRight),
    ];
    _CropCorner? closest;
    var bestDistance = hitRadius;
    for (final (corner, point) in corners) {
      final distance = (localPos - point).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        closest = corner;
      }
    }
    return closest;
  }

  Offset _anchorForCorner(_CropCorner corner, Rect cropRect) {
    return switch (corner) {
      _CropCorner.topLeft => cropRect.bottomRight,
      _CropCorner.topRight => cropRect.bottomLeft,
      _CropCorner.bottomLeft => cropRect.topRight,
      _CropCorner.bottomRight => cropRect.topLeft,
    };
  }

  Rect _resizeFromCorner({
    required _CropCorner corner,
    required Offset anchor,
    required Offset pointerInImage,
  }) {
    final image = widget.image;
    final aspect = widget.aspectRatio;
    final imageW = image.width.toDouble();
    final imageH = image.height.toDouble();
    final dirX =
        corner == _CropCorner.topLeft || corner == _CropCorner.bottomLeft
        ? -1.0
        : 1.0;
    final dirY = corner == _CropCorner.topLeft || corner == _CropCorner.topRight
        ? -1.0
        : 1.0;

    final rawW = (pointerInImage.dx - anchor.dx) * dirX;
    final rawH = (pointerInImage.dy - anchor.dy) * dirY;
    final candidateW = math.max(rawW, rawH * aspect);

    final maxAvailW = dirX < 0 ? anchor.dx : (imageW - anchor.dx);
    final maxAvailH = dirY < 0 ? anchor.dy : (imageH - anchor.dy);
    final maxCropW = maxActorCoverCropWidth(image, aspect);
    final maxBoundW = math.min(
      maxCropW,
      math.min(maxAvailW, maxAvailH * aspect),
    );
    final minBoundW = math.min(maxBoundW, maxCropW / actorCoverMaxZoom);
    final nextW = candidateW.clamp(minBoundW, maxBoundW).toDouble();
    final nextH = nextW / aspect;

    final left = dirX < 0 ? anchor.dx - nextW : anchor.dx;
    final top = dirY < 0 ? anchor.dy - nextH : anchor.dy;
    return clampActorCoverCropRect(
      Rect.fromLTWH(left, top, nextW, nextH),
      image,
      aspect,
    );
  }

  MouseCursor _cursorForCorner(_CropCorner? corner) {
    return switch (corner) {
      _CropCorner.topLeft ||
      _CropCorner.bottomRight => SystemMouseCursors.resizeUpLeftDownRight,
      _CropCorner.topRight ||
      _CropCorner.bottomLeft => SystemMouseCursors.resizeUpRightDownLeft,
      null => SystemMouseCursors.move,
    };
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    final cropRect = widget.cropRect;
    final aspect = widget.aspectRatio;
    final currentZoom = currentActorCoverZoom(image, cropRect, aspect);

    return LayoutBuilder(
      builder: (context, constraints) {
        final displayScale = math.min(
          constraints.maxWidth / image.width,
          constraints.maxHeight / image.height,
        );
        final displayW = image.width * displayScale;
        final displayH = image.height * displayScale;
        final screenCropRect = Rect.fromLTWH(
          cropRect.left * displayScale,
          cropRect.top * displayScale,
          cropRect.width * displayScale,
          cropRect.height * displayScale,
        );

        return Center(
          child: MouseRegion(
            cursor: _cursorForCorner(_activeCorner ?? _hoverCorner),
            onHover: (event) {
              final hit = _hitTestCorner(event.localPosition, screenCropRect);
              if (hit != _hoverCorner) {
                setState(() => _hoverCorner = hit);
              }
            },
            onExit: (_) {
              if (_hoverCorner != null) {
                setState(() => _hoverCorner = null);
              }
            },
            child: Listener(
              onPointerSignal: (event) {
                if (event is PointerScrollEvent) {
                  final delta = event.scrollDelta.dy > 0 ? -0.12 : 0.12;
                  widget.onZoomChanged(currentZoom + delta);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (details) {
                  _gestureLastFocal = details.localFocalPoint;
                  _gestureStartZoom = currentZoom;
                  if (details.pointerCount <= 1) {
                    final hit = _hitTestCorner(
                      details.localFocalPoint,
                      screenCropRect,
                    );
                    _activeCorner = hit;
                    _cornerAnchor = hit == null
                        ? null
                        : _anchorForCorner(hit, cropRect);
                  } else {
                    _activeCorner = null;
                    _cornerAnchor = null;
                  }
                },
                onScaleUpdate: (details) {
                  if (details.pointerCount > 1 || details.scale != 1.0) {
                    _activeCorner = null;
                    _cornerAnchor = null;
                    if (details.scale != 1.0) {
                      widget.onZoomChanged(_gestureStartZoom * details.scale);
                    }
                  }
                  if (_activeCorner != null && _cornerAnchor != null) {
                    final pointerInImage = Offset(
                      details.localFocalPoint.dx / displayScale,
                      details.localFocalPoint.dy / displayScale,
                    );
                    widget.onCropRectChanged(
                      _resizeFromCorner(
                        corner: _activeCorner!,
                        anchor: _cornerAnchor!,
                        pointerInImage: pointerInImage,
                      ),
                    );
                    _gestureLastFocal = details.localFocalPoint;
                    return;
                  }
                  final delta = details.localFocalPoint - _gestureLastFocal;
                  _gestureLastFocal = details.localFocalPoint;
                  if (delta != Offset.zero) {
                    widget.onCropRectChanged(
                      clampActorCoverCropRect(
                        cropRect.shift(delta / displayScale),
                        image,
                        aspect,
                      ),
                    );
                  }
                },
                onScaleEnd: (_) {
                  _activeCorner = null;
                  _cornerAnchor = null;
                },
                child: AppBorderedClip(
                  borderRadius: context.appRadius.mdBorder,
                  borderColor: context.appColors.borderStrong,
                  backgroundColor: context.appColors.surfaceMuted,
                  child: SizedBox(
                    width: displayW,
                    height: displayH,
                    child: CustomPaint(
                      painter: _CoverCropPainter(
                        image: image,
                        cropRect: screenCropRect,
                        guideColor: context.appColors.highlight,
                        veilColor: context.appColors.modalBarrier,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _CropCorner { topLeft, topRight, bottomLeft, bottomRight }

class _CoverCropPainter extends CustomPainter {
  const _CoverCropPainter({
    required this.image,
    required this.cropRect,
    required this.guideColor,
    required this.veilColor,
  });

  final ui.Image image;
  final Rect cropRect;
  final Color guideColor;
  final Color veilColor;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Offset.zero & size;
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );

    // 暗色遮罩框外区域，镂空展示 0.7 比例选区及居中圆形头像辅助线。
    final outer = Path()..addRect(dst);
    final inner = Path()..addRect(cropRect);
    final masked = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(masked, Paint()..color = veilColor.withValues(alpha: 0.48));

    canvas.drawRect(
      cropRect,
      Paint()
        ..color = guideColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.drawCircle(
      cropRect.center,
      cropRect.width / 2,
      Paint()
        ..color = guideColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    _drawCornerHandles(canvas);
  }

  void _drawCornerHandles(Canvas canvas) {
    final handleLen = math.min(16.0, cropRect.width * 0.22);
    final paint = Paint()
      ..color = guideColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.square;

    // 略微向选区内部偏移，确保选区贴近画布边缘时角标不被裁剪。
    final insetRect = cropRect.deflate(1.5);
    final corners = <(Offset, Offset, Offset)>[
      (
        insetRect.topLeft,
        insetRect.topLeft + Offset(handleLen, 0),
        insetRect.topLeft + Offset(0, handleLen),
      ),
      (
        insetRect.topRight,
        insetRect.topRight + Offset(-handleLen, 0),
        insetRect.topRight + Offset(0, handleLen),
      ),
      (
        insetRect.bottomLeft,
        insetRect.bottomLeft + Offset(handleLen, 0),
        insetRect.bottomLeft + Offset(0, -handleLen),
      ),
      (
        insetRect.bottomRight,
        insetRect.bottomRight + Offset(-handleLen, 0),
        insetRect.bottomRight + Offset(0, -handleLen),
      ),
    ];
    for (final (vertex, hEnd, vEnd) in corners) {
      canvas.drawLine(vertex, hEnd, paint);
      canvas.drawLine(vertex, vEnd, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CoverCropPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.cropRect != cropRect ||
        oldDelegate.guideColor != guideColor ||
        oldDelegate.veilColor != veilColor;
  }
}
