import 'package:expand_tap_area/expand_tap_area.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

Color _resolveOverlayAccentColor(BuildContext context) {
  final colors = context.appColors;
  // 亮色主题的 movieDetailHeatIcon 是面向白底详情页调暗的珊瑚红；压在深色角标上时提亮一档。
  return Theme.of(context).brightness == Brightness.dark
      ? colors.movieDetailHeatIcon
      : Color.lerp(
          colors.movieDetailHeatIcon,
          context.appTextPalette.onMedia,
          0.24,
        )!;
}

/// 影片卡顶部左右共用的深色光学玻璃胶囊壳：
/// 统一对齐左上 [MovieStatusPill] 与右上 [MovieHeatBadge] 的底色、描边、前景字体与内边距。
class _MovieOverlayPill extends StatelessWidget {
  const _MovieOverlayPill({required this.child, this.circular = false});

  final Widget child;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;

    return IgnorePointer(
      child: AppMediaBadgeSurface(
        width: circular ? tokens.movieCardOverlayPillHeight : null,
        height: tokens.movieCardOverlayPillHeight,
        padding: circular
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(horizontal: spacing.xs + spacing.xs / 2),
        child: IconTheme.merge(
          data: IconThemeData(color: onMedia, size: tokens.iconSize3xs),
          child: DefaultTextStyle.merge(
            style: context.appText.micro.copyWith(
              color: onMedia,
              fontWeight: FontWeight.w500,
              height: 13 / 10,
              letterSpacing: 0.12,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 影片卡右上角热度胶囊：复用 [_MovieOverlayPill]，与左上 [MovieStatusPill] 保持一致外观。
class MovieHeatBadge extends StatelessWidget {
  const MovieHeatBadge({super.key, required this.heat});

  final int heat;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return _MovieOverlayPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.local_fire_department_rounded,
            color: _resolveOverlayAccentColor(context),
          ),
          SizedBox(width: spacing.xs),
          Text(formatAppCompactCount(heat)),
        ],
      ),
    );
  }
}

/// 影片卡左上角只读状态合体胶囊：合并「可播放 (+ 4K/8K)」与「已看 ✓」，
/// 复用 [_MovieOverlayPill] 与右上 [MovieHeatBadge] 对齐底色、边框与珊瑚红高亮图标色。
class MovieStatusPill extends StatelessWidget {
  const MovieStatusPill({
    super.key,
    required this.canPlay,
    required this.maxMediaWidth,
    required this.isWatched,
  });

  final bool canPlay;
  final int maxMediaWidth;
  final bool isWatched;

  bool get _hasResolution => maxMediaWidth >= 3840;
  bool get _isPlayable => canPlay || _hasResolution;

  /// 是否存在至少一项需要展示的媒体/观看状态。
  bool get hasContent => _isPlayable || isWatched;

  @override
  Widget build(BuildContext context) {
    if (!hasContent) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;

    final Widget? mediaSegment = _isPlayable
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (canPlay)
                Icon(
                  Icons.play_arrow_rounded,
                  size: tokens.iconSizeXs,
                  color: _resolveOverlayAccentColor(context),
                ),
              if (canPlay && _hasResolution) SizedBox(width: spacing.xs / 2),
              if (_hasResolution)
                Text(
                  formatMovieResolutionLabel(maxMediaWidth),
                  style: context.appText.micro.copyWith(
                    color: onMedia,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    letterSpacing: 0.2,
                  ),
                ),
            ],
          )
        : null;

    final segments = <Widget>[
      ?mediaSegment,
      if (isWatched) const Icon(Icons.check_rounded),
    ];

    final children = <Widget>[];
    for (var i = 0; i < segments.length; i++) {
      if (i > 0) {
        children.add(
          Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing.xs),
            child: SizedBox(
              width: 1,
              height: spacing.sm,
              child: ColoredBox(color: onMedia.withValues(alpha: 0.24)),
            ),
          ),
        );
      }
      children.add(segments[i]);
    }

    return _MovieOverlayPill(
      circular: segments.length == 1 && !_hasResolution,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: children,
      ),
    );
  }
}

/// 影片卡右下角拇指区订阅按钮：压在底部暗渐变上，视觉直径 28、命中热区 44。
///
/// 通过独立的 [AppInteractiveSurface] 参与点击竞争，按下只淡化按钮自身而不误触整卡；
/// [onTap] 为空时退化为只读状态圆标（不拦整卡点击）。
class MovieCardSubscribeButton extends StatelessWidget {
  const MovieCardSubscribeButton({
    super.key,
    required this.isSubscribed,
    required this.isUpdating,
    required this.onTap,
    this.tooltip,
  });

  final bool isSubscribed;
  final bool isUpdating;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;
    final heartColor = colors.subscriptionHeartIcon;
    final hitSize = tokens.subscriptionHeartHitSize;
    final visualSize = tokens.movieCardSubscribeButtonSize;
    final subscribedRim = Color.lerp(heartColor, onMedia, 0.28)!;

    final circle = AppMediaBadgeSurface(
      width: visualSize,
      height: visualSize,
      subtle: !isSubscribed,
      rimColor: isSubscribed ? subscribedRim : onMedia,
      child: isUpdating
          ? AppInlineSpinner(color: isSubscribed ? heartColor : onMedia)
          : Icon(
              isSubscribed
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: tokens.iconSizeXs,
              color: isSubscribed
                  ? heartColor
                  : onMedia.withValues(alpha: 0.85),
            ),
    );

    if (onTap == null) {
      return IgnorePointer(
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Center(child: circle),
        ),
      );
    }

    // 更新中仍保留命中吸收，防止用户快速连点穿透到外层卡片误进详情页。
    final interactive = AppInteractiveSurface(
      pressedOpacity: isUpdating ? 1 : 0.7,
      focusRingRadius: context.appRadius.pillBorder,
      semanticLabel: tooltip,
      onTap: () {
        if (isUpdating) {
          return;
        }
        triggerSelectionHaptic();
        onTap!();
      },
      child: SizedBox(
        width: hitSize,
        height: hitSize,
        child: Center(child: circle),
      ),
    );

    final tooltipText = tooltip;
    if (tooltipText == null || tooltipText.isEmpty) {
      return interactive;
    }
    return Tooltip(message: tooltipText, child: interactive);
  }
}

/// 影片封面：按「图源 + 番号」择优渲染。
///
/// FC2- 番号用主封面 + [BoxFit.contain]；其余优先用瘦封面（默认 cover 铺满），
/// 无瘦封面再退主封面 + contain；都缺失则渲染占位纯色块。
class MoviePosterCover extends StatelessWidget {
  const MoviePosterCover({super.key, required this.movie, this.memCacheWidth});

  final MovieListItemDto movie;
  final int? memCacheWidth;

  @override
  Widget build(BuildContext context) {
    final movieNumber = movie.movieNumber;
    final thinCoverUrl = movie.usesThinCover
        ? movie.thinCoverImage!.origin.trim()
        : null;
    final coverUrl = movie.hasWideCover
        ? movie.coverImage!.origin.trim()
        : null;

    if (movieNumber.startsWith('FC2-') && coverUrl != null) {
      return MaskedImage(
        url: coverUrl,
        fit: BoxFit.contain,
        memCacheWidth: memCacheWidth,
      );
    }

    if (thinCoverUrl != null) {
      return MaskedImage(url: thinCoverUrl, memCacheWidth: memCacheWidth);
    }

    if (coverUrl != null) {
      return MaskedImage(
        url: coverUrl,
        fit: BoxFit.contain,
        memCacheWidth: memCacheWidth,
      );
    }

    return ColoredBox(color: context.appColors.surfaceMuted);
  }
}

/// 订阅心形徽标（供女优卡等使用）：视觉图标固定 `iconSizeXl`，外层命中区经 `expand_tap_area` 外扩。
class SubscriptionHeartBadge extends StatelessWidget {
  const SubscriptionHeartBadge({
    super.key,
    required this.isSubscribed,
    required this.isUpdating,
    required this.onTap,
  });

  final bool isSubscribed;
  final bool isUpdating;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final componentTokens = context.appComponentTokens;
    final colors = context.appColors;

    final badgeSize = componentTokens.movieCardStatusBadgeSize;
    final hitPadding =
        (componentTokens.subscriptionHeartHitSize - badgeSize) / 2;

    final badge = SizedBox(
      width: badgeSize,
      height: badgeSize,
      child: Center(
        child: isUpdating
            ? AppInlineSpinner(color: colors.subscriptionHeartIcon)
            : Icon(
                isSubscribed
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: componentTokens.iconSizeXl,
                color: colors.subscriptionHeartIcon,
              ),
      ),
    );

    if (onTap == null || isUpdating) {
      return badge;
    }

    return ExpandTapWidget(
      onTap: () {
        triggerSelectionHaptic();
        onTap!();
      },
      tapPadding: EdgeInsets.all(hitPadding),
      child: MouseRegion(cursor: SystemMouseCursors.click, child: badge),
    );
  }
}
