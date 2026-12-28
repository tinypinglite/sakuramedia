import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_detail_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';

const int _overviewPreviewCount = 12;

final overviewRecentlyPlayedPlaylistProvider = systemPlaylistProvider(
  PlaylistKind.recentlyPlayed,
);

MovieSummaryScope overviewLatestScope(bool mobile) =>
    MovieSummaryScope.latest(pageSize: mobile ? 12 : 24);

const overviewRecentlySubscribedScope =
    MovieSummaryScope.recentlySubscribed();

MovieSummaryScope _continueScope(int playlistId, bool mobile) =>
    MovieSummaryScope.playlist(
      playlistId: playlistId,
      pageSize: mobile ? 12 : 24,
      initialMovieFilter: const MovieFilterState(
        watchStatus: MovieWatchStatusFilter.watching,
      ),
    );

/// 并发刷新个人主页的影片轨、最近播放系统片单与最近浏览，返回是否存在刷新失败。
Future<bool> refreshOverviewPersonalHome(
  WidgetRef ref, {
  required bool mobile,
}) async {
  final continuePlaylistId = ref
      .read(overviewRecentlyPlayedPlaylistProvider)
      .value
      ?.id;
  ref.invalidate(overviewRecentlyPlayedPlaylistProvider);
  ref.invalidate(recentViewsProvider);
  try {
    final results = await Future.wait<bool>([
      refreshOverviewPersonalMovieRails(
        ref,
        mobile: mobile,
        continuePlaylistId: continuePlaylistId,
      ).then((errors) => errors.any((error) => error != null)),
      ref
          .read(overviewRecentlyPlayedPlaylistProvider.future)
          .then((_) => false),
      ref.read(recentViewsProvider.future).then((_) => false),
    ]);
    return results.any((failed) => failed);
  } catch (_) {
    return true;
  }
}

/// 并发刷新概览页 / 移动「我的」Tab 的三个横向影片分区，返回各分区错误信息。
Future<List<String?>> refreshOverviewPersonalMovieRails(
  WidgetRef ref, {
  required bool mobile,
  required int? continuePlaylistId,
}) {
  return Future.wait<String?>([
    ref.read(movieSummaryProvider(overviewLatestScope(mobile)).notifier).refresh(),
    ref
        .read(movieSummaryProvider(overviewRecentlySubscribedScope).notifier)
        .refresh(),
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

/// 概览页与移动「我的」Tab 共用的三个横向影片预览分区：继续观看（加载中先占位、有内容时展示）/ 最近添加 / 最近订阅。
class OverviewPersonalMovieRails extends ConsumerWidget {
  const OverviewPersonalMovieRails({super.key, required this.mobile});

  final bool mobile;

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
    required MovieSummaryScope? scope,
    required AsyncValue<MovieSummaryState> async,
    required String emptyMessage,
    String? errorMessageOverride,
    VoidCallback? onErrorRetry,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final summary = async.value;
    final isLoading = async.isLoading && !async.hasValue;
    String? errorMessage;
    if (scope != null && async.hasError && !async.hasValue) {
      errorMessage = errorMessageOverride ?? scope.errorText(l10n);
    }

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
                      isBlacklisted: movie.isBlacklisted,
                      isWatched: movie.watchProgress?.finished ?? false,
                      movieTitle: movie.title,
                      movieCoverUrl: movie.preferredCoverUrl,
                      mobile: mobile,
                    ),
              onSubscriptionTap: mobile || scope == null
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
    final latestScope = overviewLatestScope(mobile);
    final latestAsync = ref.watch(movieSummaryProvider(latestScope));
    final recentlySubscribedAsync = ref.watch(
      movieSummaryProvider(overviewRecentlySubscribedScope),
    );
    final continuePlaylistAsync = ref.watch(
      overviewRecentlyPlayedPlaylistProvider,
    );
    final continueId = continuePlaylistAsync.value?.id;
    final continueScope = continueId == null
        ? null
        : _continueScope(continueId, mobile);
    final continueAsync = continueScope == null
        ? null
        : ref.watch(movieSummaryProvider(continueScope));
    final continueTotal = continueAsync?.value?.paged.total;
    final continuePlaylistLoading =
        continuePlaylistAsync.isLoading &&
        !continuePlaylistAsync.hasValue &&
        !continuePlaylistAsync.hasError;
    final continueLoading =
        continuePlaylistLoading ||
        (continueAsync != null &&
            continueAsync.isLoading &&
            !continueAsync.hasValue);
    final continueFailed =
        continueAsync != null &&
        continueAsync.hasError &&
        !continueAsync.hasValue;
    final showContinueWatching =
        continueLoading ||
        continueFailed ||
        (continueAsync?.value?.paged.items.isNotEmpty ?? false);
    final collapseDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.normal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!mobile) SizedBox(height: sectionGap),
        AnimatedSize(
          duration: collapseDuration,
          curve: context.appMotion.standard,
          alignment: Alignment.topCenter,
          child: showContinueWatching
              ? Padding(
                  padding: EdgeInsets.only(bottom: sectionGap),
                  child: _buildRailSection(
                    context,
                    ref,
                    title: l10n.overviewContinueWatching,
                    trailingText: mobile || continueTotal == null
                        ? null
                        : l10n.overviewMovieCount(
                            formatAppCount(continueTotal),
                          ),
                    scope: continueScope,
                    async:
                        continueAsync ??
                        const AsyncLoading<MovieSummaryState>(),
                    emptyMessage: l10n.overviewContinueWatchingEmpty,
                    onMore: () => context.push(
                      mobile
                          ? mobileRecentlyPlayedPath
                          : continueId == null
                          ? desktopRecentlyPlayedPath
                          : AppPaths.playlistDetail(continueId),
                      extra: mobile ? null : desktopOverviewPath,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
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
        SizedBox(height: sectionGap),
        _buildRailSection(
          context,
          ref,
          title: l10n.overviewRecentlySubscribed,
          scope: overviewRecentlySubscribedScope,
          async: recentlySubscribedAsync,
          emptyMessage: l10n.overviewNoSubscribedMovies,
          onMore: () =>
              context.push(AppPaths.recentlySubscribedMovies(mobile: mobile)),
        ),
      ],
    );
  }
}
