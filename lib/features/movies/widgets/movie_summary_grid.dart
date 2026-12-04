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

/// [MovieSummaryCard] 的交互与动作接线（sliver / rail / 榜单共用）。
class MovieSummaryActions {
  const MovieSummaryActions({
    this.onTap,
    this.onMenuRequest,
    this.onSubscriptionTap,
    this.isSubscriptionUpdating,
    this.useDefaultSubscription = false,
    this.enableFeatureActions = false,
    this.showActorNames = true,
    this.onBlacklisted,
    this.onUnblacklisted,
  });

  final ValueChanged<MovieListItemDto>? onTap;
  final void Function(MovieListItemDto movie, Offset globalPosition)?
  onMenuRequest;
  final ValueChanged<MovieListItemDto>? onSubscriptionTap;
  final bool Function(MovieListItemDto movie)? isSubscriptionUpdating;
  final bool useDefaultSubscription;
  final bool enableFeatureActions;
  final bool showActorNames;
  final ValueChanged<MovieListItemDto>? onBlacklisted;
  final ValueChanged<MovieListItemDto>? onUnblacklisted;

  bool get _usesDefaultSubscription =>
      useDefaultSubscription && onSubscriptionTap == null;

  MovieSummaryCard buildCard(
    BuildContext context,
    WidgetRef ref,
    MovieListItemDto movie, {
    int? rank,
    String? secondaryLabel,
    String? trailingLabel,
    VoidCallback? onLongPress,
    ({bool selected, VoidCallback onToggle})? selection,
  }) {
    final updatingMovieNumbers = _usesDefaultSubscription
        ? ref.watch(movieSubscriptionToggleProvider)
        : const <String>{};
    final subscriptionTap = onSubscriptionTap != null
        ? () => onSubscriptionTap!(movie)
        : _usesDefaultSubscription
        ? () => _toggleDefaultMovieSubscription(ref, context, movie)
        : null;
    final updating =
        isSubscriptionUpdating?.call(movie) ??
        updatingMovieNumbers.contains(movie.movieNumber);
    return MovieSummaryCard(
      key: ValueKey<String>(movie.movieNumber),
      movie: movie,
      rank: rank,
      secondaryLabel: secondaryLabel,
      trailingLabel: trailingLabel,
      onTap: onTap == null ? null : () => onTap!(movie),
      onLongPress: onLongPress,
      onRequestMenu: onMenuRequest == null
          ? null
          : (globalPosition) => onMenuRequest!(movie, globalPosition),
      subscription: subscriptionTap == null
          ? null
          : (onTap: subscriptionTap, updating: updating),
      enableFeatureActions: enableFeatureActions,
      showActorNames: showActorNames,
      onBlacklisted: onBlacklisted == null ? null : () => onBlacklisted!(movie),
      onUnblacklisted: onUnblacklisted == null
          ? null
          : () => onUnblacklisted!(movie),
      selection: selection,
    );
  }
}

/// 累计分页网格的多选状态配置。
class MovieSummarySelection<T> {
  const MovieSummarySelection({
    required this.active,
    required this.isSelected,
    required this.onToggle,
    this.onLongPress,
  });

  final bool active;
  final bool Function(T item) isSelected;
  final ValueChanged<T> onToggle;
  final ValueChanged<T>? onLongPress;

  ({bool selected, VoidCallback onToggle})? cardSelectionFor(T item) => active
      ? (selected: isSelected(item), onToggle: () => onToggle(item))
      : null;

  VoidCallback? longPressFor(T item) =>
      !active && onLongPress != null ? () => onLongPress!(item) : null;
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
    this.emptyMessage,
    this.emptyBuilder,
    this.rankForMovie,
    this.secondaryLabelForMovie,
    this.trailingLabelForMovie,
    this.actions,
    this.selection,
    this.showActorNames = true,
  });

  final List<MovieListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final String? emptyMessage;
  final WidgetBuilder? emptyBuilder;
  final int? Function(MovieListItemDto movie)? rankForMovie;
  final String? Function(MovieListItemDto movie)? secondaryLabelForMovie;
  final String? Function(MovieListItemDto movie)? trailingLabelForMovie;
  final MovieSummaryActions? actions;
  final MovieSummarySelection<MovieListItemDto>? selection;
  final bool showActorNames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final effectiveActions = actions ?? const MovieSummaryActions();
    return AppAdaptiveCardSliver<MovieListItemDto>(
      items: items,
      errorMessage: errorMessage,
      onErrorRetry: onErrorRetry,
      emptyMessage: emptyMessage ?? l10n.widgetMovieEmptyList,
      emptyBuilder: emptyBuilder,
      itemBuilder: (context, movie, index) => MovieSummaryActions(
        onTap: effectiveActions.onTap,
        onMenuRequest: effectiveActions.onMenuRequest,
        onSubscriptionTap: effectiveActions.onSubscriptionTap,
        isSubscriptionUpdating: effectiveActions.isSubscriptionUpdating,
        useDefaultSubscription: effectiveActions.useDefaultSubscription,
        enableFeatureActions: effectiveActions.enableFeatureActions,
        showActorNames: effectiveActions.showActorNames && showActorNames,
        onBlacklisted: effectiveActions.onBlacklisted,
        onUnblacklisted: effectiveActions.onUnblacklisted,
      ).buildCard(
        context,
        ref,
        movie,
        rank: rankForMovie?.call(movie),
        secondaryLabel: secondaryLabelForMovie?.call(movie),
        trailingLabel: trailingLabelForMovie?.call(movie),
        onLongPress: selection?.longPressFor(movie),
        selection: selection?.cardSelectionFor(movie),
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
    this.emptyMessage,
    this.secondaryLabelForMovie,
    this.actions,
    this.showActorNames = true,
  });

  final List<MovieListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final String? emptyMessage;
  final String? Function(MovieListItemDto movie)? secondaryLabelForMovie;
  final MovieSummaryActions? actions;
  final bool showActorNames;

  static const double _desktopCardWidthFactor = 0.75;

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
    final effectiveActions = actions ?? const MovieSummaryActions();

    return AppScrollRail(
      height: cardHeight,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final movie = items[index];
        return SizedBox(
          width: cardWidth,
          child: MovieSummaryActions(
            onTap: effectiveActions.onTap,
            onMenuRequest: effectiveActions.onMenuRequest,
            onSubscriptionTap: effectiveActions.onSubscriptionTap,
            isSubscriptionUpdating: effectiveActions.isSubscriptionUpdating,
            useDefaultSubscription: effectiveActions.useDefaultSubscription,
            enableFeatureActions: effectiveActions.enableFeatureActions,
            showActorNames: effectiveActions.showActorNames && showActorNames,
            onBlacklisted: effectiveActions.onBlacklisted,
            onUnblacklisted: effectiveActions.onUnblacklisted,
          ).buildCard(
            context,
            ref,
            movie,
            secondaryLabel: secondaryLabelForMovie?.call(movie),
          ),
        );
      },
    );
  }
}
