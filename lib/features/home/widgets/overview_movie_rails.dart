import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';

const int _overviewPreviewCount = 12;

MovieSummaryScope _latestScope(bool mobile) =>
    MovieSummaryScope.latest(pageSize: mobile ? 12 : 24);

const _recentlySubscribedScope = MovieSummaryScope.recentlySubscribed();

MovieSummaryScope _continueScope(int playlistId, bool mobile) =>
    MovieSummaryScope.playlist(
      playlistId: playlistId,
      pageSize: mobile ? 12 : 24,
      initialMovieFilter: const MovieFilterState(
        watchStatus: MovieWatchStatusFilter.watching,
      ),
    );

/// 并发刷新概览页 / 移动「我的」Tab 的三个横向影片分区，返回各分区错误信息。
Future<List<String?>> refreshOverviewPersonalMovieRails(
  WidgetRef ref, {
  required bool mobile,
  required int? continuePlaylistId,
}) {
  return Future.wait<String?>([
    ref.read(movieSummaryProvider(_latestScope(mobile)).notifier).refresh(),
    ref.read(movieSummaryProvider(_recentlySubscribedScope).notifier).refresh(),
    if (continuePlaylistId != null)
      ref
          .read(
            movieSummaryProvider(
              _continueScope(continuePlaylistId, mobile),
            ).notifier,
          )
          .refresh(),
  ]);
}

/// 概览页与移动「我的」Tab 共用的三个横向影片预览分区：最近添加 / 继续观看 / 最近订阅。
class OverviewPersonalMovieRails extends ConsumerWidget {
  const OverviewPersonalMovieRails({
    super.key,
    required this.mobile,
    required this.continuePlaylistId,
  });

  final bool mobile;
  final int? continuePlaylistId;

  Future<void> _toggleSubscription(
    BuildContext context,
    WidgetRef ref,
    MovieSummaryScope scope,
    String movieNumber,
  ) async {
    final result = await ref
        .read(movieSummaryProvider(scope).notifier)
        .toggleSubscription(movieNumber);
    if (!context.mounted) return;
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }

  Widget _buildRailSection(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    String? trailingText,
    required VoidCallback onMore,
    required MovieSummaryScope scope,
    required AsyncValue<MovieSummaryState> async,
    required String emptyMessage,
    String? errorMessageOverride,
    VoidCallback? onErrorRetry,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final summary = async.value;
    final isLoading = async.isLoading && summary == null;
    final errorMessage = async.hasError && summary == null
        ? (errorMessageOverride ?? scope.errorText(l10n))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: title,
          trailingText: trailingText,
          actionLabel: l10n.overviewMore,
          actionSize: mobile
              ? AppTextButtonSize.xSmall
              : AppTextButtonSize.small,
          onActionTap: onMore,
        ),
        SizedBox(height: mobile ? spacing.xs : spacing.md),
        AppSkeletonizer(
          enabled: isLoading,
          child: MovieSummaryRail(
            items: isLoading
                ? movieListItemPlaceholders(count: _overviewPreviewCount)
                : summary?.paged.items.take(_overviewPreviewCount).toList() ??
                      const <MovieListItemDto>[],
            errorMessage: errorMessage,
            onErrorRetry: onErrorRetry,
            emptyMessage: emptyMessage,
            actions: MovieSummaryActions(
              onTap: (movie) => context.push(
                AppPaths.movieDetail(movie.movieNumber, mobile: mobile),
                extra: mobile ? null : desktopOverviewPath,
              ),
              onMenuRequest: mobile
                  ? null
                  : (movie, globalPosition) => requestMovieCollectionMenu(
                      context,
                      movie.movieNumber,
                      globalPosition,
                      isSubscribed: movie.isSubscribed,
                    ),
              onSubscriptionTap: mobile
                  ? null
                  : (movie) => _toggleSubscription(
                      context,
                      ref,
                      scope,
                      movie.movieNumber,
                    ),
              isSubscriptionUpdating: mobile
                  ? null
                  : (movie) =>
                        summary?.isSubscriptionUpdating(movie.movieNumber) ??
                        false,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final sectionGap = mobile ? spacing.sm : spacing.xl;
    final latestScope = _latestScope(mobile);
    final latestAsync = ref.watch(movieSummaryProvider(latestScope));
    final recentlySubscribedAsync = ref.watch(
      movieSummaryProvider(_recentlySubscribedScope),
    );
    final continueId = continuePlaylistId;
    final continueScope = continueId == null
        ? null
        : _continueScope(continueId, mobile);
    final continueAsync = continueScope == null
        ? null
        : ref.watch(movieSummaryProvider(continueScope));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!mobile) SizedBox(height: sectionGap),
        _buildRailSection(
          context,
          ref,
          title: l10n.overviewRecentlyAdded,
          scope: latestScope,
          async: latestAsync,
          emptyMessage: l10n.overviewNoLatestMovies,
          errorMessageOverride: mobile
              ? l10n.overviewLatestMoviesLoadFailed
              : null,
          onErrorRetry: mobile
              ? () => ref
                    .read(movieSummaryProvider(latestScope).notifier)
                    .reload()
              : null,
          onMore: () => context.push(AppPaths.latestMovies(mobile: mobile)),
        ),
        if (continueId != null &&
            continueScope != null &&
            continueAsync != null) ...[
          SizedBox(height: sectionGap),
          _buildRailSection(
            context,
            ref,
            title: l10n.overviewContinueWatching,
            trailingText: mobile || continueAsync.value == null
                ? null
                : l10n.overviewMovieCount(
                    formatAppCount(continueAsync.value!.paged.total),
                  ),
            scope: continueScope,
            async: continueAsync,
            emptyMessage: l10n.overviewContinueWatchingEmpty,
            onMore: () => context.push(
              mobile
                  ? mobileRecentlyPlayedPath
                  : AppPaths.playlistDetail(continueId),
              extra: mobile ? null : desktopOverviewPath,
            ),
          ),
        ],
        SizedBox(height: sectionGap),
        _buildRailSection(
          context,
          ref,
          title: l10n.overviewRecentlySubscribed,
          scope: _recentlySubscribedScope,
          async: recentlySubscribedAsync,
          emptyMessage: l10n.overviewNoSubscribedMovies,
          onMore: () =>
              context.push(AppPaths.recentlySubscribedMovies(mobile: mobile)),
        ),
      ],
    );
  }
}
