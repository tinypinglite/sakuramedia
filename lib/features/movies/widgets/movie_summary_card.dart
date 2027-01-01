import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_progress_bar.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';

/// 影片摘要卡：整卡即封面，采用三区语义分工 + 悬停披露范式。
///
/// - 顶部左上（只读）：单颗烟熏合体胶囊按需展示可播放(+4K/8K)与已看 ✓，无状态不占位；
/// - 顶部右上（只读）：同材质烟熏热度胶囊，与左上状态胶囊共用同一胶囊壳并等高对齐；
/// - 收起态底部：左侧番号（含可选排名徽标、推荐理由/评分副行）；
/// - 右下订阅按钮：独立拇指区常驻右下角，桌面悬停时不淡出也不重复出现在悬停动作栏；
/// - 桌面悬停：收起态底部文字淡出，底部浮起标题/元信息与动作栏
///   （播放 / 复制番号 / 标记合集-单体 / 屏蔽）；
/// - 贴底进度条：仅在观看中显示，常驻卡底不随悬停消失。
///
/// 右键与长按打开影片操作菜单（或进入移动端多选）。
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
    this.showActorNames = true,
    this.selection,
  });

  final MovieListItemDto movie;
  final int? rank;
  final String? secondaryLabel;

  /// 收起态底部补充文案（如「总分 4.0」）；null 时不显示。
  final String? trailingLabel;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<Offset>? onRequestMenu;
  final ({VoidCallback onTap, bool updating})? subscription;
  final bool enableFeatureActions;
  final VoidCallback? onBlacklisted;
  final VoidCallback? onUnblacklisted;
  final bool showActorNames;

  /// 选择模式配置：非空时卡片进入多选态——外圈换选中描边、叠勾选徽标、
  /// 屏蔽 [onRequestMenu] / [subscription]，点击整卡触发 [onToggle]。
  final ({bool selected, VoidCallback? onToggle})? selection;

  bool get _isWatched => movie.watchProgress?.finished ?? false;

  bool get _showProgressBar {
    final progress = movie.watchProgress;
    return progress != null && !progress.finished && progress.ratio > 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final componentTokens = context.appComponentTokens;
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final selection = this.selection;
    final selectionMode = selection != null;
    final isSelected = selection?.selected ?? false;
    final subscription = this.subscription;
    final showSubscribeButton =
        !selectionMode && (subscription != null || movie.isSubscribed);
    final progressOffset = _showProgressBar
        ? componentTokens.coverProgressBarHeight
        : 0.0;
    final showHeat = ref.watch(statsFeaturesEnabledProvider) && movie.heat > 0;
    final statusPill = MovieStatusPill(
      canPlay: movie.canPlay,
      maxMediaWidth: movie.maxMediaWidth,
      isWatched: _isWatched,
    );
    final showStatusPill = !selectionMode && statusPill.hasContent;
    final topInset = spacing.xs + spacing.xs / 2;

    final card = AppCoverCard(
      coverAspectRatio: componentTokens.movieCardAspectRatio,
      hoverEnabled: !selectionMode,
      selectionMode: selectionMode,
      isSelected: isSelected,
      cover: MoviePosterCover(movie: movie),
      collapsedOverlay: _buildCollapsedOverlay(
        context,
        showSubscribeButton: showSubscribeButton,
        progressOffset: progressOffset,
      ),
      infoBuilder: (context) => _buildHoverInfo(
        context,
        showSubscribeButton: showSubscribeButton,
        progressOffset: progressOffset,
      ),
      overlaysBuilder: (context, constraints) {
        final wrapHeat =
            showHeat &&
            showStatusPill &&
            _shouldWrapHeat(context, constraints.maxWidth);
        return [
          if (showStatusPill)
            Positioned(top: topInset, left: topInset, child: statusPill),
          // 极窄卡放不下左右两颗胶囊时，热度折到下一行避免压住状态胶囊。
          if (showHeat)
            Positioned(
              top: wrapHeat
                  ? topInset +
                        componentTokens.movieCardOverlayPillHeight +
                        spacing.xs
                  : topInset,
              left: wrapHeat ? topInset : null,
              right: wrapHeat ? null : topInset,
              child: MovieHeatBadge(heat: movie.heat),
            ),
          if (showSubscribeButton)
            Positioned(
              right: 0,
              bottom: progressOffset,
              child: MovieCardSubscribeButton(
                isSubscribed: movie.isSubscribed,
                isUpdating: subscription?.updating ?? false,
                tooltip: movie.isSubscribed
                    ? l10n.widgetMovieUnsubscribe
                    : l10n.widgetMovieSubscribeMovie,
                onTap: subscription?.onTap,
              ),
            ),
          if (_showProgressBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AppCoverProgressBar(ratio: movie.watchProgress!.ratio),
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
      onTap: onTap,
      onRequestMenu: onRequestMenu,
      onLongPress: onLongPress,
      child: card,
    );
  }

  String? _actorNamesLine(BuildContext context) {
    if (!showActorNames || movie.actorNames.isEmpty) {
      return null;
    }
    return movie.actorNames.join(
      AppLocalizations.of(context).movieWidgetActorNameSeparator,
    );
  }

  /// 收起态底部层：左侧番号（+ 排名 / 推荐理由或评分副行）；
  /// 右侧留出右下角常驻订阅按钮空间，桌面悬停时仅本层淡出。
  Widget _buildCollapsedOverlay(
    BuildContext context, {
    required bool showSubscribeButton,
    required double progressOffset,
  }) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final subLine = _buildSecondaryLine(
      context,
      includeActorFallback: isMobile,
    );

    final titleRow = Row(
      children: [
        if (rank case final rank?) ...[
          AppMediaBadge(label: '#$rank'),
          SizedBox(width: spacing.xs + spacing.xs / 2),
        ],
        Expanded(
          child: Text(
            movie.movieNumber,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: resolveCoverOverlayTextStyle(
              context,
              base: context.appText.captionStrong,
            ),
          ),
        ),
      ],
    );

    final Widget info = subLine == null
        ? titleRow
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleRow,
              SizedBox(height: spacing.xs / 2),
              Text(
                subLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: resolveCoverOverlayTextStyle(
                  context,
                  base: context.appText.micro,
                  opacity: 0.76,
                ),
              ),
            ],
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        const AppCoverBottomShade(),
        Positioned(
          left: spacing.md,
          right: showSubscribeButton
              ? tokens.subscriptionHeartHitSize
              : spacing.md,
          bottom: progressOffset + spacing.sm + spacing.xs / 2,
          child: info,
        ),
      ],
    );
  }

  String? _buildSecondaryLine(
    BuildContext context, {
    required bool includeActorFallback,
  }) {
    final explicitSecondary = secondaryLabel?.trim();
    final primaryPart =
        (explicitSecondary != null && explicitSecondary.isNotEmpty)
        ? explicitSecondary
        : (includeActorFallback ? _actorNamesLine(context) : null);
    final parts = <String>[
      if (primaryPart != null && primaryPart.isNotEmpty) primaryPart,
      if (trailingLabel?.trim() case final label? when label.isNotEmpty) label,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 悬停面板：番号行（番号 + 行尾时长·日期）、演员、推荐理由、标题（两行）
  /// 与动作按钮；排名只在收起态显示，订阅按钮常驻卡片右下角，这里都不再重复；
  /// 与全站封面卡片共用同一套底部披露层。
  Widget _buildHoverInfo(
    BuildContext context, {
    required bool showSubscribeButton,
    required double progressOffset,
  }) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final l10n = AppLocalizations.of(context);
    final showBadges = selection == null;
    final subLine = _buildSecondaryLine(context, includeActorFallback: false);
    final actorNamesLine = _actorNamesLine(context);
    final subscribeClearance = showSubscribeButton
        ? tokens.subscriptionHeartHitSize - spacing.md
        : 0.0;
    final actions = <Widget>[
      // 播放是这一层的主操作，用白底实心；选择模式与不可播放时不出。
      if (showBadges && movie.canPlay)
        AppCoverHoverActionButton(
          icon: Icons.play_arrow_rounded,
          primary: true,
          tooltip: l10n.widgetMoviePlay,
          onTap: () => _handlePlay(context),
        ),
      if (showBadges && movie.movieNumber.trim().isNotEmpty)
        AppCoverHoverActionButton(
          icon: Icons.copy_rounded,
          tooltip: l10n.commonCopyMovieNumber,
          onTap: () => copyMovieNumber(context, movie.movieNumber),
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

    final titleWidget = Text(
      movie.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: resolveCoverOverlayTextStyle(
        context,
        base: context.appText.caption,
        opacity: 0.78,
      ),
    );

    final content = Column(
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
        if (actorNamesLine != null && actorNamesLine != subLine) ...[
          SizedBox(height: spacing.xs / 2),
          Text(
            actorNamesLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: resolveCoverOverlayTextStyle(
              context,
              base: context.appText.micro,
              opacity: 0.72,
            ),
          ),
        ],
        if (subLine != null) ...[
          SizedBox(height: spacing.xs / 2),
          Text(
            subLine,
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
        if (actions.isEmpty && subscribeClearance > 0)
          Padding(
            padding: EdgeInsets.only(right: subscribeClearance),
            child: titleWidget,
          )
        else
          titleWidget,
        if (actions.isNotEmpty) ...[
          SizedBox(height: spacing.xs),
          Padding(
            padding: EdgeInsets.only(right: subscribeClearance),
            child: AppCoverHoverActionBar(actions: actions),
          ),
        ],
      ],
    );

    if (progressOffset <= 0) {
      return content;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: progressOffset),
      child: content,
    );
  }

  /// 极窄卡顶部一行放不下左上合体胶囊与右上热度时，热度折到下一行。
  bool _shouldWrapHeat(BuildContext context, double cardWidth) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final topInset = spacing.xs + spacing.xs / 2;
    final pillHorizontalPadding = spacing.xs + spacing.xs / 2;
    final hasResolution = movie.maxMediaWidth >= 3840;
    final hasMedia = movie.canPlay || hasResolution;
    final hasWatched = _isWatched;

    final heatTextWidth = _estimateMicroTextWidth(
      context,
      formatAppCompactCount(movie.heat),
    );
    final heatWidth =
        pillHorizontalPadding * 2 +
        tokens.iconSize3xs +
        spacing.xs +
        heatTextWidth +
        2;

    var statusContentWidth = 0.0;
    var segmentCount = 0;
    if (hasMedia) {
      if (movie.canPlay) {
        statusContentWidth += tokens.iconSizeXs;
      }
      if (movie.canPlay && hasResolution) {
        statusContentWidth += spacing.xs / 2;
      }
      if (hasResolution) {
        statusContentWidth += _estimateMicroTextWidth(
          context,
          formatMovieResolutionLabel(movie.maxMediaWidth),
          bold: true,
        );
      }
      segmentCount++;
    }
    if (hasWatched) {
      statusContentWidth += tokens.iconSize3xs;
      segmentCount++;
    }
    if (segmentCount > 1) {
      statusContentWidth += spacing.xs * 2 + 1;
    }
    final singleIconOnly = segmentCount == 1 && !hasResolution;
    final statusWidth = singleIconOnly
        ? tokens.movieCardOverlayPillHeight + 2
        : statusContentWidth + pillHorizontalPadding * 2 + 2;

    return statusWidth + heatWidth + topInset * 2 + spacing.xs > cardWidth;
  }

  /// 用字符宽度估算替代 layout 阶段同步 `TextPainter.layout()`，避免滚动时每卡触发文字排版。
  double _estimateMicroTextWidth(
    BuildContext context,
    String text, {
    bool bold = false,
  }) {
    final fontSize = context.appText.micro.fontSize ?? 10.0;
    final scaledSize = MediaQuery.textScalerOf(context).scale(fontSize);
    final asciiFactor = bold ? 0.68 : 0.62;
    var width = 0.0;
    for (final rune in text.runes) {
      width += rune > 0x7F ? scaledSize * 1.05 : scaledSize * asciiFactor;
    }
    return width;
  }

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
