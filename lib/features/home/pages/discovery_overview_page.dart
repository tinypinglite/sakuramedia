import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/pages/discovery_recommendation_page.dart';
import 'package:sakuramedia/features/home/providers/discovery_recommendation_feeds_provider.dart';
import 'package:sakuramedia/features/home/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/home/widgets/taste_profile_section.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/features/moments/widgets/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/widgets/moment_preview_flow.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';

/// 发现首页共享内容：移动 tab 与桌面独立页只在壳和路由上不同。
class DiscoveryOverviewContent extends ConsumerStatefulWidget {
  const DiscoveryOverviewContent({
    super.key,
    required this.mobile,
    required this.previewSize,
  });

  final bool mobile;
  final int previewSize;

  @override
  ConsumerState<DiscoveryOverviewContent> createState() =>
      _DiscoveryOverviewContentState();
}

class _DiscoveryOverviewContentState
    extends ConsumerState<DiscoveryOverviewContent> {
  String? _refreshError;

  String get _keyPrefix => widget.mobile ? 'mobile' : 'desktop';
  String get _fallbackPath =>
      widget.mobile ? mobileOverviewPath : desktopDiscoverPath;

  Future<void> _handleRefresh() async {
    final previewSize = widget.previewSize;
    final followScope = MovieSummaryScope.subscribedActorsLatest(
      pageSize: previewSize,
    );
    final fallbackError = AppLocalizations.of(context).sharedRefreshFailed;
    String? errorMessage;
    try {
      final errors = await Future.wait<String?>([
        ref.read(movieSummaryProvider(followScope).notifier).refresh(),
        ref.read(hotActressReleaseFeedProvider(previewSize).notifier).refresh(),
        ref
            .read(dailyRecommendationFeedProvider(previewSize).notifier)
            .refresh(),
        ref
            .read(momentRecommendationFeedProvider(previewSize).notifier)
            .refresh(),
        ref.read(tasteProfileProvider.notifier).refresh(),
      ]);
      for (final error in errors) {
        errorMessage ??= error;
      }
    } catch (_) {
      errorMessage = fallbackError;
    }
    if (mounted) {
      setState(() => _refreshError = errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = widget.mobile;
    final previewSize = widget.previewSize;
    final l10n = AppLocalizations.of(context);
    final followScope = MovieSummaryScope.subscribedActorsLatest(
      pageSize: previewSize,
    );

    final follow = ref.watch(movieSummaryProvider(followScope));
    final hot = ref.watch(hotActressReleaseFeedProvider(previewSize));
    final daily = ref.watch(dailyRecommendationFeedProvider(previewSize));
    final moment = ref.watch(momentRecommendationFeedProvider(previewSize));
    final followPaged = follow.value?.paged;
    final hotPaged = hot.value;
    final dailyPaged = daily.value;
    final momentPaged = moment.value;
    final hoverActions = mobile ? null : movieCardHoverFeatureActions(context);
    final actionSize = mobile
        ? AppTextButtonSize.xSmall
        : AppTextButtonSize.small;
    final sectionGap = mobile ? context.appSpacing.lg : context.appSpacing.xl;
    final hotLabels = <String, String>{
      for (final item in hotPaged?.items ?? const <HotActressReleaseMovieDto>[])
        if (item.hotActressName.trim().isNotEmpty)
          item.movie.movieNumber: l10n.discoveryHotActressBadge(
            item.hotActressName.trim(),
          ),
    };

    final content = Column(
      key: mobile ? null : const Key('desktop-discover-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mobile) SizedBox(height: context.appSpacing.sm),
        if (_refreshError case final message?) ...[
          AppInlineErrorBanner(
            key: Key('$_keyPrefix-discover-refresh-error'),
            message: message,
            retryKey: Key('$_keyPrefix-discover-refresh-retry'),
            onRetry: _handleRefresh,
          ),
          SizedBox(height: sectionGap),
        ],
        TasteProfileSection(onTagTap: _openTag, onActorTap: _openActor),
        SizedBox(height: sectionGap),
        _buildMovieRailSection(
          context,
          title: l10n.discoveryActressReleaseTitle,
          actionKey: Key('$_keyPrefix-discover-load-more-follow'),
          actionSize: actionSize,
          onMore: () =>
              context.push(mobile ? mobileFollowPath : desktopFollowPath),
          total: followPaged?.total ?? 0,
          isLoading: follow.isLoading && follow.value == null,
          items:
              followPaged?.items.take(previewSize).toList(growable: false) ??
              const <MovieListItemDto>[],
          errorMessage: follow.hasError && follow.value == null
              ? l10n.discoveryActressReleaseLoadFailed
              : null,
          emptyMessage: l10n.discoveryActressReleaseEmpty,
          retryKey: Key('$_keyPrefix-discover-retry-follow'),
          onRetry: () =>
              ref.read(movieSummaryProvider(followScope).notifier).reload(),
          onMovieSubscriptionTap: (movie) =>
              _toggleFollowSubscription(followScope, movie.movieNumber),
          isMovieSubscriptionUpdating: (movie) =>
              follow.value?.isSubscriptionUpdating(movie.movieNumber) ?? false,
          hoverActions: hoverActions,
        ),
        SizedBox(height: sectionGap),
        _buildMovieRailSection(
          context,
          title: l10n.discoveryHotNewTitle,
          actionKey: Key('$_keyPrefix-discover-load-more-hot-actress'),
          actionSize: actionSize,
          onMore: () => context.push(
            mobile
                ? mobileHotActressReleasesPath
                : desktopHotActressReleasesPath,
          ),
          total: hotPaged?.total ?? 0,
          isLoading: hot.isLoading && hot.value == null,
          items:
              hotPaged?.items
                  .take(previewSize)
                  .map((item) => item.movie)
                  .toList(growable: false) ??
              const <MovieListItemDto>[],
          errorMessage: hot.hasError && hot.value == null
              ? l10n.errorHotNewMovieLoadFailed
              : null,
          emptyMessage: l10n.discoveryHotNewEmpty,
          retryKey: Key('$_keyPrefix-discover-retry-hot-actress'),
          onRetry: () => ref
              .read(hotActressReleaseFeedProvider(previewSize).notifier)
              .reload(),
          secondaryLabelForMovie: hotLabels.isEmpty
              ? null
              : (movie) => hotLabels[movie.movieNumber],
          useDefaultSubscriptionActions: true,
          hoverActions: hoverActions,
        ),
        SizedBox(height: sectionGap),
        _buildMovieRailSection(
          context,
          title: l10n.discoveryDailyTitle,
          actionKey: Key('$_keyPrefix-discover-load-more-daily'),
          actionSize: actionSize,
          onMore: () => context.push(
            mobile ? mobileDiscoverMoviesPath : desktopDiscoverMoviesPath,
          ),
          total: dailyPaged?.total ?? 0,
          isLoading: daily.isLoading && daily.value == null,
          items:
              dailyPaged?.items
                  .take(previewSize)
                  .map((item) => item.movie)
                  .toList(growable: false) ??
              const <MovieListItemDto>[],
          errorMessage: daily.hasError && daily.value == null
              ? l10n.discoveryDailyLoadFailed
              : null,
          emptyMessage: l10n.discoveryDailyEmpty,
          retryKey: Key('$_keyPrefix-discover-retry-daily'),
          onRetry: () => ref
              .read(dailyRecommendationFeedProvider(previewSize).notifier)
              .reload(),
          hoverActions: hoverActions,
        ),
        SizedBox(height: sectionGap),
        _buildMomentSection(
          context,
          actionSize: actionSize,
          total: momentPaged?.total ?? 0,
          isLoading: moment.isLoading && moment.value == null,
          items: momentPaged?.items ?? const <MomentRecommendationDto>[],
          errorMessage: moment.hasError && moment.value == null
              ? l10n.errorRecommendedMomentLoadFailed
              : null,
        ),
        if (mobile) SizedBox(height: context.appSpacing.lg),
      ],
    );

    if (mobile) {
      return AppAdaptiveRefreshScrollView(
        key: const Key('mobile-overview-discover-tab'),
        onRefresh: _handleRefresh,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[SliverToBoxAdapter(child: content)],
      );
    }

    return AppPageRefreshScope(
      onRefresh: _handleRefresh,
      child: SingleChildScrollView(child: content),
    );
  }

  Widget _buildMovieRailSection(
    BuildContext context, {
    required String title,
    required Key actionKey,
    required AppTextButtonSize actionSize,
    required VoidCallback onMore,
    required int total,
    required bool isLoading,
    required List<MovieListItemDto> items,
    required String? errorMessage,
    required String emptyMessage,
    required Key retryKey,
    required Future<void> Function() onRetry,
    String? Function(MovieListItemDto movie)? secondaryLabelForMovie,
    bool useDefaultSubscriptionActions = false,
    ValueChanged<MovieListItemDto>? onMovieSubscriptionTap,
    bool Function(MovieListItemDto movie)? isMovieSubscriptionUpdating,
    MovieCardHoverFeatureActions? hoverActions,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: title,
          trailingText: l10n.sharedMovieCount(total),
          actionKey: actionKey,
          actionLabel: l10n.sharedMore,
          actionSize: actionSize,
          onActionTap: onMore,
        ),
        SizedBox(height: context.appSpacing.md),
        if (errorMessage != null)
          DiscoveryRetryEmptyState(
            message: errorMessage,
            onRetry: onRetry,
            retryKey: retryKey,
          )
        else
          AppSkeletonizer(
            enabled: isLoading,
            child: MovieSummaryRail(
              items: isLoading
                  ? movieListItemPlaceholders(count: widget.previewSize)
                  : items,
              emptyMessage: emptyMessage,
              secondaryLabelForMovie: secondaryLabelForMovie,
              useDefaultSubscriptionActions: useDefaultSubscriptionActions,
              onMovieTap: (movie) => _openMovieDetail(movie.movieNumber),
              onMovieMenuRequest: (movie, globalPosition) =>
                  requestMovieCollectionMenu(
                    context,
                    movie.movieNumber,
                    globalPosition,
                    isSubscribed: movie.isSubscribed,
                  ),
              onMovieSubscriptionTap: onMovieSubscriptionTap,
              isMovieSubscriptionUpdating: isMovieSubscriptionUpdating,
              onMovieToggleCollectionType: hoverActions?.toggleCollectionType,
              onMovieBlacklist: hoverActions?.blacklist,
            ),
          ),
      ],
    );
  }

  Widget _buildMomentSection(
    BuildContext context, {
    required AppTextButtonSize actionSize,
    required int total,
    required bool isLoading,
    required List<MomentRecommendationDto> items,
    required String? errorMessage,
  }) {
    final l10n = AppLocalizations.of(context);
    final previewSize = widget.previewSize;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.discoveryMomentTitle,
          trailingText: l10n.sharedMomentCount(total),
          actionKey: Key('$_keyPrefix-discover-load-more-moments'),
          actionLabel: l10n.sharedMore,
          actionSize: actionSize,
          onActionTap: () => context.push(
            widget.mobile
                ? mobileDiscoverMomentsPath
                : desktopDiscoverMomentsPath,
          ),
        ),
        SizedBox(height: context.appSpacing.md),
        if (isLoading)
          AppSkeletonizer(
            enabled: true,
            child: MomentRail(
              items: momentListPlaceholders(count: previewSize),
              onItemTap: (_) {},
            ),
          )
        else if (errorMessage != null)
          DiscoveryRetryEmptyState(
            message: errorMessage,
            onRetry: () => ref
                .read(momentRecommendationFeedProvider(previewSize).notifier)
                .reload(),
            retryKey: Key('$_keyPrefix-discover-retry-moments'),
          )
        else if (items.isEmpty)
          AppEmptyState(message: l10n.discoveryMomentEmpty)
        else
          MomentRail(
            items: items
                .take(previewSize)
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
              addMomentItemToCollection(
                context,
                item: item,
                isRecommendation: true,
              ),
            ),
          ),
      ],
    );
  }

  void _openTag(int tagId) {
    final route = widget.mobile
        ? MobileRoutes.tagMovies(tagId: tagId)
        : DesktopRoutes.tagMovies(tagId: tagId);
    route.push(context);
  }

  void _openActor(int actorId) {
    final route = widget.mobile
        ? MobileRoutes.actorDetail(actorId: actorId)
        : DesktopRoutes.actorDetail(
            actorId: actorId,
            fallbackPath: desktopDiscoverPath,
          );
    route.push(context);
  }

  void _openMovieDetail(String movieNumber) {
    final route = widget.mobile
        ? MobileRoutes.movieDetail(movieNumber: movieNumber)
        : DesktopRoutes.movieDetail(
            movieNumber: movieNumber,
            fallbackPath: desktopDiscoverPath,
          );
    route.push(context);
  }

  Future<void> _toggleFollowSubscription(
    MovieSummaryScope scope,
    String movieNumber,
  ) async {
    final result = await ref
        .read(movieSummaryProvider(scope).notifier)
        .toggleSubscription(movieNumber);
    if (!mounted) return;
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  Future<void> _openMomentPreview(MomentListItem item) {
    return showMomentPreviewFlow(
      context: context,
      item: item,
      fallbackPath: _fallbackPath,
      drawerKey: widget.mobile
          ? const Key('mobile-discover-moment-preview-bottom-sheet')
          : null,
      isRecommendation: true,
    );
  }
}
