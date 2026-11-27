import 'package:expand_tap_area/expand_tap_area.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 影片卡右上角热度胶囊：火焰图标 + 紧凑数值。
class MovieHeatBadge extends StatelessWidget {
  const MovieHeatBadge({
    super.key,
    required this.movieNumber,
    required this.heat,
    this.keyPrefix = 'movie-summary-card',
  });

  final String movieNumber;
  final int heat;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return AppMediaBadge(
      key: Key('$keyPrefix-heat-$movieNumber'),
      labelKey: Key('$keyPrefix-heat-text-$movieNumber'),
      label: formatAppCompactCount(heat),
      leading: Icon(
        Icons.local_fire_department_rounded,
        color: context.appColors.movieDetailHeatIcon,
      ),
    );
  }
}

/// 影片卡左上角可播放圆标：4K/8K 清晰度标出现时不再重复显示。
class MoviePlayableBadge extends StatelessWidget {
  const MoviePlayableBadge({
    super.key,
    required this.movieNumber,
    this.keyPrefix = 'movie-summary-card',
  });

  final String movieNumber;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    return Container(
      key: Key('$keyPrefix-status-playable-$movieNumber'),
      width: tokens.movieCardStatusBadgeSize,
      height: tokens.movieCardStatusBadgeSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.appColors.movieCardPlayableBadgeBackground,
        borderRadius: context.appRadius.pillBorder,
      ),
      child: Icon(
        Icons.play_arrow_rounded,
        size: tokens.iconSizeXl,
        color: context.appTextPalette.onMedia,
      ),
    );
  }
}

/// 影片卡左上角清晰度胶囊：有效媒体最高宽度 ≥7680 为 8K、≥3840 为 4K。
class MovieResolutionBadge extends StatelessWidget {
  const MovieResolutionBadge({
    super.key,
    required this.movieNumber,
    required this.maxMediaWidth,
    this.keyPrefix = 'movie-summary-card',
  });

  final String movieNumber;
  final int maxMediaWidth;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    final spacing = context.appSpacing;
    return IgnorePointer(
      child: AppMediaBadge(
        key: Key('$keyPrefix-resolution-$movieNumber'),
        label: formatMovieResolutionLabel(maxMediaWidth),
        width: tokens.movieCardStatusBadgeSize + spacing.sm,
        height: tokens.movieCardStatusBadgeSize,
        padding: EdgeInsets.zero,
        size: AppMediaBadgeSize.prominent,
      ),
    );
  }
}

/// 影片封面：按「图源 + 番号」择优渲染。
///
/// FC2- 番号用主封面 + [BoxFit.contain]；其余优先用瘦封面（默认 cover 铺满），
/// 无瘦封面再退主封面 + contain；都缺失则渲染占位纯色块。
class MoviePosterCover extends StatelessWidget {
  const MoviePosterCover({
    super.key,
    required this.movie,
    this.memCacheWidth,
    this.placeholderKeyPrefix = 'movie-summary-card',
  });

  final MovieListItemDto movie;
  final int? memCacheWidth;
  final String placeholderKeyPrefix;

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

    return ColoredBox(
      key: Key('$placeholderKeyPrefix-placeholder-$movieNumber'),
      color: context.appColors.surfaceMuted,
    );
  }
}

/// 订阅心形徽标：视觉图标固定 `iconSizeXl`，外层命中区经 `expand_tap_area` 外扩。
class SubscriptionHeartBadge extends StatelessWidget {
  const SubscriptionHeartBadge({
    super.key,
    required this.loadingKey,
    required this.isSubscribed,
    required this.isUpdating,
    required this.onTap,
  });

  final Key loadingKey;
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
            ? AppInlineSpinner(
                key: loadingKey,
                color: colors.subscriptionHeartIcon,
              )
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
