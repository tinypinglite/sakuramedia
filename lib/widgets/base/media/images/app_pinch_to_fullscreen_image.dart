import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';

class AppPinchToFullscreenImage extends ConsumerStatefulWidget {
  const AppPinchToFullscreenImage({
    super.key,
    required this.child,
    this.url,
    this.imageProvider,
    this.imageAspectRatio,
    this.fallbackAspectRatio = 1,
    this.fit = BoxFit.contain,
    this.enabled = true,
    this.fullscreenImageKey,
    this.fullscreenGalleryItems = const <AppFullscreenImageItem>[],
    this.fullscreenGalleryIndex = 0,
    this.onFullscreenImageIndexChanged,
    this.onFullscreenImageMenuRequested,
    this.onFullscreenChanged,
  }) : assert(url != null || imageProvider != null);

  final Widget child;
  final String? url;
  final ImageProvider<Object>? imageProvider;
  final double? imageAspectRatio;
  final double fallbackAspectRatio;
  final BoxFit fit;
  final bool enabled;
  final Key? fullscreenImageKey;
  final List<AppFullscreenImageItem> fullscreenGalleryItems;
  final int fullscreenGalleryIndex;
  final ValueChanged<int>? onFullscreenImageIndexChanged;
  final void Function(int index, Offset globalPosition)?
  onFullscreenImageMenuRequested;
  final ValueChanged<bool>? onFullscreenChanged;

  @override
  ConsumerState<AppPinchToFullscreenImage> createState() =>
      _AppPinchToFullscreenImageState();
}

class _AppPinchToFullscreenImageState
    extends ConsumerState<AppPinchToFullscreenImage> {
  static const double _pinchTriggerScale = 1.06;

  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageProvider<Object>? _resolvedImageProvider;
  String _maskSeed = '';
  double? _resolvedAspectRatio;
  bool _isFullscreenActive = false;

  final Map<int, Offset> _touchPointers = <int, Offset>{};
  double? _initialPinchSpan;
  bool _hadMultiTouch = false;

  bool get _usesColorMask =>
      AppImageMask.enabled &&
      _resolvedImageProvider == null &&
      _maskSeed.isNotEmpty;

  bool get _hasDisplayableSource =>
      _resolvedImageProvider != null || _usesColorMask;

  bool get _canOpen => widget.enabled && _hasDisplayableSource;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageProvider();
  }

  @override
  void didUpdateWidget(covariant AppPinchToFullscreenImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.imageProvider != widget.imageProvider ||
        oldWidget.imageAspectRatio != widget.imageAspectRatio) {
      _resolveImageProvider();
    }
  }

  @override
  void dispose() {
    _stopListeningToImageStream();
    super.dispose();
  }

  void _resolveImageProvider() {
    final nextMaskSeed = AppImageMask.enabled
        ? resolveFullscreenMaskSeed(
            url: widget.url,
            imageProvider: widget.imageProvider,
          )
        : '';
    final provider = resolveFullscreenImageProvider(
      ref,
      url: widget.url,
      imageProvider: widget.imageProvider,
    );
    final resolvedAspectRatio = widget.imageAspectRatio;
    if (_maskSeed == nextMaskSeed &&
        _resolvedImageProvider == provider &&
        _resolvedAspectRatio == resolvedAspectRatio) {
      return;
    }

    _maskSeed = nextMaskSeed;
    _resolvedImageProvider = provider;
    _resolvedAspectRatio = resolvedAspectRatio;
    if (resolvedAspectRatio != null && resolvedAspectRatio > 0) {
      _stopListeningToImageStream();
      return;
    }
    _listenToImageStream(provider);
  }

  void _listenToImageStream(ImageProvider<Object>? provider) {
    _stopListeningToImageStream();
    if (provider == null) {
      return;
    }

    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((
      ImageInfo imageInfo,
      bool synchronousCall,
    ) {
      final width = imageInfo.image.width.toDouble();
      final height = imageInfo.image.height.toDouble();
      if (!mounted || width <= 0 || height <= 0) {
        return;
      }

      final aspectRatio = width / height;
      if (_resolvedAspectRatio == aspectRatio) {
        return;
      }
      setState(() => _resolvedAspectRatio = aspectRatio);
    }, onError: (Object error, StackTrace? stackTrace) {});

    stream.addListener(listener);
    _imageStream = stream;
    _imageStreamListener = listener;
  }

  void _stopListeningToImageStream() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_touchPointers.isEmpty) _hadMultiTouch = false;
    if (!_canOpen || event.kind != PointerDeviceKind.touch) return;
    _touchPointers[event.pointer] = event.position;
    if (_touchPointers.length >= 2) {
      _hadMultiTouch = true;
      _initialPinchSpan = _currentPinchSpan();
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_touchPointers.containsKey(event.pointer)) return;
    _touchPointers[event.pointer] = event.position;
    if (!_canOpen || _isFullscreenActive || _touchPointers.length < 2) return;
    final span = _currentPinchSpan();
    final initial = _initialPinchSpan;
    if (initial == null || initial <= 1) {
      _initialPinchSpan = span;
      return;
    }
    if (span / initial >= _pinchTriggerScale) {
      _tryOpenAt(_touchPointers.values);
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (_touchPointers.remove(event.pointer) == null) return;
    _initialPinchSpan = _touchPointers.length >= 2 ? _currentPinchSpan() : null;
  }

  double _currentPinchSpan() {
    final iterator = _touchPointers.values.iterator;
    iterator.moveNext();
    final first = iterator.current;
    iterator.moveNext();
    return (first - iterator.current).distance;
  }

  void _handleTapUp(TapUpDetails details) {
    if (_hadMultiTouch) return;
    _tryOpenAt(<Offset>[details.globalPosition]);
  }

  void _tryOpenAt(Iterable<Offset> hitPoints) {
    if (!_canOpen || _isFullscreenActive) return;
    final imageRect = _resolveRenderedImageRect();
    if (imageRect == null || !hitPoints.any(imageRect.contains)) {
      return;
    }

    final aspectRatio = _usesColorMask && imageRect.height > 0
        ? imageRect.width / imageRect.height
        : _effectiveAspectRatio;
    final started = AppImageFullscreenHost.startSession(
      context,
      sourceRect: imageRect,
      imageProvider: _resolvedImageProvider,
      maskSeed: _usesColorMask ? _maskSeed : null,
      aspectRatio: aspectRatio,
      galleryItems: widget.fullscreenGalleryItems,
      galleryIndex: widget.fullscreenGalleryIndex,
      fullscreenImageKey: widget.fullscreenImageKey,
      onImageIndexChanged: widget.onFullscreenImageIndexChanged,
      onImageMenuRequested: widget.onFullscreenImageMenuRequested,
      onVisibilityChanged: _handleFullscreenChanged,
    );
    if (started && mounted) {
      setState(() => _isFullscreenActive = true);
    }
  }

  void _handleFullscreenChanged(bool isActive) {
    if (mounted) {
      setState(() => _isFullscreenActive = isActive);
    }
    widget.onFullscreenChanged?.call(isActive);
  }

  Rect? _resolveRenderedImageRect() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }

    final size = renderObject.size;
    final aspectRatio = _effectiveAspectRatio;
    final localRect =
        !_usesColorMask &&
            widget.fit == BoxFit.contain &&
            size.width > 0 &&
            size.height > 0 &&
            aspectRatio > 0
        ? resolveContainRect(size, aspectRatio)
        : Offset.zero & size;
    return localRect.shift(renderObject.localToGlobal(Offset.zero));
  }

  double get _effectiveAspectRatio {
    final aspectRatio = _resolvedAspectRatio;
    if (aspectRatio != null && aspectRatio > 0) {
      return aspectRatio;
    }
    return widget.fallbackAspectRatio > 0 ? widget.fallbackAspectRatio : 1;
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: _canOpen ? SystemMouseCursors.zoomIn : MouseCursor.defer,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        onPointerPanZoomUpdate: (event) {
          if (event.scale >= _pinchTriggerScale) {
            _tryOpenAt(<Offset>[event.position]);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: _handleTapUp,
          child: widget.child,
        ),
      ),
    );
  }
}
