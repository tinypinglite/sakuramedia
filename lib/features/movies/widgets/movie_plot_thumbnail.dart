import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';

class MoviePlotThumbnail extends StatefulWidget {
  const MoviePlotThumbnail({
    super.key,
    required this.maxHeight,
    this.url,
    this.imageProvider,
    this.fit = BoxFit.cover,
    this.fallbackAspectRatio = 1,
    this.borderRadius,
  }) : assert(url != null || imageProvider != null);

  final String? url;
  final ImageProvider<Object>? imageProvider;
  final double maxHeight;
  final BoxFit fit;
  final double fallbackAspectRatio;
  final BorderRadius? borderRadius;

  @override
  State<MoviePlotThumbnail> createState() => _MoviePlotThumbnailState();
}

class _MoviePlotThumbnailState extends State<MoviePlotThumbnail> {
  static const int _decodeSizeUpperBound = 1024;

  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageProvider<Object>? _resolvedImageProvider;
  double? _aspectRatio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageProvider();
  }

  @override
  void didUpdateWidget(covariant MoviePlotThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.imageProvider != widget.imageProvider ||
        oldWidget.maxHeight != widget.maxHeight) {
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
      _aspectRatio = null;
      return;
    }

    final provider = _buildImageProvider();
    if (_resolvedImageProvider == provider) {
      return;
    }

    _resolvedImageProvider = provider;
    _aspectRatio = null;
    _listenToImageStream(provider);
  }

  ImageProvider<Object>? _buildImageProvider() {
    final base = _buildBaseImageProvider();
    if (base == null) {
      return null;
    }
    final decodeHeight = _resolveDecodeHeight();
    if (decodeHeight == null) {
      return base;
    }
    return ResizeImage(base, height: decodeHeight, allowUpscaling: false);
  }

  ImageProvider<Object>? _buildBaseImageProvider() {
    if (widget.imageProvider != null) {
      return widget.imageProvider;
    }

    final baseUrl = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(sessionStoreProvider).baseUrl;
    final resolvedUrl = resolveMediaUrl(
      rawUrl: widget.url ?? '',
      baseUrl: baseUrl,
    );
    if (resolvedUrl == null) {
      return null;
    }

    return buildRemoteImageProvider(resolvedUrl);
  }

  int? _resolveDecodeHeight() {
    if (!widget.maxHeight.isFinite || widget.maxHeight <= 0) {
      return null;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final rawHeight = (widget.maxHeight * dpr).round();
    return rawHeight.clamp(1, _decodeSizeUpperBound);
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

      setState(() {
        _aspectRatio = width / height;
      });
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

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.zero;

    if (AppImageMask.enabled) {
      return SizedBox(
        height: widget.maxHeight,
        child: ClipRRect(
          borderRadius: radius,
          child: AspectRatio(
            aspectRatio: widget.fallbackAspectRatio,
            child: AppImageMask.buildMask(
              context,
              seed: _maskSeed,
              fit: widget.fit,
              cacheHeight: _resolveDecodeHeight(),
            ),
          ),
        ),
      );
    }

    if (_resolvedImageProvider == null) {
      return SizedBox(
        height: widget.maxHeight,
        child: ClipRRect(
          borderRadius: radius,
          child: AspectRatio(
            aspectRatio: widget.fallbackAspectRatio,
            child: const _PlotThumbnailPlaceholder(icon: Icons.image_outlined),
          ),
        ),
      );
    }

    final image = Image(
      image: _resolvedImageProvider!,
      fit: widget.fit,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return child;
        }
        return const _PlotThumbnailPlaceholder(icon: Icons.image_outlined);
      },
      errorBuilder: (context, error, stackTrace) {
        return const _PlotThumbnailPlaceholder(
          icon: Icons.broken_image_outlined,
        );
      },
    );

    return SizedBox(
      height: widget.maxHeight,
      child: ClipRRect(
        borderRadius: radius,
        child: AspectRatio(
          aspectRatio: _aspectRatio ?? widget.fallbackAspectRatio,
          child: image,
        ),
      ),
    );
  }

  String get _maskSeed {
    final url = widget.url;
    if (url != null && url.trim().isNotEmpty) {
      return AppImageMask.seedForUrl(url);
    }
    return AppImageMask.seedForProvider(widget.imageProvider);
  }
}

class _PlotThumbnailPlaceholder extends StatelessWidget {
  const _PlotThumbnailPlaceholder({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final componentTokens = context.appComponentTokens;

    return DecoratedBox(
      decoration: BoxDecoration(color: colors.surfaceMuted),
      child: Center(
        child: Icon(
          icon,
          size: componentTokens.iconSize3xl,
          color: context.appTextPalette.muted,
        ),
      ),
    );
  }
}
