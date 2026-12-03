import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/discovery_roam_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 发现页「漫游」Tab：按筛选条件和会话去重池展示可单独或整批刷新的主题货架。
class DiscoveryRoamTab extends ConsumerWidget {
  const DiscoveryRoamTab({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final roamAsync = ref.watch(discoveryRoamProvider);
    final notifier = ref.read(discoveryRoamProvider.notifier);
    final state = roamAsync.value ?? const DiscoveryRoamState();
    final isInitialLoading = roamAsync.isLoading && roamAsync.value == null;
    final isInitialError = roamAsync.hasError && roamAsync.value == null;
    final sectionGap = mobile ? spacing.lg : spacing.xl;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (mobile) SizedBox(height: spacing.sm),
        _RoamControlBar(
          mobile: mobile,
          state: state,
          enabled: !isInitialLoading,
          onScopeChanged: notifier.setScope,
          onToggleExcludeWatched: notifier.toggleExcludeWatched,
          onTogglePreferNewFaces: notifier.togglePreferNewFaces,
          onRerollAll: notifier.rerollAll,
        ),
        SizedBox(height: sectionGap),
        if (state.bannerError case final message?) ...<Widget>[
          AppInlineErrorBanner(message: message, onRetry: notifier.rerollAll),
          SizedBox(height: sectionGap),
        ],
        if (isInitialLoading)
          _RoamSkeletonShelves(mobile: mobile, sectionGap: sectionGap)
        else if (isInitialError)
          AppErrorState(
            title: l10n.baseActionFailed,
            message: apiErrorMessage(
              roamAsync.error!,
              fallback: l10n.discoveryRoamLoadFailed,
              l10n: l10n,
            ),
            onRetry: notifier.reload,
            variant: AppStatePanelVariant.section,
          )
        else if (state.shelves.isEmpty)
          AppEmptyState(
            icon: Icons.explore_off_outlined,
            title: l10n.discoveryRoamEmptyTitle,
            message: state.hasActiveFilters
                ? l10n.discoveryRoamEmptyFilteredMessage
                : l10n.discoveryRoamEmptyMessage,
            retryLabel: state.hasActiveFilters
                ? l10n.discoveryRoamResetFilters
                : l10n.commonRetry,
            onRetry: state.hasActiveFilters
                ? notifier.resetFilters
                : notifier.reload,
          )
        else
          for (
            var index = 0;
            index < state.shelves.length;
            index++
          ) ...<Widget>[
            if (index > 0) SizedBox(height: sectionGap),
            _RoamShelfSection(
              mobile: mobile,
              shelf: state.shelves[index],
              isGlobalRerolling: state.isRerolling,
              isRefreshing: state.refreshingShelfKeys.contains(
                state.shelves[index].shelfKey,
              ),
              onRefreshShelf: () => notifier.refreshShelf(state.shelves[index]),
            ),
          ],
        if (mobile) SizedBox(height: spacing.lg),
      ],
    );

    if (mobile) {
      return AppAdaptiveRefreshScrollView(
        onRefresh: notifier.rerollAll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[SliverToBoxAdapter(child: body)],
      );
    }

    return AppPageRefreshScope(
      onRefresh: notifier.rerollAll,
      child: SingleChildScrollView(child: body),
    );
  }
}

class _RoamControlBar extends StatelessWidget {
  const _RoamControlBar({
    required this.mobile,
    required this.state,
    required this.enabled,
    required this.onScopeChanged,
    required this.onToggleExcludeWatched,
    required this.onTogglePreferNewFaces,
    required this.onRerollAll,
  });

  final bool mobile;
  final DiscoveryRoamState state;
  final bool enabled;
  final ValueChanged<RoamScope> onScopeChanged;
  final VoidCallback onToggleExcludeWatched;
  final VoidCallback onTogglePreferNewFaces;
  final VoidCallback onRerollAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final interactive = enabled && !state.isRerolling;

    final scopeControl = AppSegmentedControl<RoamScope>(
      selected: state.scope,
      onChanged: onScopeChanged,
      enabled: interactive,
      size: mobile ? AppSegmentedSize.compact : AppSegmentedSize.regular,
      layout: AppSegmentedLayout.scrollable,
      items: <AppSegmentedItem<RoamScope>>[
        AppSegmentedItem<RoamScope>(
          value: RoamScope.all,
          label: l10n.discoveryRoamScopeAll,
        ),
        AppSegmentedItem<RoamScope>(
          value: RoamScope.playable,
          label: l10n.discoveryRoamScopePlayable,
        ),
      ],
    );

    final excludeWatchedChip = AppFilterChip(
      label: l10n.discoveryRoamExcludeWatched,
      selected: state.excludeWatched,
      enabled: interactive,
      selectionStyle: AppFilterChipSelectionStyle.accent,
      onPressed: onToggleExcludeWatched,
    );

    final preferNewFacesChip = AppFilterChip(
      label: l10n.discoveryRoamPreferNewFaces,
      selected: state.preferNewFaces,
      enabled: interactive,
      selectionStyle: AppFilterChipSelectionStyle.accent,
      onPressed: onTogglePreferNewFaces,
    );

    final rerollButton = AppButton(
      label: l10n.discoveryRoamRerollAll,
      icon: const Icon(Icons.shuffle_rounded),
      variant: AppButtonVariant.primary,
      size: mobile ? AppButtonSize.xSmall : AppButtonSize.small,
      isLoading: state.isRerolling,
      onPressed: interactive ? onRerollAll : null,
    );

    final filterControls = <Widget>[
      scopeControl,
      excludeWatchedChip,
      preferNewFacesChip,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!mobile && constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: filterControls,
                ),
              ),
              SizedBox(width: spacing.md),
              rerollButton,
            ],
          );
        }
        return Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[...filterControls, rerollButton],
        );
      },
    );
  }
}

class _RoamShelfSection extends StatelessWidget {
  const _RoamShelfSection({
    required this.mobile,
    required this.shelf,
    required this.isGlobalRerolling,
    required this.isRefreshing,
    required this.onRefreshShelf,
  });

  final bool mobile;
  final RoamShelfDto shelf;
  final bool isGlobalRerolling;
  final bool isRefreshing;
  final VoidCallback onRefreshShelf;

  String? _anchorPath() {
    final anchorId = shelf.anchorId;
    if (anchorId == null) return null;
    return switch (shelf.anchorType) {
      'tag' => AppPaths.tagMovies(anchorId, mobile: mobile),
      'series' => AppPaths.movieSeries(
        seriesId: anchorId,
        seriesName: shelf.anchorLabel,
        mobile: mobile,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final actionSize = mobile
        ? AppTextButtonSize.xSmall
        : AppTextButtonSize.small;
    final anchorPath = _anchorPath();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    shelf.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.bodyBold,
                  ),
                  if (shelf.subtitle.isNotEmpty) ...<Widget>[
                    SizedBox(height: spacing.xs / 2),
                    Text(
                      shelf.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: spacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (anchorPath != null) ...<Widget>[
                  AppTextButton(
                    label: l10n.discoveryRoamOpenAnchor,
                    size: actionSize,
                    trailingIcon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => context.push(
                      anchorPath,
                      extra: mobile ? null : desktopDiscoverPath,
                    ),
                  ),
                  SizedBox(width: spacing.xs),
                ],
                AppTextButton(
                  label: l10n.discoveryRoamRerollShelf,
                  icon: const Icon(Icons.refresh_rounded),
                  size: actionSize,
                  isLoading: isRefreshing,
                  onPressed: isGlobalRerolling || isRefreshing
                      ? null
                      : onRefreshShelf,
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        MovieSummaryRail(
          items: shelf.items,
          emptyMessage: l10n.discoveryRoamShelfEmpty,
          actions: MovieSummaryActions(
            useDefaultSubscription: true,
            enableFeatureActions: !mobile,
            onTap: (movie) => context.push(
              AppPaths.movieDetail(movie.movieNumber, mobile: mobile),
              extra: mobile ? null : desktopDiscoverPath,
            ),
            onMenuRequest: (movie, globalPosition) =>
                requestMovieCollectionMenu(
                  context,
                  movie.movieNumber,
                  globalPosition,
                  isSubscribed: movie.isSubscribed,
                  isBlacklisted: movie.isBlacklisted,
                ),
          ),
        ),
      ],
    );
  }
}

class _RoamSkeletonShelves extends StatelessWidget {
  const _RoamSkeletonShelves({required this.mobile, required this.sectionGap});

  final bool mobile;
  final double sectionGap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final placeholders = movieListItemPlaceholders(count: mobile ? 6 : 10);
    return AppSkeletonizer(
      enabled: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < 3; index++) ...<Widget>[
            if (index > 0) SizedBox(height: sectionGap),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(BoneMock.words(3), style: context.appText.bodyBold),
                SizedBox(height: spacing.xs / 2),
                Text(BoneMock.words(6), style: context.appText.captionMuted),
              ],
            ),
            SizedBox(height: spacing.md),
            MovieSummaryRail(items: placeholders),
          ],
        ],
      ),
    );
  }
}
