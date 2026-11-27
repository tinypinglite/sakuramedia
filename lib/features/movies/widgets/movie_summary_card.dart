import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_progress_bar.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';

/// 影片摘要卡：整卡即封面，与全站封面卡片共用同一套悬停披露范式。
///
/// - 收起态：番号（+ 推荐理由）、排名徽标压在底部渐变上常显；触摸端没有
///   hover，停留在这层；排名只在这层显示；
/// - 桌面悬停：底部渐显压暗层（180ms ease-out），标题/时长/日期与整行动作
///   （播放 / 订阅 / 标记合集-单体 / 屏蔽或取消屏蔽影片）淡入，收起态主键层（含排名徽标）
///   淡出；系统开启
///   「减弱动态效果」时退化为瞬时切换；
/// - 参数与全站封面卡一致：`lg` 圆角、`surfaceCard` 底色、常驻 1px 边框与常驻
///   卡片阴影；按下反馈与 [AppInteractiveSurface] 一致（整体变淡 0.7）。
///
/// 右键与长按打开影片操作菜单。
class MovieSummaryCard extends ConsumerWidget {
  const MovieSummaryCard({
    super.key,
    required this.movie,
    this.rank,
    this.secondaryLabel,
    this.trailingLabel,
    this.onTap,
    this.onLongPress,
    this.onRequestMenu,
    this.subscription,
    this.enableFeatureActions = false,
    this.onBlacklisted,
    this.onUnblacklisted,
    this.selection,
  });

  final MovieListItemDto movie;
  final int? rank;
  final String? secondaryLabel;

  /// 收起态底部番号行右侧的补充文案（如「总分 4.0」）；null 时不显示。
  final String? trailingLabel;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<Offset>? onRequestMenu;
  final ({VoidCallback onTap, bool updating})? subscription;
  final bool enableFeatureActions;
  final VoidCallback? onBlacklisted;
  final VoidCallback? onUnblacklisted;

  /// 选择模式配置：非空时卡片进入多选态——外圈换选中描边、叠勾选徽标、
  /// 屏蔽 [onRequestMenu] / [subscription]，点击整卡触发 [onToggle]。
  final ({bool selected, VoidCallback? onToggle})? selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final componentTokens = context.appComponentTokens;
    final spacing = context.appSpacing;
    final selection = this.selection;
    final selectionMode = selection != null;
    final isSelected = selection?.selected ?? false;
    final subscription = this.subscription;
    final handlesSubscriptionTapAtCardLevel =
        !selectionMode &&
        subscription != null &&
        (onTap != null || onRequestMenu != null);
    final showCluster = !selectionMode;
    final showHeat = ref.watch(statsFeaturesEnabledProvider) && movie.heat > 0;

    final card = AppCoverCard(
      coverAspectRatio: componentTokens.movieCardAspectRatio,
      hoverEnabled: !selectionMode,
      selectionMode: selectionMode,
      isSelected: isSelected,
      cover: MoviePosterCover(movie: movie),
      collapsedOverlay: _buildCollapsedOverlay(context),
      infoBuilder: (context) => _buildHoverInfo(context),
      overlaysBuilder: (context, constraints) {
        final wrapHeat =
            showHeat && _shouldWrapHeat(context, constraints.maxWidth);
        return [
          // 选择模式下屏蔽订阅心/播放态角标，避免手势冲突与信息噪音。
          if (showCluster)
            Positioned(
              top: spacing.xs,
              left: spacing.xs,
              child: Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: [
                  IgnorePointer(
                    ignoring: handlesSubscriptionTapAtCardLevel,
                    child: SubscriptionHeartBadge(
                      isSubscribed: movie.isSubscribed,
                      isUpdating: subscription?.updating ?? false,
                      onTap: handlesSubscriptionTapAtCardLevel
                          ? null
                          : subscription?.onTap,
                    ),
                  ),
                  if (_showPlayableBadge(selectionMode))
                    const MoviePlayableBadge(),
                  if (_showResolutionBadge(selectionMode))
                    MovieResolutionBadge(maxMediaWidth: movie.maxMediaWidth),
                ],
              ),
            ),
          // 卡片放不下时热度折到下一行，避免压住左上角角标。
          if (showHeat)
            Positioned(
              top: wrapHeat
                  ? spacing.xs * 2 + componentTokens.movieCardStatusBadgeSize
                  : spacing.xs,
              left: wrapHeat ? spacing.xs : null,
              right: wrapHeat ? null : spacing.xs,
              child: MovieHeatBadge(heat: movie.heat),
            ),
        ];
      },
    );

    if (selection != null) {
      return AppInteractiveSurface(
        enabled: selection.onToggle != null,
        onTap: selection.onToggle,
        child: card,
      );
    }
    if (onTap == null && onRequestMenu == null && onLongPress == null) {
      return card;
    }
    return AppImageActionTrigger(
      onTap: handlesSubscriptionTapAtCardLevel ? null : onTap,
      onTapAt: handlesSubscriptionTapAtCardLevel
          ? (localPosition) {
              final hitPadding =
                  (componentTokens.subscriptionHeartHitSize -
                      componentTokens.movieCardStatusBadgeSize) /
                  2;
              final hitExtent =
                  spacing.xs +
                  componentTokens.movieCardStatusBadgeSize +
                  hitPadding;
              if (localPosition.dx <= hitExtent &&
                  localPosition.dy <= hitExtent) {
                if (!subscription.updating) {
                  triggerSelectionHaptic();
                  subscription.onTap();
                }
              } else {
                onTap?.call();
              }
            }
          : null,
      onRequestMenu: onRequestMenu,
      onLongPress: onLongPress,
      child: card,
    );
  }

  /// 收起态主键层：番号（+ 推荐理由）、排名徽标压在底部渐变上常显；
  /// 悬停展开时由 [AppCoverHoverInfo] 淡出，信息在悬停面板里继续提供。
  Widget _buildCollapsedOverlay(BuildContext context) {
    final spacing = context.appSpacing;
    final number = Text(
      movie.movieNumber,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: resolveCoverOverlayTextStyle(
        context,
        base: context.appText.captionStrong,
      ),
    );
    final Widget info;
    // 推荐理由（如「热门：某某女优」）在触摸端没有悬停可触发，常显为第二行，
    // 否则移动端会彻底看不到它。
    if (secondaryLabel case final label?) {
      info = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          number,
          SizedBox(height: spacing.xs / 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: resolveCoverOverlayTextStyle(
              context,
              base: context.appText.micro,
              opacity: 0.72,
            ),
          ),
        ],
      );
    } else {
      info = number;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        const AppCoverBottomShade(),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm,
              spacing.md,
              spacing.sm + spacing.xs / 2,
            ),
            child: Row(
              children: [
                Expanded(child: info),
                if (trailingLabel case final label?) ...[
                  SizedBox(width: spacing.sm),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: resolveCoverOverlayTextStyle(
                      context,
                      base: context.appText.micro,
                      opacity: 0.72,
                    ),
                  ),
                ],
                if (rank case final rank?) ...[
                  SizedBox(width: spacing.sm),
                  AppMediaBadge(label: '#$rank'),
                ],
              ],
            ),
          ),
        ),
        if (movie.watchProgress case final progress? when !progress.finished)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppCoverProgressBar(ratio: progress.ratio),
          ),
      ],
    );
  }

  /// 悬停面板：番号行（番号 + 行尾时长·日期）、推荐理由、标题（两行）
  /// 与动作按钮；排名只在收起态显示，这里不再重复；
  /// 与全站封面卡片共用同一套底部披露层。
  Widget _buildHoverInfo(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final subscription = this.subscription;
    final showBadges = selection == null;
    final actions = <Widget>[
      // 播放是这一层的主操作，用白底实心；选择模式与不可播放时不出。
      if (showBadges && movie.canPlay)
        AppCoverHoverActionButton(
          icon: Icons.play_arrow_rounded,
          primary: true,
          tooltip: l10n.widgetMoviePlay,
          onTap: () => _handlePlay(context),
        ),
      if (subscription != null)
        AppCoverHoverActionButton(
          icon: movie.isSubscribed
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          tooltip: movie.isSubscribed
              ? l10n.widgetMovieUnsubscribe
              : l10n.widgetMovieSubscribeMovie,
          onTap: subscription.updating ? null : subscription.onTap,
        ),
      if (enableFeatureActions)
        AppCoverHoverActionButton(
          icon: Icons.category_outlined,
          tooltip: l10n.widgetMovieToggleCollectionType,
          onTap: () => toggleMovieCollectionType(
            context: context,
            movieNumber: movie.movieNumber,
          ),
        ),
      // 已屏蔽影片显示「取消屏蔽」，其余未订阅影片显示「屏蔽影片」。
      if (enableFeatureActions && movie.isBlacklisted)
        AppCoverHoverActionButton(
          icon: Icons.undo_rounded,
          tooltip: l10n.widgetMovieUnblacklistMovie,
          onTap: () => unblacklistMovie(
            context: context,
            movieNumber: movie.movieNumber,
            onUnblacklisted: onUnblacklisted,
          ),
        )
      else if (enableFeatureActions && !movie.isSubscribed)
        AppCoverHoverActionButton(
          icon: Icons.block_rounded,
          tooltip: l10n.widgetMovieBlacklistMovie,
          onTap: () => blacklistMovie(
            context: context,
            movieNumber: movie.movieNumber,
            onBlacklisted: onBlacklisted,
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              movie.movieNumber,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: resolveCoverOverlayTextStyle(
                context,
                base: context.appText.captionStrong,
              ),
            ),
            SizedBox(width: spacing.xs),
            // 时长占剩余宽度：标准卡下完整显示，窄卡不够时尾部 ellipsis，
            // 永不把 Row 撑爆（见 thin-cover 回归测试）。
            Expanded(
              child: Text(
                _metaLine(movie, l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: resolveCoverOverlayTextStyle(
                  context,
                  base: context.appText.micro,
                  opacity: 0.64,
                ),
              ),
            ),
          ],
        ),
        if (secondaryLabel case final label?) ...[
          SizedBox(height: spacing.xs / 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: resolveCoverOverlayTextStyle(
              context,
              base: context.appText.micro,
              opacity: 0.72,
            ),
          ),
        ],
        SizedBox(height: spacing.xs / 2),
        Text(
          movie.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: resolveCoverOverlayTextStyle(
            context,
            base: context.appText.caption,
            opacity: 0.78,
          ),
        ),
        if (actions.isNotEmpty) ...[
          SizedBox(height: spacing.xs),
          AppCoverHoverActionBar(actions: actions),
        ],
      ],
    );
  }

  /// 顶部一行放不下左上角角标与右上角热度时，热度折到下一行。
  bool _shouldWrapHeat(BuildContext context, double cardWidth) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final selectionMode = selection != null;
    final heatText = TextPainter(
      text: TextSpan(
        text: formatAppCompactCount(movie.heat),
        style: resolveCoverOverlayTextStyle(
          context,
          base: context.appText.micro,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final heatWidth =
        spacing.sm * 2 + tokens.iconSize3xs + spacing.xs + heatText.width + 2;
    heatText.dispose();
    final statusWidth =
        tokens.movieCardStatusBadgeSize +
        (_showPlayableBadge(selectionMode)
            ? spacing.xs + tokens.movieCardStatusBadgeSize
            : 0) +
        (_showResolutionBadge(selectionMode)
            ? spacing.xs + spacing.sm + tokens.movieCardStatusBadgeSize
            : 0);
    return statusWidth + heatWidth + spacing.xs * 3 > cardWidth;
  }

  /// 可播放标：只有在没有清晰度标时才画。清晰度标只在存在有效媒体时出现，
  /// 而有效媒体即 `canPlay`（见 `MovieListItemDto.maxMediaWidth` 的解析与后端
  /// `playable_exists_expression`），4K/8K 卡上再画播放标是重复信息。
  bool _showPlayableBadge(bool selectionMode) =>
      !selectionMode && movie.canPlay && movie.maxMediaWidth < 3840;

  /// 清晰度标：有效媒体最高宽度 ≥7680 为 8K、≥3840 为 4K 档。
  bool _showResolutionBadge(bool selectionMode) =>
      !selectionMode && movie.maxMediaWidth >= 3840;

  /// 播放：走统一播放入口，并把当前路由作为应用内播放页的返回落点。
  void _handlePlay(BuildContext context) {
    launchMoviePlayback(
      context,
      movieNumber: movie.movieNumber,
      inAppFallbackPath: _currentLocationOrNull(context),
    );
  }

  /// 应用内播放页的返回落点：当前路由。拿不到路由（部分 widget 测试）时返回 null，
  /// [launchMoviePlayback] 会退回到该影片的详情页。
  String? _currentLocationOrNull(BuildContext context) {
    try {
      return GoRouterState.of(context).uri.toString();
    } on Object {
      return null;
    }
  }
}

String _metaLine(MovieListItemDto movie, AppLocalizations l10n) {
  final date = movie.releaseDate;
  final datePart = date == null ? '' : formatAppDate(date);
  final duration = l10n.durationMinutes(movie.durationMinutes);
  if (datePart.isEmpty) {
    return duration;
  }
  return l10n.widgetMovieDurationWithDate(duration, datePart);
}
