import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/discovery_roam_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';

/// 发现页「漫游」Tab：极简「全部 / 仅可播放」切换 + 真虚拟化无限探索网格流。
class DiscoveryRoamTab extends ConsumerWidget {
  const DiscoveryRoamTab({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final roamAsync = ref.watch(discoveryRoamProvider);
    final notifier = ref.read(discoveryRoamProvider.notifier);
    final state = roamAsync.value ?? const DiscoveryRoamState();
    final isInitialLoading = roamAsync.isLoading && roamAsync.value == null;
    final isInitialError = roamAsync.hasError && roamAsync.value == null;
    final gap = mobile ? spacing.md : spacing.lg;

    final slivers = <Widget>[
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (mobile) SizedBox(height: spacing.sm),
            AppSegmentedControl<RoamScope>(
              selected: state.scope,
              onChanged: notifier.setScope,
              enabled: !isInitialLoading && !state.isRefreshing,
              size: mobile ? AppSegmentedSize.compact : AppSegmentedSize.regular,
              layout: AppSegmentedLayout.scrollable,
              items: <AppSegmentedItem<RoamScope>>[
                AppSegmentedItem<RoamScope>(
                  value: RoamScope.all,
                  label: l10n.discoveryRoamScopeAll,
                ),
                AppSegmentedItem<RoamScope>(
                  value: RoamScope.playable,
                  label: l10n.discoveryRoamScopePlayable,
                ),
              ],
            ),
            SizedBox(height: gap),
            if (state.bannerError case final message?) ...<Widget>[
              AppInlineErrorBanner(message: message, onRetry: notifier.refresh),
              SizedBox(height: gap),
            ],
          ],
        ),
      ),
      if (isInitialLoading)
        AppSkeletonizer.sliver(
          enabled: true,
          child: MovieSummarySliver(
            items: movieListItemPlaceholders(count: mobile ? 6 : 12),
          ),
        )
      else if (isInitialError)
        SliverToBoxAdapter(
          child: AppErrorState(
            title: l10n.baseActionFailed,
            message: apiErrorMessage(
              roamAsync.error!,
              fallback: l10n.discoveryRoamLoadFailed,
              l10n: l10n,
            ),
            onRetry: notifier.reload,
            variant: AppStatePanelVariant.section,
          ),
        )
      else if (state.items.isEmpty)
        SliverToBoxAdapter(
          child: AppEmptyState(
            icon: Icons.explore_off_outlined,
            title: l10n.discoveryRoamEmptyTitle,
            message: state.scope == RoamScope.playable
                ? l10n.discoveryRoamEmptyPlayableMessage
                : l10n.discoveryRoamEmptyMessage,
            retryLabel: state.scope == RoamScope.playable
                ? l10n.discoveryRoamScopeAll
                : l10n.commonRetry,
            onRetry: state.scope == RoamScope.playable
                ? () => notifier.setScope(RoamScope.all)
                : notifier.reload,
          ),
        )
      else ...<Widget>[
        MovieSummarySliver(
          items: state.items,
          actions: MovieSummaryActions(
            useDefaultSubscription: true,
            enableFeatureActions: !mobile,
            onTap: (movie) => context.push(
              AppPaths.movieDetail(movie.movieNumber, mobile: mobile),
              extra: mobile ? null : desktopDiscoverPath,
            ),
            onMenuRequest: (movie, globalPosition) =>
                requestMovieCollectionMenu(
                  context,
                  movie.movieNumber,
                  globalPosition,
                  isSubscribed: movie.isSubscribed,
                  isBlacklisted: movie.isBlacklisted,
                  isWatched: movie.watchProgress?.finished ?? false,
                  movieTitle: movie.title,
                  movieCoverUrl: movie.preferredCoverUrl,
                  mobile: mobile,
                ),
          ),
        ),
        if (state.isLoadingMore || state.loadMoreError != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: gap),
              child: AppPagedLoadMoreFooter(
                isLoading: state.isLoadingMore,
                errorMessage: state.loadMoreError,
                onRetry: notifier.loadMore,
              ),
            ),
          ),
      ],
      SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
    ];

    final scrollView = AppPagedLoadMoreScope(
      canLoadMore: () =>
          ref.read(discoveryRoamProvider).value?.canAutoLoadMore ?? false,
      onLoadMore: () => ref.read(discoveryRoamProvider.notifier).loadMore(),
      child: mobile
          ? AppAdaptiveRefreshScrollView(
              onRefresh: notifier.refresh,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: slivers,
            )
          : CustomScrollView(slivers: slivers),
    );

    final overlaid = AppFilterResultLoadingOverlay(
      isLoading: state.isRefreshing,
      hasPreviousItems: state.items.isNotEmpty,
      child: scrollView,
    );

    if (mobile) {
      return overlaid;
    }

    return AppPageRefreshScope(onRefresh: notifier.refresh, child: overlaid);
  }
}
