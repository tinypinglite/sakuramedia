import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/discovery_recommendation_feeds_provider.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/features/moments/widgets/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/widgets/moment_preview_flow.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';

/// 推荐影片列表共享实现：桌面 / 移动布局差异由 [mobile] 驱动。
class DiscoveryMoviesContent extends StatelessWidget {
  const DiscoveryMoviesContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pageSize = mobile ? 18 : 24;
    final provider = dailyRecommendationFeedProvider(pageSize);
    return _DiscoveryMovieListContent<
      DailyRecommendationMovieDto,
      DailyRecommendationFeed
    >(
      mobile: mobile,
      keyPrefix: mobile ? 'mobile-discover-movies' : 'desktop-discover-movies',
      initialLoadErrorText: l10n.errorRecommendedMovieLoadFailed,
      emptyMessage: l10n.discoveryRecommendedEmpty,
      provider: provider,
      movieOf: (item) => item.movie,
    );
  }
}

/// 热门新片列表，复用与每日推荐一致的分页和卡片交互。
class HotActressReleasesContent extends StatelessWidget {
  const HotActressReleasesContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pageSize = mobile ? 18 : 24;
    final provider = hotActressReleaseFeedProvider(pageSize);
    return _DiscoveryMovieListContent<
      HotActressReleaseMovieDto,
      HotActressReleaseFeed
    >(
      mobile: mobile,
      keyPrefix: mobile
          ? 'mobile-hot-actress-releases'
          : 'desktop-hot-actress-releases',
      initialLoadErrorText: l10n.errorHotNewMovieLoadFailed,
      emptyMessage: l10n.discoveryHotNewEmpty,
      provider: provider,
      movieOf: (item) => item.movie,
      useDefaultSubscriptionActions: true,
      secondaryLabelOf: (item) {
        final name = item.hotActressName.trim();
        return name.isEmpty ? null : l10n.discoveryHotActressBadge(name);
      },
    );
  }
}

class _DiscoveryMovieListContent<
  T,
  N extends PagedAsyncNotifierMixin<PagedListState<T>, T>
>
    extends StatelessWidget {
  const _DiscoveryMovieListContent({
    required this.mobile,
    required this.keyPrefix,
    required this.initialLoadErrorText,
    required this.emptyMessage,
    required this.provider,
    required this.movieOf,
    this.useDefaultSubscriptionActions = false,
    this.secondaryLabelOf,
  });

  final bool mobile;
  final String keyPrefix;
  final String initialLoadErrorText;
  final String emptyMessage;
  final AsyncNotifierProvider<N, PagedListState<T>> provider;
  final MovieListItemDto Function(T item) movieOf;
  final bool useDefaultSubscriptionActions;
  final String? Function(T item)? secondaryLabelOf;

  @override
  Widget build(BuildContext context) {
    final basePath = mobile ? mobileMoviesPath : desktopMoviesPath;
    final placeholderCount = mobile ? 6 : 12;
    return _DiscoveryPagedScaffold<T, N>(
      mobile: mobile,
      keyPrefix: keyPrefix,
      provider: provider,
      bodyBuilder: (context, ref, async, paged) {
        if (async.hasError) {
          return SliverToBoxAdapter(
            child: DiscoveryRetryEmptyState(
              message: initialLoadErrorText,
              onRetry: () => ref.read(provider.notifier).reload(),
            ),
          );
        }
        final secondaryLabels = <String, String>{
          for (final item in paged.items)
            if (secondaryLabelOf?.call(item)?.trim() case final label?
                when label.isNotEmpty)
              movieOf(item).movieNumber: label,
        };
        final isLoading = async.isLoading && async.value == null;
        final hoverActions = movieCardHoverFeatureActions(context);
        return AppSkeletonizer.sliver(
          enabled: isLoading,
          child: MovieSummarySliver(
            items: isLoading
                ? movieListItemPlaceholders(count: placeholderCount)
                : paged.items.map(movieOf).toList(growable: false),
            emptyMessage: emptyMessage,
            secondaryLabelForMovie: secondaryLabels.isEmpty
                ? null
                : (movie) => secondaryLabels[movie.movieNumber],
            useDefaultSubscriptionActions: useDefaultSubscriptionActions,
            onMovieTap: (movie) => context.push(
              '$basePath/${Uri.encodeComponent(movie.movieNumber)}',
            ),
            onMovieMenuRequest: (movie, globalPosition) =>
                requestMovieCollectionMenu(
                  context,
                  movie.movieNumber,
                  globalPosition,
                  isSubscribed: movie.isSubscribed,
                ),
            onMovieToggleCollectionType: hoverActions.toggleCollectionType,
            onMovieBlacklist: hoverActions.blacklist,
          ),
        );
      },
    );
  }
}

/// 推荐时刻列表共享实现：桌面 / 移动布局与预览差异由 [mobile] 驱动。
class DiscoveryMomentsContent extends StatelessWidget {
  const DiscoveryMomentsContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final pageSize = mobile ? 18 : 24;
    final provider = momentRecommendationFeedProvider(pageSize);
    final fallbackPath = mobile
        ? mobileOverviewPath
        : desktopDiscoverMomentsPath;
    final previewDrawerKey = mobile
        ? const Key('mobile-discover-moments-preview-bottom-sheet')
        : null;

    return _DiscoveryPagedScaffold<
      MomentRecommendationDto,
      MomentRecommendationFeed
    >(
      mobile: mobile,
      keyPrefix: mobile
          ? 'mobile-discover-moments'
          : 'desktop-discover-moments',
      provider: provider,
      bodyBuilder: (context, ref, async, paged) {
        if (async.isLoading && async.value == null) {
          return AppSkeletonizer.sliver(
            enabled: true,
            child: MomentSliver(
              items: momentListPlaceholders(count: pageSize),
              onItemTap: _ignoreMomentTap,
            ),
          );
        }
        if (async.hasError) {
          return SliverToBoxAdapter(
            child: DiscoveryRetryEmptyState(
              message: AppLocalizations.of(
                context,
              ).errorRecommendedMomentLoadFailed,
              onRetry: () => ref.read(provider.notifier).reload(),
            ),
          );
        }
        if (paged.isEmpty) {
          return SliverToBoxAdapter(
            child: AppEmptyState(
              message: AppLocalizations.of(context).discoveryMomentEmpty,
            ),
          );
        }
        return MomentSliver(
          items: paged.items
              .map((item) => item.toMomentListItem())
              .toList(growable: false),
          onItemTap: (item) => unawaited(
            showMomentPreviewFlow(
              context: context,
              item: item,
              fallbackPath: fallbackPath,
              drawerKey: previewDrawerKey,
              isRecommendation: true,
            ),
          ),
          onItemPlay: (item) => unawaited(
            playMomentItem(
              context: context,
              item: item,
              fallbackPath: fallbackPath,
            ),
          ),
          onItemOpenMovie: (item) => openMomentSourceMovie(
            context: context,
            item: item,
            fallbackPath: fallbackPath,
          ),
          onItemAddToCollection: (item) => unawaited(
            addMomentItemToCollection(
              context,
              item: item,
              isRecommendation: true,
            ),
          ),
        );
      },
    );
  }
}

void _ignoreMomentTap(dynamic _) {}

class _DiscoveryPagedScaffold<
  T,
  N extends PagedAsyncNotifierMixin<PagedListState<T>, T>
>
    extends ConsumerStatefulWidget {
  const _DiscoveryPagedScaffold({
    required this.mobile,
    required this.keyPrefix,
    required this.provider,
    required this.bodyBuilder,
  });

  final bool mobile;
  final String keyPrefix;
  final AsyncNotifierProvider<N, PagedListState<T>> provider;
  final Widget Function(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<PagedListState<T>> async,
    PagedListState<T> paged,
  )
  bodyBuilder;

  @override
  ConsumerState<_DiscoveryPagedScaffold<T, N>> createState() =>
      _DiscoveryPagedScaffoldState<T, N>();
}

class _DiscoveryPagedScaffoldState<
  T,
  N extends PagedAsyncNotifierMixin<PagedListState<T>, T>
>
    extends ConsumerState<_DiscoveryPagedScaffold<T, N>> {
  final ScrollController _scrollController = ScrollController();
  String? _refreshError;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final errorMessage = await ref.read(widget.provider.notifier).refresh();
    if (mounted) {
      setState(() => _refreshError = errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final async = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final paged = async.value ?? PagedListState<T>();

    final sliver = SliverMainAxisGroup(
      key: Key('${widget.keyPrefix}-page'),
      slivers: [
        widget.bodyBuilder(context, ref, async, paged),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            provider.select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          onLoadMore: (ref) =>
              unawaited(ref.read(provider.notifier).loadMore()),
        ),
      ],
    );

    return AppFixedHeaderLayout(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: widget.mobile
                ? context.appSpacing.md
                : context.appSpacing.lg,
          ),
          if (_refreshError case final message?)
            Padding(
              padding: EdgeInsets.only(bottom: context.appSpacing.sm),
              child: AppInlineErrorBanner(
                key: Key('${widget.keyPrefix}-refresh-error'),
                message: message,
                retryKey: Key('${widget.keyPrefix}-refresh-retry'),
                onRetry: _handleRefresh,
              ),
            ),
        ],
      ),
      child: AppPageRefreshScope(
        onRefresh: _handleRefresh,
        child: AppPagedLoadMoreScope(
          canLoadMore: () => ref.read(provider).value?.canAutoLoadMore ?? false,
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          child: widget.mobile
              ? AppAdaptiveRefreshScrollView(
                  controller: _scrollController,
                  onRefresh: _handleRefresh,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: <Widget>[sliver],
                )
              : CustomScrollView(
                  controller: _scrollController,
                  slivers: [sliver],
                ),
        ),
      ),
    );
  }
}

class DiscoveryRetryEmptyState extends StatelessWidget {
  const DiscoveryRetryEmptyState({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryKey,
  });

  final String message;
  final Future<void> Function() onRetry;
  final Key? retryKey;

  @override
  Widget build(BuildContext context) {
    return AppErrorState(
      title: AppLocalizations.of(context).baseActionFailed,
      message: message,
      retryKey: retryKey,
      onRetry: () => unawaited(onRetry()),
      variant: AppStatePanelVariant.section,
    );
  }
}
