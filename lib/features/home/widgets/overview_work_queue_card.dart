import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

/// 桌面概览工作台：当前下载 / 导入 / 已导入 / 待索引，以及组件诊断入口。
class OverviewWorkQueueCard extends StatelessWidget {
  const OverviewWorkQueueCard({
    super.key,
    required this.downloading,
    required this.importing,
    required this.imported,
    required this.pendingIndexCount,
    required this.diagnostics,
    required this.onAllTasksTap,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.minHeight,
  });

  final int downloading;
  final int importing;
  final int imported;
  final int pendingIndexCount;
  final Widget diagnostics;
  final VoidCallback onAllTasksTap;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final activeCount = downloading + importing;
    final isEmpty = activeCount == 0 && imported == 0 && pendingIndexCount == 0;
    final accent = Theme.of(context).colorScheme.primary;

    return OverviewSurface(
      key: const Key('overview-workbench-card'),
      minHeight: minHeight,
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const OverviewHeroIcon(icon: Icons.space_dashboard_rounded),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: Text(
                      l10n.overviewWorkbenchTitle,
                      style: context.appText.title,
                    ),
                  ),
                  if (activeCount > 0) ...<Widget>[
                    Container(
                      key: const Key('overview-workbench-active'),
                      height: context.appComponentTokens.buttonHeight2xs,
                      padding: EdgeInsets.symmetric(horizontal: spacing.sm),
                      decoration: BoxDecoration(
                        color: context.appColors.selectionSurface.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: context.appRadius.pillBorder,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: spacing.xs,
                            height: spacing.xs,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent,
                            ),
                          ),
                          SizedBox(width: spacing.xs),
                          Text(
                            l10n.overviewWorkbenchActive(
                              formatAppCount(activeCount),
                            ),
                            style: context.appText.micro.copyWith(
                              fontWeight: FontWeight.w500,
                              color: context.appTextPalette.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.md),
                  ],
                  AppInteractiveSurface(
                    key: const Key('overview-workbench-all-tasks'),
                    onTap: onAllTasksTap,
                    semanticLabel: l10n.activityFilterAllTasks,
                    child: SizedBox(
                      height: context.appComponentTokens.buttonHeightXs,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            l10n.activityFilterAllTasks,
                            style: context.appText.captionMid,
                          ),
                          SizedBox(width: spacing.xs),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: context.appComponentTokens.iconSizeXs,
                            color: context.appTextPalette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing.md),
              if (errorMessage != null)
                OverviewCardErrorRow(
                  message: errorMessage!,
                  onRetry: onRetry,
                  retryKey: const Key('overview-workbench-retry-button'),
                )
              else if (isEmpty && !isLoading)
                ConstrainedBox(
                  key: const Key('overview-workbench-empty'),
                  constraints: BoxConstraints(
                    minHeight: spacing.xxxl + spacing.xl,
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: context.appComponentTokens.iconSizeSm,
                          color: context.appTextPalette.success,
                        ),
                        SizedBox(width: spacing.md),
                        Text(
                          l10n.overviewWorkbenchEmpty,
                          style: context.appText.body.copyWith(
                            fontWeight: FontWeight.w500,
                            color: context.appTextPalette.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                AppSkeletonizer(
                  enabled: isLoading,
                  child: _buildMetricGrid(context, l10n),
                ),
            ],
          ),
          SizedBox(height: spacing.lg),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Divider(
                height: 1,
                thickness: 1,
                color: context.appColors.divider,
              ),
              SizedBox(height: spacing.md),
              diagnostics,
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricGrid(BuildContext context, AppLocalizations l10n) {
    final metrics = <Widget>[
      _buildMetric(
        context,
        key: const Key('overview-workbench-downloading'),
        icon: Icons.download_rounded,
        label: l10n.downloadStateDownloading,
        count: downloading,
        tone: AppTextTone.accent,
      ),
      _buildMetric(
        context,
        key: const Key('overview-workbench-importing'),
        icon: Icons.inventory_2_outlined,
        label: l10n.downloadImportStatusRunning,
        count: importing,
        tone: AppTextTone.info,
      ),
      _buildMetric(
        context,
        key: const Key('overview-workbench-imported'),
        icon: Icons.task_alt_rounded,
        label: l10n.downloadImportStatusCompleted,
        count: imported,
        tone: AppTextTone.success,
      ),
      _buildMetric(
        context,
        key: const Key('overview-workbench-pending-index'),
        icon: Icons.image_search_rounded,
        label: l10n.overviewPendingIndex,
        count: pendingIndexCount,
        tone: AppTextTone.warning,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 340) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (
                  var index = 0;
                  index < metrics.length;
                  index++
                ) ...<Widget>[
                  if (index > 0)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.appSpacing.sm,
                      ),
                      child: VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: context.appColors.divider,
                      ),
                    ),
                  Expanded(child: metrics[index]),
                ],
              ],
            ),
          );
        }
        return Column(
          children: <Widget>[
            for (var index = 0; index < metrics.length; index++) ...<Widget>[
              if (index > 0)
                Divider(
                  height: context.appSpacing.md,
                  thickness: 1,
                  color: context.appColors.divider,
                ),
              metrics[index],
            ],
          ],
        );
      },
    );
  }

  Widget _buildMetric(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required int count,
    required AppTextTone tone,
  }) {
    final spacing = context.appSpacing;
    return Padding(
      key: key,
      padding: EdgeInsets.all(spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                icon,
                size: context.appComponentTokens.iconSizeSm,
                color: context.appTextPalette.colorFor(tone),
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMid,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Text(
            formatAppCount(count),
            style:
                (count > 0
                        ? context.appText.headline
                        : context.appText.headline.copyWith(
                            color: context.appTextPalette.muted,
                          ))
                    .copyWith(
                      height: 1,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
          ),
        ],
      ),
    );
  }
}
