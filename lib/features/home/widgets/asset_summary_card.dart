import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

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
    return _AssetCardSurface(
      key: const Key('overview-asset-summary-card'),
      title: AppLocalizations.of(context).overviewMediaAssets,
      libraryCount: status?.mediaLibraries.total,
      child: _buildBody(context),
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
    final supportingMetrics = <_AssetMetric>[
      _AssetMetric(
        id: 'movies',
        icon: Icons.play_circle_outline_rounded,
        label: l10n.overviewPlayableMovies,
        value: formatCount(current.movies.playable),
        secondary: l10n.overviewMovieTotal(formatCount(current.movies.total)),
      ),
      _AssetMetric(
        id: 'subscribed',
        icon: Icons.favorite_border_rounded,
        label: l10n.overviewSubscribedMovies,
        value: formatCount(current.movies.subscribed),
        secondary: l10n.overviewSubscriptionRate(
          formatSubscriptionRate(
            current.movies.subscribed,
            current.movies.total,
          ),
        ),
      ),
      _AssetMetric(
        id: 'actors',
        icon: Icons.person_outline_rounded,
        label: l10n.overviewActresses,
        value: formatCount(current.actors.femaleTotal),
        secondary: l10n.overviewSubscribedCount(
          formatCount(current.actors.femaleSubscribed),
        ),
      ),
      _AssetMetric(
        id: 'media-size',
        icon: Icons.storage_rounded,
        label: l10n.overviewTotalMediaSize,
        value: formatFileSize(current.mediaFiles.totalSizeBytes),
        secondary: l10n.overviewFiles(formatCount(current.mediaFiles.total)),
      ),
    ];

    final backlog = <_FootnoteItem>[
      if (current.thumbnails.pendingMedia > 0)
        _FootnoteItem(
          label: l10n.overviewPendingThumbnails,
          count: current.thumbnails.pendingMedia,
          icon: Icons.hourglass_top_rounded,
        ),
      if (pendingIndexCount > 0)
        _FootnoteItem(
          label: l10n.overviewPendingIndex,
          count: pendingIndexCount,
          icon: Icons.image_search_rounded,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _singleRowMinWidth;
        final content = wide
            ? _AssetMetricRow(
                metrics: supportingMetrics,
                dividerPadding: context.appSpacing.sm,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _AssetMetricRow(
                    metrics: supportingMetrics.take(2).toList(growable: false),
                    dividerPadding: context.appSpacing.md,
                  ),
                  Divider(
                    height: context.appSpacing.md,
                    thickness: 1,
                    color: context.appColors.divider,
                  ),
                  _AssetMetricRow(
                    metrics: supportingMetrics.skip(2).toList(growable: false),
                    dividerPadding: context.appSpacing.md,
                  ),
                ],
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            content,
            if (backlog.isNotEmpty) ...<Widget>[
              Padding(
                padding: EdgeInsets.only(top: context.appSpacing.sm),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: context.appColors.divider,
                ),
              ),
              SizedBox(height: context.appSpacing.sm),
              KeyedSubtree(
                key: const Key('overview-asset-status-line'),
                child: Wrap(
                  key: const Key('overview-footnote-backlog'),
                  spacing: context.appSpacing.sm,
                  runSpacing: context.appSpacing.sm,
                  children: <Widget>[
                    for (final item in backlog) _AssetBacklogChip(item: item),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _AssetMetric {
  const _AssetMetric({
    required this.id,
    required this.icon,
    required this.label,
    required this.value,
    required this.secondary,
  });

  final String id;
  final IconData icon;
  final String label;
  final String value;
  final String secondary;
}

class _AssetMetricRow extends StatelessWidget {
  const _AssetMetricRow({required this.metrics, required this.dividerPadding});

  final List<_AssetMetric> metrics;
  final double dividerPadding;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < metrics.length; index += 1) ...<Widget>[
            if (index > 0)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: dividerPadding),
                child: VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: context.appColors.divider,
                ),
              ),
            Expanded(child: _AssetSupportingMetric(metric: metrics[index])),
          ],
        ],
      ),
    );
  }
}

class _AssetSupportingMetric extends StatelessWidget {
  const _AssetSupportingMetric({required this.metric});

  final _AssetMetric metric;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Padding(
      key: Key('overview-asset-${metric.id}'),
      padding: EdgeInsets.symmetric(vertical: spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                metric.icon,
                size: context.appComponentTokens.iconSizeXs,
                color: Theme.of(context).colorScheme.primary,
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMid,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Text(
            metric.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.headline.copyWith(
              height: 1.1,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            metric.secondary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appText.microSoft.copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _AssetBacklogChip extends StatelessWidget {
  const _AssetBacklogChip({required this.item});

  final _FootnoteItem item;

  @override
  Widget build(BuildContext context) {
    final warning = context.appTextPalette.warning;
    return Container(
      height: context.appComponentTokens.buttonHeight2xs,
      padding: EdgeInsets.symmetric(horizontal: context.appSpacing.sm),
      decoration: BoxDecoration(
        color: context.appColors.warningSurface.withValues(alpha: 0.72),
        borderRadius: context.appRadius.pillBorder,
        border: Border.all(color: warning.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            item.icon,
            size: context.appComponentTokens.iconSize3xs,
            color: warning,
          ),
          SizedBox(width: context.appSpacing.xs),
          Text(
            item.label,
            style: context.appText.micro.copyWith(
              fontWeight: FontWeight.w500,
              color: context.appTextPalette.secondary,
            ),
          ),
          SizedBox(width: context.appSpacing.xs),
          Text(
            formatCount(item.count),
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

class _FootnoteItem {
  const _FootnoteItem({
    required this.label,
    required this.count,
    required this.icon,
  });

  final String label;
  final int count;
  final IconData icon;
}

class _AssetCardSurface extends StatelessWidget {
  const _AssetCardSurface({
    super.key,
    required this.title,
    required this.libraryCount,
    required this.child,
  });

  final String title;
  final int? libraryCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final count = libraryCount;
    return OverviewSurface(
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
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.title,
                ),
              ),
              if (count != null) ...<Widget>[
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
                        AppLocalizations.of(
                          context,
                        ).overviewLibraryCount(formatCount(count)),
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
          child,
        ],
      ),
    );
  }
}
