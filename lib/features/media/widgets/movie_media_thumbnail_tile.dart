import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

const double _kAdaptiveFitAspectThreshold = 1.5;

/// 播放器缩略图统一按长边 512 物理像素解码，保持切换列数/分栏时缓存键稳定。
const int kMoviePlayerThumbnailDecodeLongEdge = 512;

@visibleForTesting
BoxFit resolveAdaptiveThumbnailFit(double? aspectRatio) {
  if (aspectRatio == null || aspectRatio <= 0) return BoxFit.cover;
  return aspectRatio < _kAdaptiveFitAspectThreshold
      ? BoxFit.contain
      : BoxFit.cover;
}

@visibleForTesting
({int? width, int? height}) resolveMoviePlayerThumbnailDecodeHint({
  required int? imageWidth,
  required int? imageHeight,
}) {
  if (imageWidth != null &&
      imageHeight != null &&
      imageWidth > 0 &&
      imageHeight > imageWidth) {
    return (width: null, height: kMoviePlayerThumbnailDecodeLongEdge);
  }
  return (width: kMoviePlayerThumbnailDecodeLongEdge, height: null);
}

@visibleForTesting
double? resolveMoviePlayerThumbnailAspectRatio({
  required int? imageWidth,
  required int? imageHeight,
}) {
  if (imageWidth == null ||
      imageHeight == null ||
      imageWidth <= 0 ||
      imageHeight <= 0) {
    return null;
  }
  return imageWidth / imageHeight;
}

/// 缩略图网格的单格：高亮边框、当前帧/切片端点徽标、自适应图片与点击/菜单触发。
class MovieMediaThumbnailTile extends StatelessWidget {
  const MovieMediaThumbnailTile({
    super.key,
    required this.index,
    required this.thumbnail,
    required this.keyPrefix,
    required this.useAdaptiveFit,
    required this.shouldBuildImage,
    required this.isActive,
    required this.isClipStart,
    required this.isClipEnd,
    required this.isInClipBand,
    required this.onTap,
    this.onMenuRequested,
  });

  final int index;
  final MovieMediaThumbnailDto thumbnail;
  final String keyPrefix;
  final bool useAdaptiveFit;
  final bool shouldBuildImage;
  final bool isActive;
  final bool isClipStart;
  final bool isClipEnd;
  final bool isInClipBand;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onMenuRequested;

  @override
  Widget build(BuildContext context) {
    final isClipEndpoint = isClipStart || isClipEnd;
    final isHighlighted = isActive || isClipEndpoint || isInClipBand;
    final primary = Theme.of(context).colorScheme.primary;
    final (tileColor, borderColor, borderWidth) = isActive
        ? (primary.withValues(alpha: 0.12), primary, 3.0)
        : isClipEndpoint
        ? (primary.withValues(alpha: 0.18), primary, 2.5)
        : isInClipBand
        ? (
            primary.withValues(alpha: 0.10),
            primary.withValues(alpha: 0.45),
            1.5,
          )
        : (context.appColors.surfaceCard, context.appColors.borderSubtle, 1.0);

    final decodeHint = resolveMoviePlayerThumbnailDecodeHint(
      imageWidth: thumbnail.width,
      imageHeight: thumbnail.height,
    );
    final aspectRatio = resolveMoviePlayerThumbnailAspectRatio(
      imageWidth: thumbnail.width,
      imageHeight: thumbnail.height,
    );
    final image = shouldBuildImage
        ? useAdaptiveFit
              ? _AdaptiveFitThumbnailImage(
                  url: thumbnail.image.origin,
                  memCacheWidth: decodeHint.width,
                  memCacheHeight: decodeHint.height,
                  knownAspectRatio: aspectRatio,
                )
              : MaskedImage(
                  url: thumbnail.image.origin,
                  fit: BoxFit.cover,
                  memCacheWidth: decodeHint.width,
                  memCacheHeight: decodeHint.height,
                )
        : ColoredBox(
            color: context.appColors.surfaceMuted,
            child: const Center(),
          );

    Widget tileContent = ClipRRect(
      borderRadius: context.appRadius.xsBorder,
      child: isClipEndpoint
          ? Stack(
              fit: StackFit.expand,
              children: [
                image,
                Positioned(
                  top: 4,
                  left: 4,
                  child: _ClipEndpointBadge(
                    label: isClipStart
                        ? AppLocalizations.of(context).widgetMediaClipStartBadge
                        : AppLocalizations.of(context).widgetMediaClipEndBadge,
                  ),
                ),
              ],
            )
          : image,
    );

    if (isHighlighted) {
      final highlightBorder = DecoratedBox(
        key: Key('$keyPrefix-thumbnail-tile-$index-highlight'),
        decoration: BoxDecoration(
          borderRadius: context.appRadius.xsBorder,
          border: Border.all(
            color: isActive ? context.appTextPalette.onMedia : borderColor,
            width: isActive ? 1 : borderWidth,
          ),
        ),
        child: isActive
            ? Padding(
                padding: EdgeInsets.all(context.appSpacing.xs / 4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: context.appRadius.xsBorder,
                    border: Border.all(color: borderColor, width: 3),
                  ),
                ),
              )
            : null,
      );
      tileContent = Stack(
        fit: StackFit.expand,
        children: [
          tileContent,
          Positioned.fill(child: IgnorePointer(child: highlightBorder)),
          if (isActive)
            Positioned(
              top: context.appSpacing.xs,
              right: context.appSpacing.xs,
              child: IgnorePointer(
                child: _ActiveThumbnailBadge(
                  key: Key('$keyPrefix-thumbnail-tile-$index-current-badge'),
                ),
              ),
            ),
        ],
      );
    }

    final child = KeyedSubtree(
      key: Key('$keyPrefix-thumb-$index'),
      child: DecoratedBox(
        key: Key('$keyPrefix-thumbnail-tile-$index-decoration'),
        decoration: BoxDecoration(
          color: tileColor,
          borderRadius: context.appRadius.xsBorder,
          border: Border.all(color: borderColor, width: borderWidth),
          boxShadow: isActive || isClipEndpoint
              ? context.appShadows.panel
              : null,
        ),
        child: tileContent,
      ),
    );

    final menuHandler = onMenuRequested;
    if (menuHandler == null) {
      return AppInteractiveSurface(onTap: onTap, child: child);
    }
    return AppImageActionTrigger(
      onTap: onTap,
      onRequestMenu: menuHandler,
      child: child,
    );
  }
}

class MovieMediaThumbnailGridSkeleton extends StatelessWidget {
  const MovieMediaThumbnailGridSkeleton({
    super.key,
    required this.columns,
    required this.keyPrefix,
    required this.spacing,
  });

  final int columns;
  final String keyPrefix;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      enabled: true,
      child: GridView.builder(
        key: Key('$keyPrefix-thumbnail-grid-skeleton'),
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: spacing,
          mainAxisSpacing: spacing,
          childAspectRatio:
              context.appComponentTokens.moviePlayerThumbnailAspectRatio,
        ),
        itemCount: columns * 4,
        itemBuilder: (context, index) {
          final radius = context.appRadius.xsBorder;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: context.appColors.surfaceCard,
              borderRadius: radius,
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: AppSkeletonUnite(
                borderRadius: radius,
                child: ColoredBox(
                  color: context.appColors.surfaceMuted,
                  child: const Center(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ActiveThumbnailBadge extends StatelessWidget {
  const _ActiveThumbnailBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size =
        context.appComponentTokens.iconSizeXs + context.appSpacing.xs * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.primary,
        border: Border.all(color: context.appTextPalette.onMedia),
      ),
      child: Center(
        child: Icon(
          Icons.play_arrow_rounded,
          size: context.appComponentTokens.iconSize2xs,
          color: colorScheme.onPrimary,
        ),
      ),
    );
  }
}

class _ClipEndpointBadge extends StatelessWidget {
  const _ClipEndpointBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(context.appSpacing.xs),
      decoration: BoxDecoration(
        color: colorScheme.primary,
        borderRadius: context.appRadius.xsBorder,
      ),
      child: Text(
        label,
        style: context.appText.captionStrong.copyWith(
          color: colorScheme.onPrimary,
        ),
      ),
    );
  }
}

/// 关键帧缩略图：后端已提供尺寸时直接选 fit；旧数据缺尺寸时回退 `ImageStreamListener`
/// 测量，并与 [MaskedImage] 共享同一解码缓存键。
class _AdaptiveFitThumbnailImage extends ConsumerStatefulWidget {
  const _AdaptiveFitThumbnailImage({
    required this.url,
    required this.memCacheWidth,
    required this.memCacheHeight,
    required this.knownAspectRatio,
  });

  final String url;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final double? knownAspectRatio;

  @override
  ConsumerState<_AdaptiveFitThumbnailImage> createState() =>
      _AdaptiveFitThumbnailImageState();
}

class _AdaptiveFitThumbnailImageState
    extends ConsumerState<_AdaptiveFitThumbnailImage> {
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageProvider<Object>? _measureProvider;
  double? _aspectRatio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.knownAspectRatio == null) _resolveMeasureProvider();
  }

  @override
  void didUpdateWidget(covariant _AdaptiveFitThumbnailImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.knownAspectRatio != null) {
      _stopListening();
      _aspectRatio = null;
      return;
    }
    if (oldWidget.knownAspectRatio != null ||
        oldWidget.url != widget.url ||
        oldWidget.memCacheWidth != widget.memCacheWidth ||
        oldWidget.memCacheHeight != widget.memCacheHeight) {
      _resolveMeasureProvider();
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _resolveMeasureProvider() {
    if (AppImageMask.enabled) {
      _stopListening();
      _measureProvider = null;
      _aspectRatio = null;
      return;
    }
    final provider = _buildMeasureProvider();
    if (_measureProvider == provider) return;
    _measureProvider = provider;
    _aspectRatio = null;
    _stopListening();
    if (provider == null) return;
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((ImageInfo info, bool _) {
      final width = info.image.width.toDouble();
      final height = info.image.height.toDouble();
      if (!mounted || width <= 0 || height <= 0) return;
      final ratio = width / height;
      if (_aspectRatio != ratio) setState(() => _aspectRatio = ratio);
    }, onError: (Object _, StackTrace? _) {});
    stream.addListener(listener);
    _imageStream = stream;
    _imageStreamListener = listener;
  }

  ImageProvider<Object>? _buildMeasureProvider() {
    final resolvedUrl = resolveMediaUrl(
      rawUrl: widget.url,
      baseUrl: ref.read(sessionStoreProvider).baseUrl,
    );
    if (resolvedUrl == null) return null;
    final base = buildRemoteImageProvider(resolvedUrl);
    if (widget.memCacheWidth == null && widget.memCacheHeight == null) {
      return base;
    }
    return ResizeImage(
      base,
      width: widget.memCacheWidth,
      height: widget.memCacheHeight,
      allowUpscaling: false,
    );
  }

  void _stopListening() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  @override
  Widget build(BuildContext context) {
    return MaskedImage(
      url: widget.url,
      fit: resolveAdaptiveThumbnailFit(widget.knownAspectRatio ?? _aspectRatio),
      memCacheWidth: widget.memCacheWidth,
      memCacheHeight: widget.memCacheHeight,
    );
  }
}
