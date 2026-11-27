import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_strip.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_summary_card.dart';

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
        titleKey: const Key('movie-similar-movies-title'),
        child: _buildPlaceholderStrip(
          cardWidth,
          scrollViewKey: const Key('movie-similar-strip-scroll'),
        ),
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
    final hoverActions = movieCardHoverFeatureActions(context);
    final Widget content;

    if (similar.isLoading && similar.movies.isEmpty) {
      content = AppSkeletonizer(
        enabled: true,
        child: _buildPlaceholderStrip(
          cardWidth,
          scrollViewKey: const Key('movie-similar-strip-loading'),
        ),
      );
    } else if (hasError) {
      content = MovieDetailStripFeedback(
        feedbackKey: const Key('movie-similar-strip-error'),
        message: similar.errorMessage!,
        actionLabel: l10n.commonRetry,
        onAction: () => ref
            .read(movieDetailProvider(movieNumber).notifier)
            .retryLoadSimilarMovies(),
        retryKey: const Key('movie-similar-strip-retry'),
      );
    } else {
      content = MovieDetailStripScroller(
        scrollViewKey: const Key('movie-similar-strip-scroll'),
        children: similar.movies
            .map(
              (movie) => SizedBox(
                width: cardWidth,
                child: MovieSummaryCard(
                  movie: movie,
                  onTap: () => _openMovie(context, movie.movieNumber),
                  onRequestMenu: (globalPosition) => requestMovieCollectionMenu(
                    context,
                    movie.movieNumber,
                    globalPosition,
                    isSubscribed: movie.isSubscribed,
                  ),
                  onSubscriptionTap: () =>
                      unawaited(_toggleSubscription(ref, context, movie)),
                  onToggleCollectionType: () =>
                      hoverActions.toggleCollectionType(movie),
                  onBlacklist: () => hoverActions.blacklist(movie),
                  isSubscriptionUpdating: updatingMovieNumbers.contains(
                    movie.movieNumber,
                  ),
                ),
              ),
            )
            .toList(growable: false),
      );
    }

    return MovieDetailSection(
      title: l10n.moviePageSectionSimilarMovies,
      titleKey: const Key('movie-similar-movies-title'),
      child: content,
    );
  }

  Widget _buildPlaceholderStrip(
    double cardWidth, {
    required Key scrollViewKey,
  }) {
    return MovieDetailStripScroller(
      scrollViewKey: scrollViewKey,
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
    if (mobile) {
      MobileRoutes.movieDetail(movieNumber: targetMovieNumber).push(context);
      return;
    }
    DesktopRoutes.movieDetail(
      movieNumber: targetMovieNumber,
      fallbackPath: DesktopRoutes.movieDetail(
        movieNumber: movieNumber,
      ).location,
    ).push(context);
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
