import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';

const double _similarMovieCardWidthFactor = 0.75;

class MovieSimilarMovieStrip extends ConsumerWidget {
  const MovieSimilarMovieStrip({
    super.key,
    required this.movieNumber,
    required this.mobile,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool mobile;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(movieSimilarityEnabledProvider)) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final cardWidth =
        context.appComponentTokens.movieCardTargetWidth *
        _similarMovieCardWidthFactor;

    if (isPlaceholder) {
      return MovieDetailSection(
        title: l10n.moviePageSectionSimilarMovies,
        child: _buildPlaceholderStrip(cardWidth),
      );
    }

    final similar = ref.watch(
      movieDetailProvider(movieNumber).select(
        (state) => (
          movies: state.similarMovies,
          isLoading: state.isSimilarMoviesLoading,
          errorMessage: state.similarMoviesErrorMessage,
        ),
      ),
    );
    final hasError = similar.errorMessage?.trim().isNotEmpty == true;
    if (!similar.isLoading && !hasError && similar.movies.isEmpty) {
      return const SizedBox.shrink();
    }

    final updatingMovieNumbers = ref.watch(movieSubscriptionToggleProvider);
    final Widget content;

    if (similar.isLoading && similar.movies.isEmpty) {
      content = AppSkeletonizer(
        enabled: true,
        child: _buildPlaceholderStrip(cardWidth),
      );
    } else if (hasError) {
      content = MovieDetailStripFeedback(
        message: similar.errorMessage!,
        actionLabel: l10n.commonRetry,
        onAction: () => ref
            .read(movieDetailProvider(movieNumber).notifier)
            .retryLoadSimilarMovies(),
      );
    } else {
      content = MovieDetailStripScroller(
        children: similar.movies
            .map(
              (movie) => SizedBox(
                width: cardWidth,
                child: MovieSummaryCard(
                  key: ValueKey<String>(movie.movieNumber),
                  movie: movie,
                  onTap: () => _openMovie(context, movie.movieNumber),
                  onRequestMenu: (globalPosition) => requestMovieCollectionMenu(
                    context,
                    movie.movieNumber,
                    globalPosition,
                    isSubscribed: movie.isSubscribed,
                    isBlacklisted: movie.isBlacklisted,
                    isWatched: movie.watchProgress?.finished ?? false,
                    movieTitle: movie.title,
                    movieCoverUrl: movie.preferredCoverUrl,
                  ),
                  subscription: (
                    onTap: () => _toggleSubscription(ref, context, movie),
                    updating: updatingMovieNumbers.contains(movie.movieNumber),
                  ),
                  enableFeatureActions: true,
                ),
              ),
            )
            .toList(),
      );
    }

    return MovieDetailSection(
      title: l10n.moviePageSectionSimilarMovies,
      child: content,
    );
  }

  Widget _buildPlaceholderStrip(double cardWidth) {
    return MovieDetailStripScroller(
      children: [
        for (final movie in movieListItemPlaceholders(count: 4))
          SizedBox(
            width: cardWidth,
            child: MovieSummaryCard(movie: movie),
          ),
      ],
    );
  }

  void _openMovie(BuildContext context, String targetMovieNumber) {
    context.push(
      AppPaths.movieDetail(targetMovieNumber, mobile: mobile),
      extra: mobile ? null : AppPaths.movieDetail(movieNumber),
    );
  }

  Future<void> _toggleSubscription(
    WidgetRef ref,
    BuildContext context,
    MovieListItemDto movie,
  ) async {
    final result = await ref
        .read(movieSubscriptionToggleProvider.notifier)
        .toggle(
          movieNumber: movie.movieNumber,
          isSubscribed: movie.isSubscribed,
        );
    if (context.mounted) {
      showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
    }
  }
}
