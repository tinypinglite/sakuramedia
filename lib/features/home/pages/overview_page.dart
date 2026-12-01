import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/asset_summary_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_movie_rails.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/home/widgets/overview_work_queue_card.dart';
import 'package:sakuramedia/features/home/widgets/storage_usage_card.dart';
import 'package:sakuramedia/features/home/widgets/watch_trend_card.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/movies/widgets/recent_views_widgets.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_detail_provider.dart';
import 'package:sakuramedia/features/settings/widgets/system_diagnostics_strip.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';

final _recentlyPlayedPlaylistProvider = systemPlaylistProvider(
  PlaylistKind.recentlyPlayed,
);

const double _wideTopRowMinHeight = 220;
const double _wideTopRowMinWidth = 1000;

class DesktopOverviewPage extends ConsumerStatefulWidget {
  const DesktopOverviewPage({super.key});

  @override
  ConsumerState<DesktopOverviewPage> createState() =>
      _DesktopOverviewPageState();
}

class _DesktopOverviewPageState extends ConsumerState<DesktopOverviewPage> {
  bool _refreshFailed = false;

  Future<void> _refreshOverview(BuildContext context) async {
    final recentPlaylist = ref.read(_recentlyPlayedPlaylistProvider).value;
    ref.invalidate(_recentlyPlayedPlaylistProvider);
    ref.invalidate(recentViewsProvider);
    try {
      await Future.wait<void>([
        ref.read(overviewSystemInfoProvider.notifier).load(),
        refreshOverviewPersonalMovieRails(
          ref,
          mobile: false,
          continuePlaylistId: recentPlaylist?.id,
        ),
        ref.read(_recentlyPlayedPlaylistProvider.future).then<void>((_) {}),
        ref.read(recentViewsProvider.future).then<void>((_) {}),
      ]);
      if (mounted && _refreshFailed) {
        setState(() => _refreshFailed = false);
      }
    } catch (_) {
      if (mounted) setState(() => _refreshFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final systemInfo = ref.watch(overviewSystemInfoProvider);
    final systemInfoNotifier = ref.read(overviewSystemInfoProvider.notifier);
    final recentPlaylist = ref.watch(_recentlyPlayedPlaylistProvider).value;

    return AppPageRefreshScope(
      onRefresh: () => _refreshOverview(context),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: OverviewPageHeader(
              isConnected:
                  systemInfo.status.value != null &&
                  !systemInfo.status.hasError,
              onImportTap: () => context.go(desktopMediaImportPath),
            ),
          ),
          if (_refreshFailed)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: context.appSpacing.md),
                child: AppInlineErrorBanner(
                  message: l10n.overviewRefreshFailed,
                  onRetry: () => _refreshOverview(context),
                ),
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.lg)),
          SliverToBoxAdapter(
            child: _buildTopRow(context, systemInfo, systemInfoNotifier),
          ),
          SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.xl)),
          SliverToBoxAdapter(
            child: _buildInsightsBand(context, systemInfo, systemInfoNotifier),
          ),
          SliverToBoxAdapter(
            child: OverviewPersonalMovieRails(
              mobile: false,
              continuePlaylistId: recentPlaylist?.id,
            ),
          ),
          SliverToBoxAdapter(
            child: RecentViewsSection(
              spacingBefore: context.appSpacing.xl,
              onMoreTap: () => context.push(AppPaths.recentViews()),
              onMovieTap: (movieNumber) => context.push(
                AppPaths.movieDetail(movieNumber),
                extra: desktopOverviewPath,
              ),
              onActorTap: (actorId) => context.push(
                AppPaths.actorDetail(actorId),
                extra: desktopOverviewPath,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopRow(
    BuildContext context,
    OverviewSystemInfoState systemInfo,
    OverviewSystemInfo notifier,
  ) {
    final insights = systemInfo.insights.value;
    final downloadTasks =
        insights?.downloadTasks ?? const StatusDownloadTaskSummaryDto();
    final pendingIndex = pendingIndexCount(systemInfo.imageSearchStatus.value);
    final asset = AssetSummaryCard(
      status: systemInfo.status.value,
      pendingIndexCount: pendingIndex,
      isLoading: systemInfo.status.isLoading,
      errorMessage: overviewLegErrorMessage(systemInfo.status),
      onRetry: notifier.loadStatus,
    );
    Widget buildWorkbench({double? minHeight}) => OverviewWorkQueueCard(
      downloading: downloadTasks.downloading,
      importing: downloadTasks.importing,
      imported: downloadTasks.imported,
      pendingIndexCount: pendingIndex,
      diagnostics: const SystemDiagnosticsStrip(),
      onAllTasksTap: () => context.go(desktopDownloadTasksPath),
      isLoading: systemInfo.insights.isLoading && insights == null,
      errorMessage: overviewLegErrorMessage(systemInfo.insights),
      onRetry: notifier.loadInsights,
      minHeight: minHeight,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _wideTopRowMinWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              asset,
              SizedBox(height: context.appSpacing.lg),
              buildWorkbench(),
            ],
          );
        }
        final gap = context.appSpacing.lg;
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
                    child: asset,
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

  Widget _buildInsightsBand(
    BuildContext context,
    OverviewSystemInfoState state,
    OverviewSystemInfo notifier,
  ) {
    final trend = OverviewSurface(
      tone: OverviewSurfaceTone.insight,
      padding: EdgeInsets.all(context.appSpacing.lg),
      child: WatchTrendCard(
        trend: state.watchTrend.value,
        range: state.watchTrendRange,
        onRangeChanged: notifier.setWatchTrendRange,
        isLoading: state.watchTrend.isLoading,
        errorMessage: overviewLegErrorMessage(state.watchTrend),
        onRetry: notifier.loadWatchTrend,
        embedded: true,
      ),
    );
    final storage = OverviewSurface(
      tone: OverviewSurfaceTone.insight,
      padding: EdgeInsets.all(context.appSpacing.lg),
      child: StorageUsageCard(
        libraries: state.insights.value?.mediaLibraries,
        isLoading: state.insights.isLoading,
        errorMessage: overviewLegErrorMessage(state.insights),
        onRetry: notifier.loadInsights,
        embedded: true,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 960) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              trend,
              SizedBox(height: context.appSpacing.lg),
              storage,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 7, child: trend),
              SizedBox(width: context.appSpacing.lg),
              Expanded(flex: 5, child: storage),
            ],
          ),
        );
      },
    );
  }
}
