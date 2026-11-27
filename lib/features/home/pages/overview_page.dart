import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/asset_summary_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/features/home/widgets/overview_work_queue_card.dart';
import 'package:sakuramedia/features/home/widgets/storage_usage_card.dart';
import 'package:sakuramedia/features/home/widgets/watch_trend_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/movies/widgets/recent_views_widgets.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_detail_provider.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/settings/widgets/system_diagnostics_strip.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';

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
  static const _latestScope = MovieSummaryScope.latest();
  static const _recentlySubscribedScope =
      MovieSummaryScope.recentlySubscribed();
  static const _continueWatchingFilter = MovieFilterState(
    watchStatus: MovieWatchStatusFilter.watching,
  );
  static const int _previewItemCount = 12;

  bool _refreshFailed = false;

  Future<void> _refreshOverview(BuildContext context) async {
    final recentPlaylist = ref.read(_recentlyPlayedPlaylistProvider).value;
    final futures = <Future<void>>[
      ref.read(overviewSystemInfoProvider.notifier).load(),
      ref.read(movieSummaryProvider(_latestScope).notifier).refresh(),
      ref
          .read(movieSummaryProvider(_recentlySubscribedScope).notifier)
          .refresh(),
      if (recentPlaylist != null)
        ref
            .read(
              movieSummaryProvider(
                MovieSummaryScope.playlist(
                  playlistId: recentPlaylist.id,
                  initialMovieFilter: _continueWatchingFilter,
                ),
              ).notifier,
            )
            .refresh(),
    ];
    ref.invalidate(_recentlyPlayedPlaylistProvider);
    ref.invalidate(recentViewsProvider);
    try {
      await Future.wait<void>([
        ...futures,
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

  Future<void> _toggleMovieSubscription(
    BuildContext context,
    MovieSummaryScope scope,
    String movieNumber,
  ) async {
    final result = await ref
        .read(movieSummaryProvider(scope).notifier)
        .toggleSubscription(movieNumber);
    if (!context.mounted) return;
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final systemInfo = ref.watch(overviewSystemInfoProvider);
    final systemInfoNotifier = ref.read(overviewSystemInfoProvider.notifier);
    final latestAsync = ref.watch(movieSummaryProvider(_latestScope));
    final recentlySubscribedAsync = ref.watch(
      movieSummaryProvider(_recentlySubscribedScope),
    );
    final recentPlaylist = ref.watch(_recentlyPlayedPlaylistProvider).value;
    final recentScope = recentPlaylist == null
        ? null
        : MovieSummaryScope.playlist(
            playlistId: recentPlaylist.id,
            initialMovieFilter: _continueWatchingFilter,
          );
    final recentAsync = recentScope == null
        ? null
        : ref.watch(movieSummaryProvider(recentScope));

    return AppPageRefreshScope(
      onRefresh: () => _refreshOverview(context),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: KeyedSubtree(
              key: const Key('overview-page'),
              child: OverviewPageHeader(
                isConnected:
                    systemInfo.status != null && systemInfo.statusError == null,
                onImportTap: () => DesktopRoutes.mediaImport().go(context),
              ),
            ),
          ),
          if (_refreshFailed)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: context.appSpacing.md),
                child: AppInlineErrorBanner(
                  key: const Key('overview-refresh-error'),
                  message: l10n.overviewRefreshFailed,
                  retryKey: const Key('overview-refresh-retry'),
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
            child: DesktopOverviewInsights(
              state: systemInfo,
              onTrendRangeChanged: systemInfoNotifier.setWatchTrendRange,
              onTrendRetry: systemInfoNotifier.loadWatchTrend,
              onInsightsRetry: systemInfoNotifier.loadInsights,
            ),
          ),
          ..._buildMovieSectionSlivers(
            context,
            title: l10n.overviewRecentlyAdded,
            actionKey: const Key('overview-latest-more'),
            onMore: () => DesktopRoutes.latestMovies().push(context),
            scope: _latestScope,
            async: latestAsync,
            emptyMessage: l10n.overviewNoLatestMovies,
          ),
          if (recentPlaylist != null &&
              recentScope != null &&
              recentAsync != null)
            ..._buildMovieSectionSlivers(
              context,
              title: l10n.overviewContinueWatching,
              trailingText: recentAsync.value == null
                  ? null
                  : l10n.overviewMovieCount(
                      formatCount(recentAsync.value!.paged.total),
                    ),
              actionKey: const Key('overview-recent-played-more'),
              onMore: () => DesktopRoutes.playlistDetail(
                playlistId: recentPlaylist.id,
                fallbackPath: desktopOverviewPath,
              ).push(context),
              scope: recentScope,
              async: recentAsync,
              emptyMessage: l10n.overviewContinueWatchingEmpty,
            ),
          ..._buildMovieSectionSlivers(
            context,
            title: l10n.overviewRecentlySubscribed,
            actionKey: const Key('overview-recently-subscribed-more'),
            onMore: () =>
                DesktopRoutes.recentlySubscribedMovies().push(context),
            scope: _recentlySubscribedScope,
            async: recentlySubscribedAsync,
            emptyMessage: l10n.overviewNoSubscribedMovies,
          ),
          SliverToBoxAdapter(
            child: RecentViewsSection(
              spacingBefore: context.appSpacing.xl,
              actionKey: const Key('overview-recent-views-more'),
              onMoreTap: () => DesktopRoutes.recentViews().push(context),
              onMovieTap: (movieNumber) => DesktopRoutes.movieDetail(
                movieNumber: movieNumber,
                fallbackPath: desktopOverviewPath,
              ).push(context),
              onActorTap: (actorId) => DesktopRoutes.actorDetail(
                actorId: actorId,
                fallbackPath: desktopOverviewPath,
              ).push(context),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMovieSectionSlivers(
    BuildContext context, {
    required String title,
    String? trailingText,
    required Key actionKey,
    required VoidCallback onMore,
    required MovieSummaryScope scope,
    required AsyncValue<MovieSummaryState> async,
    required String emptyMessage,
  }) {
    final l10n = AppLocalizations.of(context);
    final summary = async.value;
    final isLoading = async.isLoading && summary == null;
    final errorMessage = async.hasError && summary == null
        ? scope.errorText(l10n)
        : null;
    return <Widget>[
      SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.xl)),
      SliverToBoxAdapter(
        child: AppSectionHeader(
          title: title,
          trailingText: trailingText,
          actionLabel: l10n.overviewMore,
          actionKey: actionKey,
          onActionTap: onMore,
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.md)),
      SliverToBoxAdapter(
        child: AppSkeletonizer(
          enabled: isLoading,
          child: MovieSummaryRail(
            items: isLoading
                ? movieListItemPlaceholders(count: _previewItemCount)
                : summary?.paged.items.take(_previewItemCount).toList() ??
                      const [],
            errorMessage: errorMessage,
            onMovieTap: (movie) => DesktopRoutes.movieDetail(
              movieNumber: movie.movieNumber,
              fallbackPath: desktopOverviewPath,
            ).push(context),
            onMovieMenuRequest: (movie, globalPosition) =>
                requestMovieCollectionMenu(
                  context,
                  movie.movieNumber,
                  globalPosition,
                  isSubscribed: movie.isSubscribed,
                ),
            onMovieSubscriptionTap: (movie) =>
                _toggleMovieSubscription(context, scope, movie.movieNumber),
            isMovieSubscriptionUpdating: (movie) =>
                summary?.isSubscriptionUpdating(movie.movieNumber) ?? false,
            emptyMessage: emptyMessage,
          ),
        ),
      ),
    ];
  }

  Widget _buildTopRow(
    BuildContext context,
    OverviewSystemInfoState systemInfo,
    OverviewSystemInfo notifier,
  ) {
    final downloadTasks =
        systemInfo.insights?.downloadTasks ??
        const StatusDownloadTaskSummaryDto();
    final pendingIndex = pendingIndexCount(systemInfo.imageSearchStatus);
    final asset = AssetSummaryCard(
      status: systemInfo.status,
      pendingIndexCount: pendingIndex,
      isLoading: systemInfo.isLoadingStatus,
      errorMessage: systemInfo.statusError,
      onRetry: notifier.loadStatus,
    );
    Widget buildWorkbench({double? minHeight}) => OverviewWorkQueueCard(
      downloading: downloadTasks.downloading,
      importing: downloadTasks.importing,
      imported: downloadTasks.imported,
      pendingIndexCount: pendingIndex,
      diagnostics: const SystemDiagnosticsStrip(),
      onAllTasksTap: () => DesktopRoutes.downloadTasks().go(context),
      isLoading: systemInfo.isLoadingInsights && systemInfo.insights == null,
      errorMessage: systemInfo.insightsError,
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
}

/// 桌面概览的数据洞察带：观看趋势与存储分布宽窗口按 7:5 分栏，窄窗口上下排列。
class DesktopOverviewInsights extends StatelessWidget {
  const DesktopOverviewInsights({
    super.key,
    required this.state,
    required this.onTrendRangeChanged,
    required this.onTrendRetry,
    required this.onInsightsRetry,
  });

  static const double wideMinWidth = 960;

  final OverviewSystemInfoState state;
  final ValueChanged<WatchTrendRange> onTrendRangeChanged;
  final VoidCallback onTrendRetry;
  final VoidCallback onInsightsRetry;

  @override
  Widget build(BuildContext context) {
    final trend = OverviewSurface(
      key: const Key('overview-watch-trend-surface'),
      tone: OverviewSurfaceTone.insight,
      padding: EdgeInsets.all(context.appSpacing.lg),
      child: WatchTrendCard(
        trend: state.watchTrend,
        range: state.watchTrendRange,
        onRangeChanged: onTrendRangeChanged,
        isLoading: state.isLoadingWatchTrend,
        errorMessage: state.watchTrendError,
        onRetry: onTrendRetry,
        embedded: true,
      ),
    );
    final storage = OverviewSurface(
      key: const Key('overview-storage-usage-surface'),
      tone: OverviewSurfaceTone.insight,
      padding: EdgeInsets.all(context.appSpacing.lg),
      child: StorageUsageCard(
        libraries: state.insights?.mediaLibraries,
        isLoading: state.isLoadingInsights,
        errorMessage: state.insightsError,
        onRetry: onInsightsRetry,
        embedded: true,
      ),
    );

    return KeyedSubtree(
      key: const Key('overview-insights-band'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < wideMinWidth) {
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
      ),
    );
  }
}
