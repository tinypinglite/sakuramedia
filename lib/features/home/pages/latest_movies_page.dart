import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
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
    return _OverviewMovieListPage(
      mobile: mobile,
      scope: mobile ? _mobileScope : _desktopScope,
      scrollStorageKey: const PageStorageKey<String>('mobile:latest:list'),
      emptyMessage: l10n.overviewNoLatestMovies,
      desktopFallbackPath: desktopLatestMoviesPath,
    );
  }
}

/// 「最近订阅」全量列表页：概览页分区的「更多」落点，按订阅时间倒序分页加载。
class RecentlySubscribedMoviesPage extends StatelessWidget {
  const RecentlySubscribedMoviesPage({super.key, required this.mobile});

  final bool mobile;

  static const _scope = MovieSummaryScope.recentlySubscribed();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _OverviewMovieListPage(
      mobile: mobile,
      scope: _scope,
      scrollStorageKey: const PageStorageKey<String>(
        'mobile:recently-subscribed:list',
      ),
      emptyMessage: l10n.overviewNoSubscribedMovies,
      desktopFallbackPath: desktopRecentlySubscribedMoviesPath,
    );
  }
}

class _OverviewMovieListPage extends ConsumerWidget {
  const _OverviewMovieListPage({
    required this.mobile,
    required this.scope,
    required this.scrollStorageKey,
    required this.emptyMessage,
    required this.desktopFallbackPath,
  });

  final bool mobile;
  final MovieSummaryScope scope;
  final PageStorageKey<String> scrollStorageKey;
  final String emptyMessage;
  final String desktopFallbackPath;

  Future<void> _refresh(
    BuildContext context,
    WidgetRef ref,
    String failedMsg,
  ) async {
    final error = await ref
        .read(movieSummaryProvider(scope).notifier)
        .refresh();
    if (error != null && context.mounted) {
      showToast(failedMsg, tone: AppToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: scope,
      mobile: mobile,
      scrollStorageKey: mobile ? scrollStorageKey : null,
      emptyMessage: emptyMessage,
      onRefresh: mobile
          ? () => _refresh(context, ref, l10n.overviewRefreshFailed)
          : null,
      onMovieTap: (context, movieNumber) => context.push(
        AppPaths.movieDetail(movieNumber, mobile: mobile),
        extra: mobile ? null : desktopFallbackPath,
      ),
    );
  }
}
