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
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageProvider<Object>? _resolvedImageProvider;
  double? _resolvedAspectRatio;
  bool _isFullscreenActive = false;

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
    if (AppImageMask.enabled) {
      _stopListeningToImageStream();
      _resolvedImageProvider = null;
      _resolvedAspectRatio = null;
      return;
    }

    final provider = resolveFullscreenImageProvider(
      ref,
      url: widget.url,
      imageProvider: widget.imageProvider,
    );
    final resolvedAspectRatio = widget.imageAspectRatio;
    if (_resolvedImageProvider == provider &&
        _resolvedAspectRatio == resolvedAspectRatio) {
      return;
    }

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

  void _handleTapUp(TapUpDetails details) {
    if (AppImageMask.enabled || !widget.enabled || _isFullscreenActive) {
      return;
    }

    final imageRect = _resolveRenderedImageRect();
    if (imageRect == null || !imageRect.contains(details.globalPosition)) {
      return;
    }

    final provider = _resolvedImageProvider;
    if (provider == null) {
      return;
    }

    final started = AppImageFullscreenHost.startSession(
      context,
      sourceRect: imageRect,
      imageProvider: provider,
      aspectRatio: _effectiveAspectRatio,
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
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: _handleTapUp,
      child: widget.child,
    );
  }
}
