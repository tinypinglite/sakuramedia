import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/home/widgets/onboarding_quickstart_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_movie_rails.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/recent_views_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

/// 桌面端「我的首页」：纯个人观影入口（快捷入口 + 继续观看 / 最近添加 / 最近订阅 / 最近浏览）。
class DesktopOverviewPage extends ConsumerStatefulWidget {
  const DesktopOverviewPage({super.key});

  @override
  ConsumerState<DesktopOverviewPage> createState() =>
      _DesktopOverviewPageState();
}

class _DesktopOverviewPageState extends ConsumerState<DesktopOverviewPage> {
  bool _refreshFailed = false;

  Future<void> _refreshOverview() async {
    final failed = await refreshOverviewPersonalHome(ref, mobile: false);
    if (mounted && _refreshFailed != failed) {
      setState(() => _refreshFailed = failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final recentPlaylist = ref
        .watch(overviewRecentlyPlayedPlaylistProvider)
        .value;
    final isQuickstartDismissed = ref.watch(
      onboardingQuickstartDismissedProvider,
    );
    final isLatestEmpty = ref.watch(
      movieSummaryProvider(overviewLatestScope(false)).select(
        (async) => async.hasValue && async.value!.paged.total == 0,
      ),
    );
    final isSubscribedEmpty = ref.watch(
      movieSummaryProvider(overviewRecentlySubscribedScope).select(
        (async) => async.hasValue && async.value!.paged.total == 0,
      ),
    );
    final showQuickstart =
        !isQuickstartDismissed && isLatestEmpty && isSubscribedEmpty;

    return AppPageRefreshScope(
      onRefresh: _refreshOverview,
      child: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: <Widget>[
                AppPillButton(
                  label: l10n.overviewQuickFavorites,
                  leading: const Icon(Icons.favorite_border_rounded),
                  size: AppPillSize.prominent,
                  emphasis: AppPillEmphasis.medium,
                  onTap: () => context.push(
                    desktopFavoritesPath,
                    extra: desktopOverviewPath,
                  ),
                ),
                AppPillButton(
                  label: l10n.overviewQuickRecentlyPlayed,
                  leading: const Icon(Icons.play_circle_outline_rounded),
                  size: AppPillSize.prominent,
                  emphasis: AppPillEmphasis.medium,
                  onTap: () => context.push(
                    desktopRecentlyPlayedPath,
                    extra: desktopOverviewPath,
                  ),
                ),
                AppPillButton(
                  label: l10n.overviewQuickMyRatings,
                  leading: const Icon(Icons.star_outline_rounded),
                  size: AppPillSize.prominent,
                  emphasis: AppPillEmphasis.medium,
                  onTap: () => context.push(
                    desktopRatingsPath,
                    extra: desktopOverviewPath,
                  ),
                ),
              ],
            ),
          ),
          if (_refreshFailed)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: spacing.md),
                child: AppInlineErrorBanner(
                  message: l10n.overviewRefreshFailed,
                  onRetry: _refreshOverview,
                ),
              ),
            ),
          if (showQuickstart)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: spacing.md),
                child: const OnboardingQuickstartCard(mobile: false),
              ),
            ),
          SliverToBoxAdapter(
            child: OverviewPersonalMovieRails(
              mobile: false,
              continuePlaylistId: recentPlaylist?.id,
            ),
          ),
          SliverToBoxAdapter(
            child: RecentViewsSection(
              spacingBefore: spacing.xl,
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
}
