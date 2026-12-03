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

/// 影片卡右上角热度胶囊：与左上 [MovieStatusPill] 等高对齐。
class MovieHeatBadge extends StatelessWidget {
  const MovieHeatBadge({super.key, required this.heat});

  final int heat;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return AppMediaBadge(
      label: formatAppCompactCount(heat),
      height: tokens.movieCardOverlayPillHeight,
      padding: EdgeInsets.symmetric(horizontal: spacing.xs + spacing.xs / 2),
      leading: Icon(
        Icons.local_fire_department_rounded,
        color: context.appColors.movieDetailHeatIcon,
      ),
    );
  }
}

/// 影片卡左上角只读状态合体胶囊：合并「可播放 / 4K / 8K」与「已看 ✓」。
///
/// 4K/8K 仅在存在有效本地媒体时出现，天然隐含可播放；无本地媒体且未看时不占位。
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
  bool get _hasPlayable => canPlay && !_hasResolution;

  /// 是否存在至少一项需要展示的媒体/观看状态。
  bool get hasContent => _hasResolution || _hasPlayable || isWatched;

  @override
  Widget build(BuildContext context) {
    if (!hasContent) {
      return const SizedBox.shrink();
    }
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;

    final segments = <Widget>[
      if (_hasPlayable)
        Icon(
          Icons.play_arrow_rounded,
          size: tokens.iconSize2xs,
          color: colors.mediaOverlayPlayableIcon,
        ),
      if (_hasResolution)
        Text(
          formatMovieResolutionLabel(maxMediaWidth),
          style: context.appText.micro.copyWith(
            color: colors.mediaOverlayResolutionText,
            fontWeight: FontWeight.w700,
            height: 1,
            letterSpacing: 0.2,
          ),
        ),
      if (isWatched)
        Icon(
          Icons.check_rounded,
          size: tokens.iconSize3xs,
          color: colors.mediaOverlayWatchedIcon,
        ),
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

    final singleIconOnly = segments.length == 1 && !_hasResolution;
    final horizontalPadding = singleIconOnly
        ? spacing.xs
        : spacing.xs + spacing.xs / 2;

    return IgnorePointer(
      child: Container(
        height: tokens.movieCardOverlayPillHeight,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        decoration: BoxDecoration(
          borderRadius: context.appRadius.pillBorder,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              colors.mediaOverlayStrong.withValues(alpha: 0.80),
              colors.mediaOverlayStrong.withValues(alpha: 0.68),
            ],
          ),
          border: Border.all(
            color: onMedia.withValues(alpha: 0.14),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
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
    final hitSize = tokens.subscriptionHeartHitSize;
    final visualSize = tokens.movieCardSubscribeButtonSize;

    final circle = Container(
      width: visualSize,
      height: visualSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isSubscribed
            ? colors.mediaOverlayHeartSurface
            : colors.mediaOverlayStrong.withValues(alpha: 0.36),
        shape: BoxShape.circle,
        border: Border.all(
          color: isSubscribed
              ? colors.mediaOverlayHeartIcon.withValues(alpha: 0.55)
              : onMedia.withValues(alpha: 0.22),
          width: 0.8,
        ),
      ),
      child: isUpdating
          ? AppInlineSpinner(color: colors.mediaOverlayHeartIcon)
          : Icon(
              isSubscribed
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: tokens.iconSizeXs,
              color: isSubscribed
                  ? colors.mediaOverlayHeartIcon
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
