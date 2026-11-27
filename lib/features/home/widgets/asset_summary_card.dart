import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

typedef _AssetMetric = ({
  String id,
  IconData icon,
  String label,
  String value,
  String secondary,
});

/// 媒体资产卡：宽布局四列横排，窄布局 2×2 指标，下方附待处理积压标签。
class AssetSummaryCard extends StatelessWidget {
  const AssetSummaryCard({
    super.key,
    required this.status,
    required this.pendingIndexCount,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
  });

  static const double _singleRowMinWidth = 480;

  final StatusDto? status;
  final int pendingIndexCount;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final libraryCount = status?.mediaLibraries.total;
    return OverviewSurface(
      key: const Key('overview-asset-summary-card'),
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const OverviewHeroIcon(icon: Icons.video_library_rounded),
              SizedBox(width: spacing.md),
              Expanded(
                child: Text(
                  l10n.overviewMediaAssets,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.title,
                ),
              ),
              if (libraryCount != null) ...<Widget>[
                SizedBox(width: spacing.md),
                Container(
                  key: const Key('overview-asset-library-count'),
                  height: context.appComponentTokens.buttonHeight2xs,
                  padding: EdgeInsets.symmetric(horizontal: spacing.md),
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceCard.withValues(alpha: 0.6),
                    borderRadius: context.appRadius.pillBorder,
                    border: Border.all(
                      color: context.appColors.borderSubtle.withValues(
                        alpha: 0.8,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.folder_copy_outlined,
                        size: context.appComponentTokens.iconSize3xs,
                        color: context.appTextPalette.secondary,
                      ),
                      SizedBox(width: spacing.xs),
                      Text(
                        l10n.overviewLibraryCount(formatAppCount(libraryCount)),
                        style: context.appText.micro.copyWith(
                          color: context.appTextPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: spacing.sm),
          _buildBody(context),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (isLoading && status == null) {
      return AppSkeletonizer(
        enabled: true,
        child: _buildLoaded(context, statusSummaryPlaceholder()),
      );
    }
    if (errorMessage != null) {
      return AppErrorState(
        key: const Key('overview-asset-error-state'),
        title: AppLocalizations.of(context).baseActionFailed,
        message: errorMessage!,
        onRetry: onRetry,
        retryKey: const Key('overview-asset-retry-button'),
        variant: AppStatePanelVariant.section,
      );
    }
    final current = status;
    if (current == null) {
      return Text(
        AppLocalizations.of(context).overviewNoAssetData,
        style: context.appText.caption,
      );
    }
    return _buildLoaded(context, current);
  }

  Widget _buildLoaded(BuildContext context, StatusDto current) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final subRate = current.movies.total <= 0
        ? formatAppPercent(0)
        : formatAppPercent(current.movies.subscribed / current.movies.total);
    final metrics = <_AssetMetric>[
      (
        id: 'movies',
        icon: Icons.play_circle_outline_rounded,
        label: l10n.overviewPlayableMovies,
        value: formatAppCount(current.movies.playable),
        secondary: l10n.overviewMovieTotal(
          formatAppCount(current.movies.total),
        ),
      ),
      (
        id: 'subscribed',
        icon: Icons.favorite_border_rounded,
        label: l10n.overviewSubscribedMovies,
        value: formatAppCount(current.movies.subscribed),
        secondary: l10n.overviewSubscriptionRate(subRate),
      ),
      (
        id: 'actors',
        icon: Icons.person_outline_rounded,
        label: l10n.overviewActresses,
        value: formatAppCount(current.actors.femaleTotal),
        secondary: l10n.overviewSubscribedCount(
          formatAppCount(current.actors.femaleSubscribed),
        ),
      ),
      (
        id: 'media-size',
        icon: Icons.storage_rounded,
        label: l10n.overviewTotalMediaSize,
        value: formatFileSize(current.mediaFiles.totalSizeBytes),
        secondary: l10n.overviewFiles(formatAppCount(current.mediaFiles.total)),
      ),
    ];

    final backlog = <(String, int, IconData)>[
      if (current.thumbnails.pendingMedia > 0)
        (
          l10n.overviewPendingThumbnails,
          current.thumbnails.pendingMedia,
          Icons.hourglass_top_rounded,
        ),
      if (pendingIndexCount > 0)
        (
          l10n.overviewPendingIndex,
          pendingIndexCount,
          Icons.image_search_rounded,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _singleRowMinWidth;
        final content = wide
            ? _buildMetricRow(context, metrics, dividerPadding: spacing.sm)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildMetricRow(
                    context,
                    metrics.take(2).toList(),
                    dividerPadding: spacing.md,
                  ),
                  Divider(
                    height: spacing.md,
                    thickness: 1,
                    color: context.appColors.divider,
                  ),
                  _buildMetricRow(
                    context,
                    metrics.skip(2).toList(),
                    dividerPadding: spacing.md,
                  ),
                ],
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            content,
            if (backlog.isNotEmpty) ...<Widget>[
              Padding(
                padding: EdgeInsets.only(top: spacing.sm),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: context.appColors.divider,
                ),
              ),
              SizedBox(height: spacing.sm),
              KeyedSubtree(
                key: const Key('overview-asset-status-line'),
                child: Wrap(
                  key: const Key('overview-footnote-backlog'),
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  children: <Widget>[
                    for (final (label, count, icon) in backlog)
                      _buildBacklogChip(context, label, count, icon),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildMetricRow(
    BuildContext context,
    List<_AssetMetric> metrics, {
    required double dividerPadding,
  }) {
    final spacing = context.appSpacing;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < metrics.length; index++) ...<Widget>[
            if (index > 0)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: dividerPadding),
                child: VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: context.appColors.divider,
                ),
              ),
            Expanded(
              child: Padding(
                key: Key('overview-asset-${metrics[index].id}'),
                padding: EdgeInsets.symmetric(vertical: spacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          metrics[index].icon,
                          size: context.appComponentTokens.iconSizeXs,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        SizedBox(width: spacing.xs),
                        Expanded(
                          child: Text(
                            metrics[index].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.appText.captionMid,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.sm),
                    Text(
                      metrics[index].value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.headline.copyWith(
                        height: 1.1,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      metrics[index].secondary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.microSoft.copyWith(height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBacklogChip(
    BuildContext context,
    String label,
    int count,
    IconData icon,
  ) {
    final warning = context.appTextPalette.warning;
    final spacing = context.appSpacing;
    return Container(
      height: context.appComponentTokens.buttonHeight2xs,
      padding: EdgeInsets.symmetric(horizontal: spacing.sm),
      decoration: BoxDecoration(
        color: context.appColors.warningSurface.withValues(alpha: 0.72),
        borderRadius: context.appRadius.pillBorder,
        border: Border.all(color: warning.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            icon,
            size: context.appComponentTokens.iconSize3xs,
            color: warning,
          ),
          SizedBox(width: spacing.xs),
          Text(
            label,
            style: context.appText.micro.copyWith(
              fontWeight: FontWeight.w500,
              color: context.appTextPalette.secondary,
            ),
          ),
          SizedBox(width: spacing.xs),
          Text(
            formatAppCount(count),
            style: context.appText.micro.copyWith(
              fontWeight: FontWeight.w600,
              color: warning,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
