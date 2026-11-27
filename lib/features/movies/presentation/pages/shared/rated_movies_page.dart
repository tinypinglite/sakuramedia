import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/rated_movies_header.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';

/// 「我的评分」页：桌面/移动共用同一 scope 与排序控件，默认按总分倒序。
class RatedMoviesPage extends StatelessWidget {
  const RatedMoviesPage({super.key, required this.mobile});

  final bool mobile;

  static const _scope = MovieSummaryScope.ratedList;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: _scope,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      contentKey: mobile
          ? const Key('mobile-rated-movies-page')
          : const Key('desktop-rated-movies-page'),
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:rated:list')
          : const PageStorageKey<String>('desktop:rated:list'),
      sectionSpacing: mobile ? context.appSpacing.md : context.appSpacing.lg,
      registerPageRefresh: !mobile,
      enableRefresh: mobile,
      emptyMessage: l10n.moviePageEmptyNotRated,
      headerBuilder: (context, args) =>
          RatedMoviesHeader(args: args, isMobile: mobile),
      trailingLabelForMovie: (movie) =>
          ratedTotalLabel(movie, l10n: AppLocalizations.of(context)),
      onMovieTap: (context, movieNumber) =>
          (mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopRatingsPath,
                    ))
              .push(context),
    );
  }
}
