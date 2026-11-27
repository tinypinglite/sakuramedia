import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

/// 「最近添加」全量列表页：概览页分区的「更多」落点，按最新入库分页加载。
class LatestMoviesPage extends StatelessWidget {
  const LatestMoviesPage({super.key, required this.mobile});

  final bool mobile;

  static const _desktopScope = MovieSummaryScope.latest();
  static const _mobileScope = MovieSummaryScope.latest(pageSize: 18);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: mobile ? _mobileScope : _desktopScope,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      contentKey: mobile
          ? const Key('mobile-latest-movies-page')
          : const Key('desktop-latest-movies-page'),
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:latest:list')
          : null,
      sectionSpacing: mobile ? context.appSpacing.md : context.appSpacing.lg,
      registerPageRefresh: !mobile,
      enableRefresh: mobile,
      useMobileSelectionLayout: mobile,
      showHeader: false,
      emptyMessage: l10n.overviewNoLatestMovies,
      onRefreshFailure: mobile
          ? (_) =>
                showToast(l10n.overviewRefreshFailed, tone: AppToastTone.error)
          : null,
      onMovieTap: (context, movieNumber) =>
          (mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopLatestMoviesPath,
                    ))
              .push(context),
    );
  }
}
