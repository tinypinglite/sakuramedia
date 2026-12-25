import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/discovery_recommendation_feeds_provider.dart';
import 'package:sakuramedia/features/home/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/home/widgets/discovery_roam_tab.dart';
import 'package:sakuramedia/features/home/widgets/home_top_tab_scaffold.dart';
import 'package:sakuramedia/features/home/widgets/taste_profile_section.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/features/moments/widgets/moment_placeholders.dart';
import 'package:sakuramedia/features/moments/widgets/moment_preview_flow.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/pages/rankings_page.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

enum _DiscoveryMomentAction { play, openMovie, addToCollection }

/// 发现中心双端统一入口：精选 | 漫游 | 榜单 三标签页。
class DiscoveryHubPage extends StatefulWidget {
  const DiscoveryHubPage({super.key, required this.mobile});

  final bool mobile;

  @override
  State<DiscoveryHubPage> createState() => _DiscoveryHubPageState();
}

class _DiscoveryHubPageState extends State<DiscoveryHubPage>
    with SingleTickerProviderStateMixin {
  static const int _tabCount = 3;

  late final TabController _tabController = TabController(
    length: _tabCount,
    vsync: this,
  )..addListener(_onTabChange);
  int _selectedTabIndex = 0;

  void _onTabChange() {
    if (_tabController.index != _selectedTabIndex && mounted) {
      setState(() => _selectedTabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mobile = widget.mobile;
    return HomeTopTabScaffold(
      mobile: mobile,
      controller: _tabController,
      selectedIndex: _selectedTabIndex,
      tabs: <Widget>[
        Tab(text: l10n.discoveryTabFeatured),
        Tab(text: l10n.discoveryTabRoam),
        Tab(text: l10n.discoveryTabRankings),
      ],
      children: <Widget>[
        DiscoveryOverviewContent(mobile: mobile, previewSize: mobile ? 10 : 12),
        DiscoveryRoamTab(mobile: mobile),
        RankingsPage(mobile: mobile, embedded: true),
      ],
    );
  }
}

/// 发现「精选」Tab 共享内容：桌面与移动仅在壳层滚动和路由上不同。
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

  String get _fallbackPath =>
      widget.mobile ? mobileDiscoverPath : desktopDiscoverPath;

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
    final enableFeatureActions = !mobile;
    final sectionGap = mobile ? context.appSpacing.lg : context.appSpacing.xl;
    final hotLabels = <String, String>{
      for (final item in hotPaged?.items ?? const <HotActressReleaseMovieDto>[])
        if (item.hotActressName.trim().isNotEmpty)
          item.movie.movieNumber: l10n.discoveryHotActressBadge(
            item.hotActressName.trim(),
          ),
    };

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mobile) SizedBox(height: context.appSpacing.sm),
        if (_refreshError case final message?) ...[
          AppInlineErrorBanner(message: message, onRetry: _handleRefresh),
          SizedBox(height: sectionGap),
        ],
        _buildMovieRailSection(
          context,
          title: l10n.discoveryDailyTitle,
          sectionId: 'daily',
          morePath: mobile
              ? mobileDiscoverMoviesPath
              : desktopDiscoverMoviesPath,
          total: dailyPaged?.total ?? 0,
          isLoading: daily.isLoading && daily.value == null,
          items:
              dailyPaged?.items
                  .take(previewSize)
                  .map((item) => item.movie)
                  .toList() ??
              const <MovieListItemDto>[],
          errorMessage: daily.hasError && daily.value == null
              ? l10n.discoveryDailyLoadFailed
              : null,
          emptyMessage: l10n.discoveryDailyEmpty,
          onRetry: () => ref
              .read(dailyRecommendationFeedProvider(previewSize).notifier)
              .reload(),
          enableFeatureActions: enableFeatureActions,
        ),
        SizedBox(height: sectionGap),
        _buildMovieRailSection(
          context,
          title: l10n.discoveryActressReleaseTitle,
          sectionId: 'follow',
          morePath: mobile ? mobileFollowPath : desktopFollowPath,
          total: followPaged?.total ?? 0,
          isLoading: follow.isLoading && follow.value == null,
          items:
              followPaged?.items.take(previewSize).toList() ??
              const <MovieListItemDto>[],
          errorMessage: follow.hasError && follow.value == null
              ? l10n.discoveryActressReleaseLoadFailed
              : null,
          emptyMessage: l10n.discoveryActressReleaseEmpty,
          onRetry: () =>
              ref.read(movieSummaryProvider(followScope).notifier).reload(),
          onMovieSubscriptionTap: (movie) =>
              _toggleFollowSubscription(followScope, movie.movieNumber),
          isMovieSubscriptionUpdating: (movie) =>
              follow.value?.isSubscriptionUpdating(movie.movieNumber) ?? false,
          enableFeatureActions: enableFeatureActions,
        ),
        SizedBox(height: sectionGap),
        _buildMovieRailSection(
          context,
          title: l10n.discoveryHotNewTitle,
          sectionId: 'hot-actress',
          morePath: mobile
              ? mobileHotActressReleasesPath
              : desktopHotActressReleasesPath,
          total: hotPaged?.total ?? 0,
          isLoading: hot.isLoading && hot.value == null,
          items:
              hotPaged?.items
                  .take(previewSize)
                  .map((item) => item.movie)
                  .toList() ??
              const <MovieListItemDto>[],
          errorMessage: hot.hasError && hot.value == null
              ? l10n.errorHotNewMovieLoadFailed
              : null,
          emptyMessage: l10n.discoveryHotNewEmpty,
          onRetry: () => ref
              .read(hotActressReleaseFeedProvider(previewSize).notifier)
              .reload(),
          secondaryLabelForMovie: hotLabels.isEmpty
              ? null
              : (movie) => hotLabels[movie.movieNumber],
          useDefaultSubscriptionActions: true,
          enableFeatureActions: enableFeatureActions,
        ),
        SizedBox(height: sectionGap),
        _buildMomentSection(
          context,
          total: momentPaged?.total ?? 0,
          isLoading: moment.isLoading && moment.value == null,
          items: momentPaged?.items ?? const <MomentRecommendationDto>[],
          errorMessage: moment.hasError && moment.value == null
              ? l10n.errorRecommendedMomentLoadFailed
              : null,
        ),
        SizedBox(height: sectionGap),
        TasteProfileSection(onTagTap: _openTag, onActorTap: _openActor),
        if (mobile) SizedBox(height: context.appSpacing.lg),
      ],
    );

    if (mobile) {
      return AppAdaptiveRefreshScrollView(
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

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required String trailingText,
    required String sectionId,
    required String morePath,
    required Widget child,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: title,
          trailingText: trailingText,
          actionLabel: l10n.sharedMore,
          actionSize: widget.mobile
              ? AppTextButtonSize.xSmall
              : AppTextButtonSize.small,
          onActionTap: () => context.push(morePath),
        ),
        SizedBox(height: context.appSpacing.md),
        child,
      ],
    );
  }

  Widget _buildMovieRailSection(
    BuildContext context, {
    required String title,
    required String sectionId,
    required String morePath,
    required int total,
    required bool isLoading,
    required List<MovieListItemDto> items,
    required String? errorMessage,
    required String emptyMessage,
    required Future<void> Function() onRetry,
    String? Function(MovieListItemDto movie)? secondaryLabelForMovie,
    bool useDefaultSubscriptionActions = false,
    ValueChanged<MovieListItemDto>? onMovieSubscriptionTap,
    bool Function(MovieListItemDto movie)? isMovieSubscriptionUpdating,
    required bool enableFeatureActions,
  }) {
    return _buildSection(
      context,
      title: title,
      trailingText: AppLocalizations.of(context).sharedMovieCount(total),
      sectionId: sectionId,
      morePath: morePath,
      child: errorMessage != null
          ? AppErrorState(
              title: AppLocalizations.of(context).baseActionFailed,
              message: errorMessage,
              onRetry: onRetry,
              variant: AppStatePanelVariant.section,
            )
          : AppSkeletonizer(
              enabled: isLoading,
              child: MovieSummaryRail(
                items: isLoading
                    ? movieListItemPlaceholders(count: widget.previewSize)
                    : items,
                emptyMessage: emptyMessage,
                secondaryLabelForMovie: secondaryLabelForMovie,
                actions: MovieSummaryActions(
                  useDefaultSubscription: useDefaultSubscriptionActions,
                  enableFeatureActions: enableFeatureActions,
                  onTap: (movie) => _openMovieDetail(movie.movieNumber),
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
                        mobile: widget.mobile,
                      ),
                  onSubscriptionTap: onMovieSubscriptionTap,
                  isSubscriptionUpdating: isMovieSubscriptionUpdating,
                ),
              ),
            ),
    );
  }

  Widget _buildMomentSection(
    BuildContext context, {
    required int total,
    required bool isLoading,
    required List<MomentRecommendationDto> items,
    required String? errorMessage,
  }) {
    final l10n = AppLocalizations.of(context);
    final previewSize = widget.previewSize;
    final Widget body;
    if (isLoading) {
      body = AppSkeletonizer(
        enabled: true,
        child: MomentRail(
          items: momentListPlaceholders(count: previewSize),
          onItemTap: (_) {},
        ),
      );
    } else if (errorMessage != null) {
      body = AppErrorState(
        title: l10n.baseActionFailed,
        message: errorMessage,
        onRetry: () => ref
            .read(momentRecommendationFeedProvider(previewSize).notifier)
            .reload(),
        variant: AppStatePanelVariant.section,
      );
    } else if (items.isEmpty) {
      body = AppEmptyState(message: l10n.discoveryMomentEmpty);
    } else {
      body = MomentRail(
        items: items
            .take(previewSize)
            .map((item) => item.toMomentListItem())
            .toList(),
        onItemTap: _openMomentPreview,
        onItemPlay: widget.mobile
            ? null
            : (item) => playMomentItem(
                context: context,
                item: item,
                fallbackPath: _fallbackPath,
              ),
        onItemOpenMovie: widget.mobile
            ? null
            : (item) => openMomentSourceMovie(
                context: context,
                item: item,
                fallbackPath: _fallbackPath,
              ),
        onItemAddToCollection: widget.mobile
            ? null
            : (item) => addMomentItemToCollection(
                context,
                item: item,
                isRecommendation: true,
              ),
        onItemLongPress: widget.mobile ? _openMobileMomentActions : null,
      );
    }
    return _buildSection(
      context,
      title: l10n.discoveryMomentTitle,
      trailingText: l10n.sharedMomentCount(total),
      sectionId: 'moments',
      morePath: widget.mobile
          ? mobileDiscoverMomentsPath
          : desktopDiscoverMomentsPath,
      child: body,
    );
  }

  void _openTag(int tagId) {
    context.push(
      AppPaths.tagMovies(tagId, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopDiscoverPath,
    );
  }

  void _openActor(int actorId) {
    context.push(
      AppPaths.actorDetail(actorId, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopDiscoverPath,
    );
  }

  void _openMovieDetail(String movieNumber) {
    context.push(
      AppPaths.movieDetail(movieNumber, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopDiscoverPath,
    );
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
      isRecommendation: true,
    );
  }

  Future<void> _openMobileMomentActions(MomentListItem item) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_DiscoveryMomentAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      title: item.localizedDisplayLabel(l10n),
      items: <AppMenuItem<_DiscoveryMomentAction>>[
        if (item.mediaId > 0)
          AppMenuItem(
            value: _DiscoveryMomentAction.play,
            label: l10n.widgetMomentActionPlay,
            icon: Icons.play_arrow_rounded,
          ),
        if (item.hasSourceMovie)
          AppMenuItem(
            value: _DiscoveryMomentAction.openMovie,
            label: l10n.momentSourceMovie,
            icon: Icons.movie_outlined,
          ),
        AppMenuItem(
          value: _DiscoveryMomentAction.addToCollection,
          label: l10n.widgetMomentActionAddToCollection,
          icon: Icons.playlist_add_rounded,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _DiscoveryMomentAction.play:
        await playMomentItem(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _DiscoveryMomentAction.openMovie:
        openMomentSourceMovie(
          context: context,
          item: item,
          fallbackPath: _fallbackPath,
        );
      case _DiscoveryMomentAction.addToCollection:
        await addMomentItemToCollection(
          context,
          item: item,
          isRecommendation: true,
        );
      case null:
        break;
    }
  }
}
