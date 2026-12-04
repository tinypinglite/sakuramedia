import 'package:expand_tap_area/expand_tap_area.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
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
    final colors = context.appColors;
    // 亮色主题的 movieDetailHeatIcon 是面向白底详情页调暗的红；压在深色角标上时提亮一档。
    final flameColor = Theme.of(context).brightness == Brightness.dark
        ? colors.movieDetailHeatIcon
        : Color.lerp(
            colors.movieDetailHeatIcon,
            context.appTextPalette.onMedia,
            0.24,
          )!;
    return AppMediaBadge(
      label: formatAppCompactCount(heat),
      height: tokens.movieCardOverlayPillHeight,
      padding: EdgeInsets.symmetric(horizontal: spacing.xs + spacing.xs / 2),
      leading: Icon(Icons.local_fire_department_rounded, color: flameColor),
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
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;

    final segments = <Widget>[
      if (_hasPlayable)
        Icon(
          Icons.play_arrow_rounded,
          size: tokens.iconSize2xs,
          color: onMedia,
        ),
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
      if (isWatched)
        Icon(Icons.check_rounded, size: tokens.iconSize3xs, color: onMedia),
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
      child: AppMediaBadgeSurface(
        height: tokens.movieCardOverlayPillHeight,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
      ),
    );
  }
}

/// 影片卡片视觉吸引力双分展示行：封面剧照分 + 正片画面分。
///
/// - 收起态（`showLabels: false`）：使用「图标 + 1 位小数」紧凑展示，桌面与移动端均单行容纳；
/// - 悬停态（`showLabels: true`）：使用「封面 / 正片 + 1 位小数」完整短词标签；
/// - 高分（≥ 85）使用主题暖金微染色，低分（< 60）降暗，常规保持柔白。
class MovieAppealScoreLine extends StatelessWidget {
  const MovieAppealScoreLine({
    super.key,
    required this.coverAppealScore,
    required this.mediaAppealScore,
    this.showLabels = false,
  });

  static const double highThreshold = 85.0;
  static const double lowThreshold = 60.0;

  final double? coverAppealScore;
  final double? mediaAppealScore;
  final bool showLabels;

  Color _toneColor(BuildContext context, double score) {
    final onMedia = context.appTextPalette.onMedia;
    if (score >= highThreshold) {
      return Color.lerp(context.appColors.movieDetailScoreIcon, onMedia, 0.42)!;
    }
    if (score < lowThreshold) {
      return onMedia.withValues(alpha: 0.50);
    }
    return onMedia.withValues(alpha: 0.80);
  }

  Widget _buildItem(
    BuildContext context, {
    required double score,
    required IconData icon,
    required String label,
  }) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final color = _toneColor(context, score);
    final baseStyle =
        resolveCoverOverlayTextStyle(
          context,
          base: context.appText.micro,
        ).copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        );
    final formatted = score.toStringAsFixed(1);
    if (showLabels) {
      return Flexible(
        child: Text(
          '$label $formatted',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: baseStyle,
        ),
      );
    }
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: tokens.iconSize3xs, color: color),
          SizedBox(width: spacing.xs / 2),
          Flexible(
            child: Text(
              formatted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: baseStyle,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover = coverAppealScore;
    final media = mediaAppealScore;
    if (cover == null && media == null) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final children = <Widget>[
      if (cover != null)
        _buildItem(
          context,
          score: cover,
          icon: Icons.photo_outlined,
          label: l10n.movieAppealCoverShort,
        ),
      if (cover != null && media != null)
        showLabels
            ? Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.xs),
                child: Text(
                  '·',
                  style: resolveCoverOverlayTextStyle(
                    context,
                    base: context.appText.micro,
                    opacity: 0.45,
                  ),
                ),
              )
            : SizedBox(width: spacing.xs + spacing.xs / 2),
      if (media != null)
        _buildItem(
          context,
          score: media,
          icon: Icons.theaters_outlined,
          label: l10n.movieAppealMediaShort,
        ),
    ];
    return Row(mainAxisSize: MainAxisSize.min, children: children);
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
