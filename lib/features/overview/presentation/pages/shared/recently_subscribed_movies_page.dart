import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

/// 「最近订阅」全量列表页：概览页分区的「更多」落点，按订阅时间倒序分页加载。
class RecentlySubscribedMoviesPage extends StatelessWidget {
  const RecentlySubscribedMoviesPage({super.key, required this.mobile});

  final bool mobile;

  // 双端共用默认 pageSize，与概览「最近订阅」分区共享同一 provider 实例。
  static const _scope = MovieSummaryScope.recentlySubscribed();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: _scope,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      contentKey: mobile
          ? const Key('mobile-recently-subscribed-movies-page')
          : const Key('desktop-recently-subscribed-movies-page'),
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:recently-subscribed:list')
          : null,
      sectionSpacing: mobile ? context.appSpacing.md : context.appSpacing.lg,
      registerPageRefresh: !mobile,
      enableRefresh: mobile,
      useMobileSelectionLayout: mobile,
      showHeader: false,
      emptyMessage: l10n.overviewNoSubscribedMovies,
      onRefreshFailure: mobile
          ? (_) =>
                showToast(l10n.overviewRefreshFailed, tone: AppToastTone.error)
          : null,
      onMovieTap: (context, movieNumber) =>
          (mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopRecentlySubscribedMoviesPath,
                    ))
              .push(context),
    );
  }
}
