import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_scroll_rail.dart';

/// [MovieSummaryCard] 的接线参数（sliver / rail 共用）。
class MovieSummaryCardWiring {
  const MovieSummaryCardWiring({
    required this.onMovieTap,
    required this.onMovieLongPress,
    required this.onMovieMenuRequest,
    required this.onMovieSubscriptionTap,
    required this.onMovieToggleCollectionType,
    required this.onMovieBlacklist,
    required this.isMovieSubscriptionUpdating,
    required this.useDefaultSubscriptionActions,
    required this.secondaryLabelForMovie,
    this.trailingLabelForMovie,
  });

  final ValueChanged<MovieListItemDto>? onMovieTap;
  final ValueChanged<MovieListItemDto>? onMovieLongPress;
  final void Function(MovieListItemDto movie, Offset globalPosition)?
  onMovieMenuRequest;
  final ValueChanged<MovieListItemDto>? onMovieSubscriptionTap;
  final ValueChanged<MovieListItemDto>? onMovieToggleCollectionType;
  final ValueChanged<MovieListItemDto>? onMovieBlacklist;
  final bool Function(MovieListItemDto movie)? isMovieSubscriptionUpdating;
  final bool useDefaultSubscriptionActions;
  final String? Function(MovieListItemDto movie)? secondaryLabelForMovie;
  final String? Function(MovieListItemDto movie)? trailingLabelForMovie;

  Set<String> _watchUpdatingMovieNumbers(WidgetRef ref) =>
      _usesDefaultSubscriptionActions
      ? ref.watch(movieSubscriptionToggleProvider)
      : const <String>{};

  bool get _usesDefaultSubscriptionActions =>
      useDefaultSubscriptionActions && onMovieSubscriptionTap == null;

  MovieSummaryCard build(
    BuildContext context,
    WidgetRef ref,
    MovieListItemDto movie, {
    bool selectionMode = false,
    bool isSelected = false,
    void Function(bool selected)? onSelectedChanged,
  }) {
    final updatingMovieNumbers = _watchUpdatingMovieNumbers(ref);
    return MovieSummaryCard(
      movie: movie,
      onTap: onMovieTap == null ? null : () => onMovieTap!(movie),
      onLongPress: onMovieLongPress == null
          ? null
          : () => onMovieLongPress!(movie),
      onRequestMenu: onMovieMenuRequest == null
          ? null
          : (globalPosition) => onMovieMenuRequest!(movie, globalPosition),
      onSubscriptionTap: onMovieSubscriptionTap != null
          ? () => onMovieSubscriptionTap!(movie)
          : _usesDefaultSubscriptionActions
          ? () =>
                unawaited(_toggleDefaultMovieSubscription(ref, context, movie))
          : null,
      onToggleCollectionType: onMovieToggleCollectionType == null
          ? null
          : () => onMovieToggleCollectionType!(movie),
      onBlacklist: onMovieBlacklist == null
          ? null
          : () => onMovieBlacklist!(movie),
      isSubscriptionUpdating:
          isMovieSubscriptionUpdating?.call(movie) ??
          updatingMovieNumbers.contains(movie.movieNumber),
      secondaryLabel: secondaryLabelForMovie?.call(movie),
      trailingLabel: trailingLabelForMovie?.call(movie),
      selectionMode: selectionMode,
      isSelected: isSelected,
      onSelectedChanged: onSelectedChanged,
    );
  }
}

Future<void> _toggleDefaultMovieSubscription(
  WidgetRef ref,
  BuildContext context,
  MovieListItemDto movie,
) async {
  final result = await ref
      .read(movieSubscriptionToggleProvider.notifier)
      .toggle(movieNumber: movie.movieNumber, isSubscribed: movie.isSubscribed);
  if (context.mounted) {
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }
}

/// 累计分页影片列表使用的 Sliver 网格版本。
class MovieSummarySliver extends ConsumerWidget {
  const MovieSummarySliver({
    super.key,
    required this.items,
    this.errorMessage,
    this.onErrorRetry,
    this.errorRetryKey,
    this.onMovieTap,
    this.onMovieLongPress,
    this.onMovieMenuRequest,
    this.onMovieSubscriptionTap,
    this.onMovieToggleCollectionType,
    this.onMovieBlacklist,
    this.isMovieSubscriptionUpdating,
    this.useDefaultSubscriptionActions = false,
    this.secondaryLabelForMovie,
    this.trailingLabelForMovie,
    this.emptyMessage,
    this.selectionMode = false,
    this.isMovieSelected,
    this.onMovieSelectedChanged,
  });

  final List<MovieListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final Key? errorRetryKey;
  final ValueChanged<MovieListItemDto>? onMovieTap;
  final ValueChanged<MovieListItemDto>? onMovieLongPress;
  final void Function(MovieListItemDto movie, Offset globalPosition)?
  onMovieMenuRequest;
  final ValueChanged<MovieListItemDto>? onMovieSubscriptionTap;
  final ValueChanged<MovieListItemDto>? onMovieToggleCollectionType;
  final ValueChanged<MovieListItemDto>? onMovieBlacklist;
  final bool Function(MovieListItemDto movie)? isMovieSubscriptionUpdating;
  final bool useDefaultSubscriptionActions;
  final String? Function(MovieListItemDto movie)? secondaryLabelForMovie;
  final String? Function(MovieListItemDto movie)? trailingLabelForMovie;
  final String? emptyMessage;
  final bool selectionMode;
  final bool Function(MovieListItemDto movie)? isMovieSelected;
  final void Function(MovieListItemDto movie, bool selected)?
  onMovieSelectedChanged;

  MovieSummaryCardWiring get _wiring => MovieSummaryCardWiring(
    onMovieTap: onMovieTap,
    onMovieLongPress: onMovieLongPress,
    onMovieMenuRequest: onMovieMenuRequest,
    onMovieSubscriptionTap: onMovieSubscriptionTap,
    onMovieToggleCollectionType: onMovieToggleCollectionType,
    onMovieBlacklist: onMovieBlacklist,
    isMovieSubscriptionUpdating: isMovieSubscriptionUpdating,
    useDefaultSubscriptionActions: useDefaultSubscriptionActions,
    secondaryLabelForMovie: secondaryLabelForMovie,
    trailingLabelForMovie: trailingLabelForMovie,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AppAdaptiveCardSliver<MovieListItemDto>(
      gridKey: const Key('movie-summary-grid'),
      items: items,
      errorMessage: errorMessage,
      onErrorRetry: onErrorRetry,
      errorBuilder: errorRetryKey == null
          ? null
          : (context) => AppErrorState(
              title: l10n.baseActionFailed,
              message: errorMessage ?? l10n.baseEmptyData,
              onRetry: onErrorRetry,
              retryKey: errorRetryKey,
            ),
      emptyMessage: emptyMessage ?? l10n.widgetMovieEmptyList,
      itemBuilder: (context, movie, index) => _wiring.build(
        context,
        ref,
        movie,
        selectionMode: selectionMode,
        isSelected: isMovieSelected?.call(movie) ?? false,
        onSelectedChanged: onMovieSelectedChanged == null
            ? null
            : (selected) => onMovieSelectedChanged!(movie, selected),
      ),
    );
  }
}

/// 影片摘要的横向 rail 版本：首页/发现预览区专用。
class MovieSummaryRail extends ConsumerWidget {
  const MovieSummaryRail({
    super.key,
    required this.items,
    this.errorMessage,
    this.onErrorRetry,
    this.onMovieTap,
    this.onMovieMenuRequest,
    this.onMovieSubscriptionTap,
    this.onMovieToggleCollectionType,
    this.onMovieBlacklist,
    this.isMovieSubscriptionUpdating,
    this.useDefaultSubscriptionActions = false,
    this.secondaryLabelForMovie,
    this.emptyMessage,
    this.scrollViewKey = const Key('movie-summary-rail'),
  });

  final List<MovieListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final ValueChanged<MovieListItemDto>? onMovieTap;
  final void Function(MovieListItemDto movie, Offset globalPosition)?
  onMovieMenuRequest;
  final ValueChanged<MovieListItemDto>? onMovieSubscriptionTap;
  final ValueChanged<MovieListItemDto>? onMovieToggleCollectionType;
  final ValueChanged<MovieListItemDto>? onMovieBlacklist;
  final bool Function(MovieListItemDto movie)? isMovieSubscriptionUpdating;
  final bool useDefaultSubscriptionActions;
  final String? Function(MovieListItemDto movie)? secondaryLabelForMovie;
  final String? emptyMessage;
  final Key scrollViewKey;

  static const double _desktopCardWidthFactor = 0.75;

  MovieSummaryCardWiring get _wiring => MovieSummaryCardWiring(
    onMovieTap: onMovieTap,
    onMovieLongPress: null,
    onMovieMenuRequest: onMovieMenuRequest,
    onMovieSubscriptionTap: onMovieSubscriptionTap,
    onMovieToggleCollectionType: onMovieToggleCollectionType,
    onMovieBlacklist: onMovieBlacklist,
    isMovieSubscriptionUpdating: isMovieSubscriptionUpdating,
    useDefaultSubscriptionActions: useDefaultSubscriptionActions,
    secondaryLabelForMovie: secondaryLabelForMovie,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (errorMessage != null) {
      return AppErrorState(
        title: AppLocalizations.of(context).baseActionFailed,
        message: errorMessage!,
        onRetry: onErrorRetry,
      );
    }
    if (items.isEmpty) {
      return AppEmptyState(
        message:
            emptyMessage ?? AppLocalizations.of(context).widgetMovieEmptyList,
      );
    }

    final tokens = context.appComponentTokens;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final cardWidth = isMobile
        ? tokens.mobileLatestMovieCardWidth
        : tokens.movieCardTargetWidth * _desktopCardWidthFactor;
    final cardHeight = cardWidth / tokens.movieCardAspectRatio;

    return AppScrollRail(
      height: cardHeight,
      itemCount: items.length,
      scrollViewKey: scrollViewKey,
      itemBuilder: (context, index) {
        final movie = items[index];
        return SizedBox(
          width: cardWidth,
          child: _wiring.build(context, ref, movie),
        );
      },
    );
  }
}
