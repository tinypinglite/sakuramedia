import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/features/discovery/data/daily_recommendation_movie_dto.dart';
import 'package:sakuramedia/features/discovery/data/hot_actress_release_movie_dto.dart';
import 'package:sakuramedia/features/discovery/data/moment_recommendation_dto.dart';
import 'package:sakuramedia/features/discovery/presentation/moment_recommendation_mapping.dart';
import 'package:sakuramedia/features/discovery/presentation/providers/discovery_recommendation_feeds_provider.dart';
import 'package:sakuramedia/features/moments/presentation/actions/moment_preview_flow.dart';
import 'package:sakuramedia/features/moments/presentation/moment_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/moments/presentation/moment_listing_models.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/domain/moments/moment_grid.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_summary_grid.dart';

/// 推荐影片列表共享实现：桌面 / 移动布局差异由 [mobile] 驱动。
class DiscoveryMoviesContent extends StatelessWidget {
  const DiscoveryMoviesContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pageSize = mobile ? 18 : 24;
    final provider = dailyRecommendationFeedProvider(pageSize);
    return _DiscoveryMovieListContent<DailyRecommendationMovieDto>(
      keyPrefix: mobile ? 'mobile-discover-movies' : 'desktop-discover-movies',
      headerGap: mobile ? context.appSpacing.md : context.appSpacing.lg,
      placeholderCount: mobile ? 6 : 12,
      basePath: mobile ? mobileMoviesPath : desktopMoviesPath,
      enablePullToRefresh: mobile,
      initialLoadErrorText: l10n.errorRecommendedMovieLoadFailed,
      loadMoreErrorText: l10n.errorLoadMoreRecommendedMoviesFailed,
      emptyMessage: l10n.discoveryRecommendedEmpty,
      // 中立化 loadMore 状态：翻页 loading/失败只重建独立页脚，不重建网格。
      watch: (ref) => ref.watch(
        provider.select(
          (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
        ),
      ),
      loadMore: (ref) => ref.read(provider.notifier).loadMore(),
      reload: (ref) => ref.read(provider.notifier).reload(),
      refresh: (ref) => ref.read(provider.notifier).refresh(),
      movieOf: (item) => item.movie,
      watchLoadMoreFooter: (ref) => ref.watch(
        provider.select((asyncState) {
          final paged = asyncState.value;
          if (paged == null || paged.isEmpty) {
            return (isLoading: false, errorMessage: null, hasItems: false);
          }
          return (
            isLoading: paged.isLoadingMore,
            errorMessage: paged.loadMoreErrorMessage,
            hasItems: true,
          );
        }),
      ),
      canLoadMore: (ref) => ref.read(provider).value?.canAutoLoadMore ?? false,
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
    return _DiscoveryMovieListContent<HotActressReleaseMovieDto>(
      keyPrefix: mobile
          ? 'mobile-hot-actress-releases'
          : 'desktop-hot-actress-releases',
      headerGap: mobile ? context.appSpacing.md : context.appSpacing.lg,
      placeholderCount: mobile ? 6 : 12,
      basePath: mobile ? mobileMoviesPath : desktopMoviesPath,
      enablePullToRefresh: mobile,
      initialLoadErrorText: l10n.errorHotNewMovieLoadFailed,
      loadMoreErrorText: l10n.errorLoadMoreHotNewMoviesFailed,
      emptyMessage: l10n.discoveryHotNewEmpty,
      // 中立化 loadMore 状态：翻页 loading/失败只重建独立页脚，不重建网格。
      watch: (ref) => ref.watch(
        provider.select(
          (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
        ),
      ),
      loadMore: (ref) => ref.read(provider.notifier).loadMore(),
      reload: (ref) => ref.read(provider.notifier).reload(),
      refresh: (ref) => ref.read(provider.notifier).refresh(),
      movieOf: (item) => item.movie,
      watchLoadMoreFooter: (ref) => ref.watch(
        provider.select((asyncState) {
          final paged = asyncState.value;
          if (paged == null || paged.isEmpty) {
            return (isLoading: false, errorMessage: null, hasItems: false);
          }
          return (
            isLoading: paged.isLoadingMore,
            errorMessage: paged.loadMoreErrorMessage,
            hasItems: true,
          );
        }),
      ),
      canLoadMore: (ref) => ref.read(provider).value?.canAutoLoadMore ?? false,
      useDefaultSubscriptionActions: true,
      secondaryLabelOf: (item) {
        final name = item.hotActressName.trim();
        return name.isEmpty ? null : l10n.discoveryHotActressBadge(name);
      },
    );
  }
}

class _DiscoveryMovieListContent<T> extends ConsumerStatefulWidget {
  const _DiscoveryMovieListContent({
    required this.keyPrefix,
    required this.headerGap,
    required this.placeholderCount,
    required this.basePath,
    required this.initialLoadErrorText,
    required this.loadMoreErrorText,
    required this.emptyMessage,
    required this.watch,
    required this.watchLoadMoreFooter,
    required this.canLoadMore,
    required this.loadMore,
    required this.reload,
    required this.refresh,
    required this.movieOf,
    this.enablePullToRefresh = false,
    this.useDefaultSubscriptionActions = false,
    this.secondaryLabelOf,
  });

  final String keyPrefix;
  final double headerGap;
  final int placeholderCount;
  final String basePath;
  final String initialLoadErrorText;
  final String loadMoreErrorText;
  final String emptyMessage;
  final AsyncValue<PagedListState<T>> Function(WidgetRef ref) watch;

  /// loadMore 状态的窄订阅：页脚用它 watch，只在 loading/失败/条目空否变化时重建。
  final ({bool isLoading, String? errorMessage, bool hasItems}) Function(
    WidgetRef ref,
  )
  watchLoadMoreFooter;

  /// 读实时分页状态，判断当前是否允许自动请求下一页。
  final bool Function(WidgetRef ref) canLoadMore;
  final Future<void> Function(WidgetRef ref) loadMore;
  final Future<void> Function(WidgetRef ref) reload;
  final Future<String?> Function(WidgetRef ref) refresh;
  final MovieListItemDto Function(T item) movieOf;
  final bool useDefaultSubscriptionActions;
  final String? Function(T item)? secondaryLabelOf;
  final bool enablePullToRefresh;

  @override
  ConsumerState<_DiscoveryMovieListContent<T>> createState() =>
      _DiscoveryMovieListContentState<T>();
}

class _DiscoveryMovieListContentState<T>
    extends ConsumerState<_DiscoveryMovieListContent<T>> {
  final ScrollController _scrollController = ScrollController();
  String? _refreshError;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final errorMessage = await widget.refresh(ref);
    if (mounted) {
      setState(() => _refreshError = errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = widget.watch(ref);
    final paged = async.value ?? PagedListState<T>();

    final sliver = SliverMainAxisGroup(
      key: Key('${widget.keyPrefix}-page'),
      slivers: [
        _buildBody(context, async, paged),
        // loadMore 页脚独立订阅：翻页状态翻转只重建它，不重建上面网格。
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) {
            final footer = widget.watchLoadMoreFooter(ref);
            if (!footer.hasItems) {
              return null;
            }
            return (
              isLoading: footer.isLoading,
              errorMessage: footer.errorMessage ?? widget.loadMoreErrorText,
            );
          },
          onLoadMore: (ref) => unawaited(widget.loadMore(ref)),
        ),
      ],
    );

    return AppFixedHeaderLayout(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: widget.headerGap),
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
          canLoadMore: () => widget.canLoadMore(ref),
          onLoadMore: () => widget.loadMore(ref),
          child: widget.enablePullToRefresh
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

  Widget _buildBody(
    BuildContext context,
    AsyncValue<PagedListState<T>> async,
    PagedListState<T> paged,
  ) {
    if (async.hasError) {
      return SliverToBoxAdapter(
        child: DiscoveryRetryEmptyState(
          message: widget.initialLoadErrorText,
          onRetry: () => widget.reload(ref),
        ),
      );
    }
    final secondaryLabels = <String, String>{};
    for (final item in paged.items) {
      final label = widget.secondaryLabelOf?.call(item)?.trim();
      if (label != null && label.isNotEmpty) {
        secondaryLabels[widget.movieOf(item).movieNumber] = label;
      }
    }
    final isLoading = async.isLoading && async.value == null;
    final hoverActions = movieCardHoverFeatureActions(context);
    return AppSkeletonizer.sliver(
      enabled: isLoading,
      child: MovieSummarySliver(
        items: isLoading
            ? movieListItemPlaceholders(count: widget.placeholderCount)
            : paged.items.map(widget.movieOf).toList(growable: false),
        emptyMessage: widget.emptyMessage,
        secondaryLabelForMovie: secondaryLabels.isEmpty
            ? null
            : (movie) => secondaryLabels[movie.movieNumber],
        useDefaultSubscriptionActions: widget.useDefaultSubscriptionActions,
        onMovieTap: (movie) => _openMovieDetail(movie.movieNumber),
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
  }

  void _openMovieDetail(String movieNumber) {
    context.push(_movieDetailPath(movieNumber));
  }

  String _movieDetailPath(String movieNumber) {
    final encoded = Uri.encodeComponent(movieNumber);
    return '${widget.basePath}/$encoded';
  }
}

/// 推荐时刻列表共享实现：桌面 / 移动布局与预览差异由 [mobile] 驱动。
class DiscoveryMomentsContent extends ConsumerStatefulWidget {
  const DiscoveryMomentsContent({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<DiscoveryMomentsContent> createState() =>
      _DiscoveryMomentsContentState();
}

class _DiscoveryMomentsContentState
    extends ConsumerState<DiscoveryMomentsContent> {
  final ScrollController _scrollController = ScrollController();
  String? _refreshError;

  int get _pageSize => widget.mobile ? 18 : 24;
  String get _keyPrefix =>
      widget.mobile ? 'mobile-discover-moments' : 'desktop-discover-moments';
  String get _fallbackPath =>
      widget.mobile ? mobileOverviewPath : desktopDiscoverMomentsPath;
  Key? get _previewDrawerKey => widget.mobile
      ? const Key('mobile-discover-moments-preview-bottom-sheet')
      : null;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final provider = momentRecommendationFeedProvider(_pageSize);
    final errorMessage = await ref.read(provider.notifier).refresh();
    if (mounted) {
      setState(() => _refreshError = errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = momentRecommendationFeedProvider(_pageSize);
    // 中立化 loadMore 状态：翻页 loading/失败只重建独立页脚，不重建网格。
    final async = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final paged =
        async.value ?? const PagedListState<MomentRecommendationDto>();

    final sliver = SliverMainAxisGroup(
      key: Key('$_keyPrefix-page'),
      slivers: [
        _buildBody(context, async, paged),
        // loadMore 页脚独立订阅：翻页状态翻转只重建它，不重建上面网格。
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            provider.select((s) {
              final moments = s.value;
              if (moments == null || moments.isEmpty) {
                return null;
              }
              return (
                isLoading: moments.isLoadingMore,
                errorMessage: moments.loadMoreErrorMessage,
              );
            }),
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
                key: Key('$_keyPrefix-refresh-error'),
                message: message,
                retryKey: Key('$_keyPrefix-refresh-retry'),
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

  Widget _buildBody(
    BuildContext context,
    AsyncValue<PagedListState<MomentRecommendationDto>> async,
    PagedListState<MomentRecommendationDto> paged,
  ) {
    if (async.isLoading && async.value == null) {
      // loading 用占位时刻渲染真实网格，由 [AppSkeletonizer] 灰化。
      return AppSkeletonizer.sliver(
        enabled: true,
        child: MomentSliver(
          items: momentListPlaceholders(count: _pageSize),
          onItemTap: _ignoreMomentTap,
        ),
      );
    }
    if (async.hasError) {
      final provider = momentRecommendationFeedProvider(_pageSize);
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
      onItemTap: _openMomentPreview,
      onItemPlay: (item) => unawaited(
        playMomentItem(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        ),
      ),
      onItemOpenMovie: (item) => openMomentSourceMovie(
        context: context,
        item: item,
        fallbackPath: _fallbackPath,
      ),
      onItemAddToCollection: (item) => unawaited(
        addMomentItemToCollection(context, item: item, isRecommendation: true),
      ),
    );
  }

  Future<void> _openMomentPreview(MomentListItem item) {
    return showMomentPreviewFlow(
      context: context,
      item: item,
      fallbackPath: _fallbackPath,
      drawerKey: _previewDrawerKey,
      isRecommendation: true,
    );
  }
}

void _ignoreMomentTap(MomentListItem _) {}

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
