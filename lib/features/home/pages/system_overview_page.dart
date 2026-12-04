import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/asset_summary_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/home/widgets/overview_work_queue_card.dart';
import 'package:sakuramedia/features/home/widgets/storage_usage_card.dart';
import 'package:sakuramedia/features/home/widgets/watch_trend_card.dart';
import 'package:sakuramedia/features/settings/widgets/system_diagnostics_strip.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_tinted_surface.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';

const double _wideTopRowMinHeight = 220;
const double _wideTopRowMinWidth = 1000;

/// 双端共享「系统概览」页：媒体资产、观看趋势、存储分布，以及桌面工作台队列 / 移动服务健康。
class SystemOverviewPage extends ConsumerWidget {
  const SystemOverviewPage({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final state = ref.watch(overviewSystemInfoProvider);
    final notifier = ref.read(overviewSystemInfoProvider.notifier);
    final pendingIndex = pendingIndexCount(state.imageSearchStatus.value);

    final assetCard = AssetSummaryCard(
      status: state.status.value,
      pendingIndexCount: pendingIndex,
      isLoading: state.status.isLoading,
      errorMessage: overviewLegErrorMessage(state.status),
      onRetry: notifier.loadStatus,
    );
    final trendCard = AppTintedSurface(
      tone: AppTintedSurfaceTone.subtle,
      padding: EdgeInsets.all(spacing.lg),
      child: WatchTrendCard(
        trend: state.watchTrend.value,
        range: state.watchTrendRange,
        onRangeChanged: notifier.setWatchTrendRange,
        compactSelector: mobile,
        isLoading: state.watchTrend.isLoading,
        errorMessage: overviewLegErrorMessage(state.watchTrend),
        onRetry: notifier.loadWatchTrend,
        embedded: true,
      ),
    );
    final storageCard = AppTintedSurface(
      tone: AppTintedSurfaceTone.subtle,
      padding: EdgeInsets.all(spacing.lg),
      child: StorageUsageCard(
        libraries: state.insights.value?.mediaLibraries,
        isLoading: state.insights.isLoading,
        errorMessage: overviewLegErrorMessage(state.insights),
        onRetry: notifier.loadInsights,
        embedded: true,
      ),
    );

    if (mobile) {
      return AppAdaptiveRefreshScrollView(
        onRefresh: notifier.refresh,
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                assetCard,
                SizedBox(height: spacing.lg),
                trendCard,
                SizedBox(height: spacing.lg),
                storageCard,
                SizedBox(height: spacing.lg),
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

    return AppPageRefreshScope(
      onRefresh: notifier.refresh,
      child: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: OverviewPageHeader(
              isConnected: state.status.value != null && !state.status.hasError,
              onImportTap: () => context.go(AppPaths.mediaImport()),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
          SliverToBoxAdapter(
            child: _buildDesktopTopRow(
              context,
              state: state,
              notifier: notifier,
              pendingIndex: pendingIndex,
              assetCard: assetCard,
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: spacing.xl)),
          SliverToBoxAdapter(
            child: _buildDesktopInsightsBand(
              context,
              trendCard: trendCard,
              storageCard: storageCard,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTopRow(
    BuildContext context, {
    required OverviewSystemInfoState state,
    required OverviewSystemInfo notifier,
    required int pendingIndex,
    required Widget assetCard,
  }) {
    final insights = state.insights.value;
    final downloadTasks =
        insights?.downloadTasks ?? const StatusDownloadTaskSummaryDto();
    Widget buildWorkbench({double? minHeight}) => OverviewWorkQueueCard(
      downloading: downloadTasks.downloading,
      importing: downloadTasks.importing,
      imported: downloadTasks.imported,
      pendingIndexCount: pendingIndex,
      diagnostics: const SystemDiagnosticsStrip(),
      onAllTasksTap: () => context.go(desktopDownloadTasksPath),
      isLoading: state.insights.isLoading && insights == null,
      errorMessage: overviewLegErrorMessage(state.insights),
      onRetry: notifier.loadInsights,
      minHeight: minHeight,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = context.appSpacing.lg;
        if (constraints.maxWidth < _wideTopRowMinWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              assetCard,
              SizedBox(height: gap),
              buildWorkbench(),
            ],
          );
        }
        final availableWidth = constraints.maxWidth - gap;
        final assetWidth = availableWidth * 7 / 12;
        return Table(
          columnWidths: <int, TableColumnWidth>{
            0: FixedColumnWidth(assetWidth),
            1: FixedColumnWidth(gap),
            2: FixedColumnWidth(availableWidth - assetWidth),
          },
          children: <TableRow>[
            TableRow(
              children: <Widget>[
                TableCell(
                  verticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: _wideTopRowMinHeight,
                    ),
                    child: assetCard,
                  ),
                ),
                const TableCell(
                  verticalAlignment: TableCellVerticalAlignment.top,
                  child: SizedBox.shrink(),
                ),
                TableCell(
                  verticalAlignment: TableCellVerticalAlignment.fill,
                  child: buildWorkbench(minHeight: _wideTopRowMinHeight),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildDesktopInsightsBand(
    BuildContext context, {
    required Widget trendCard,
    required Widget storageCard,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = context.appSpacing.lg;
        if (constraints.maxWidth < 960) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              trendCard,
              SizedBox(height: gap),
              storageCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 7, child: trendCard),
              SizedBox(width: gap),
              Expanded(flex: 5, child: storageCard),
            ],
          ),
        );
      },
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
