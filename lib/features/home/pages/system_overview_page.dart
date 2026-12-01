import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/asset_summary_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/home/widgets/storage_usage_card.dart';
import 'package:sakuramedia/features/home/widgets/watch_trend_card.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';

class MobileSystemOverviewPage extends ConsumerWidget {
  const MobileSystemOverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(overviewSystemInfoProvider);
    final notifier = ref.read(overviewSystemInfoProvider.notifier);
    return AppAdaptiveRefreshScrollView(
      onRefresh: notifier.refresh,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AssetSummaryCard(
                status: state.status.value,
                pendingIndexCount: pendingIndexCount(
                  state.imageSearchStatus.value,
                ),
                isLoading: state.status.isLoading,
                errorMessage: overviewLegErrorMessage(state.status),
                onRetry: notifier.loadStatus,
              ),
              SizedBox(height: context.appSpacing.lg),
              OverviewSurface(
                tone: OverviewSurfaceTone.insight,
                padding: EdgeInsets.all(context.appSpacing.lg),
                child: WatchTrendCard(
                  trend: state.watchTrend.value,
                  range: state.watchTrendRange,
                  onRangeChanged: notifier.setWatchTrendRange,
                  compactSelector: true,
                  isLoading: state.watchTrend.isLoading,
                  errorMessage: overviewLegErrorMessage(state.watchTrend),
                  onRetry: notifier.loadWatchTrend,
                  embedded: true,
                ),
              ),
              SizedBox(height: context.appSpacing.lg),
              OverviewSurface(
                tone: OverviewSurfaceTone.insight,
                padding: EdgeInsets.all(context.appSpacing.lg),
                child: StorageUsageCard(
                  libraries: state.insights.value?.mediaLibraries,
                  isLoading: state.insights.isLoading,
                  errorMessage: overviewLegErrorMessage(state.insights),
                  onRetry: notifier.loadInsights,
                  embedded: true,
                ),
              ),
              SizedBox(height: context.appSpacing.lg),
              ServiceHealthCard(
                imageSearchStatus: state.imageSearchStatus.value,
                isLoading: state.imageSearchStatus.isLoading,
                isRebuildingIndex: state.isResettingImageSearch,
                onRebuildIndex: () => _confirmImageSearchReset(
                  context,
                  notifier,
                  state.imageSearchStatus.value?.indexSpace.indexedSpaceId,
                  state.imageSearchStatus.value?.indexSpace.currentSpaceId,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmImageSearchReset(
    BuildContext context,
    OverviewSystemInfo notifier,
    String? indexedSpaceId,
    String? currentSpaceId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final spaceMessage = indexedSpaceId == null
        ? l10n.overviewImageSearchSpaceUnknown
        : l10n.overviewImageSearchSpaceChanged(
            indexedSpaceId,
            currentSpaceId ?? l10n.commonUnknown,
          );
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.systemMaintenanceRebuildDialogTitle,
      message: l10n.overviewRebuildIndexConfirm(spaceMessage),
      confirmLabel: l10n.systemMaintenanceRebuildIndex,
      danger: true,
      onConfirm: notifier.resetImageSearch,
      failureFallback: l10n.systemMaintenanceRebuildFailed,
    );
    if (confirmed && context.mounted) {
      showToast(l10n.systemMaintenanceRebuildStarted, tone: AppToastTone.info);
    }
  }
}

/// 移动端「服务健康」卡：展示嵌入服务与以图搜图索引状态，并支持触发重建。
class ServiceHealthCard extends StatelessWidget {
  const ServiceHealthCard({
    super.key,
    required this.imageSearchStatus,
    required this.isLoading,
    required this.isRebuildingIndex,
    this.onRebuildIndex,
  });

  final StatusImageSearchDto? imageSearchStatus;
  final bool isLoading;
  final bool isRebuildingIndex;
  final VoidCallback? onRebuildIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showSkeleton = isLoading && imageSearchStatus == null;
    final status = showSkeleton
        ? imageSearchStatusPlaceholder()
        : imageSearchStatus;
    final requiresRebuild = status?.indexSpace.requiresRebuild ?? false;
    final isRebuilding =
        isRebuildingIndex || (status?.indexSpace.isRebuilding ?? false);

    return AppSkeletonizer(
      enabled: showSkeleton,
      child: AppContentCard(
        title: l10n.overviewServiceHealth,
        padding: EdgeInsets.all(context.appSpacing.lg),
        headerBottomSpacing: context.appSpacing.xs,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildRow(
              context,
              label: l10n.overviewEmbeddingService,
              value: embeddingServiceHealthLabel(status, l10n),
              valueTone: embeddingServiceHealthTone(status),
            ),
            Divider(height: 1, thickness: 1, color: context.appColors.divider),
            _buildRow(
              context,
              label: l10n.systemMaintenanceImageSearchTitle,
              value: imageSearchIndexSpaceLabel(status, l10n),
              valueTone: imageSearchIndexSpaceTone(status),
              action: requiresRebuild || isRebuilding
                  ? AppButton(
                      label: isRebuilding
                          ? l10n.systemMaintenanceRebuilding
                          : l10n.overviewRebuild,
                      size: AppButtonSize.small,
                      isLoading: isRebuilding,
                      onPressed: isRebuilding ? null : onRebuildIndex,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context, {
    required String label,
    required String value,
    AppTextTone valueTone = AppTextTone.primary,
    Widget? action,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.appSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: context.appText.body)),
          SizedBox(width: context.appSpacing.sm),
          Text(
            value,
            style: context.appText.bodyMid.copyWith(
              color: context.appTextPalette.colorFor(valueTone),
            ),
          ),
          if (action != null) ...<Widget>[
            SizedBox(width: context.appSpacing.md),
            action,
          ],
        ],
      ),
    );
  }
}
