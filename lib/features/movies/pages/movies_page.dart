import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';

/// 影片库双端共享列表页：按 [mobile] 切换桌面玻璃浮层与移动底部抽屉筛选。
class MoviesPage extends ConsumerStatefulWidget {
  const MoviesPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<MoviesPage> createState() => _MoviesPageState();
}

class _MoviesPageState extends ConsumerState<MoviesPage> {
  static const _desktopScope = MovieSummaryScope.movies(
    instanceKey: 'desktop:movies:list',
  );
  static const _mobileScope = MovieSummaryScope.movies(
    instanceKey: 'mobile:movies:list',
  );

  /// 影片库的附加标签筛选：标签数据等筛选面板打开时再懒加载。
  static const _desktopTagSelectionScope = TagSelectionScope.custom(
    instanceKey: 'desktop:movies:tags',
    preload: false,
  );
  static const _mobileTagSelectionScope = TagSelectionScope.custom(
    instanceKey: 'mobile:movies:tags',
    preload: false,
  );

  MovieSummaryScope get _scope => widget.mobile ? _mobileScope : _desktopScope;
  TagSelectionScope get _tagSelectionScope =>
      widget.mobile ? _mobileTagSelectionScope : _desktopTagSelectionScope;

  /// 供移动筛选抽屉的 footer 实时反映「标签条件是否生效」。
  ValueNotifier<bool>? _tagSelectionActive;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _tagSelectionActive = ValueNotifier<bool>(false);
    }
  }

  @override
  void dispose() {
    _tagSelectionActive?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tagSelection = ref.watch(tagSelectionProvider(_tagSelectionScope));
    ref.listen(tagSelectionProvider(_tagSelectionScope), (previous, next) {
      if (widget.mobile) {
        _tagSelectionActive?.value = next.hasSelection;
      }
      if (previous == null) return;
      if (listEquals(previous.selectedTagIds, next.selectedTagIds) &&
          previous.matchMode == next.matchMode) {
        return;
      }
      final notifier = ref.read(movieSummaryProvider(_scope).notifier);
      if (next.hasSelection) {
        notifier.applyTagFilter(
          tagIds: next.selectedTagIds,
          tagMatch: next.matchMode,
        );
      } else {
        notifier.clearTagFilter();
      }
    });

    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    return MovieSummaryListContent(
      scope: _scope,
      mobile: widget.mobile,
      surfaceColor: widget.mobile
          ? (highContrast
                ? context.appColors.surfacePage
                : context.appColors.surfaceCard.withValues(alpha: 0.9))
          : null,
      scrollStorageKey: widget.mobile
          ? const PageStorageKey<String>('mobile:movies:list')
          : const PageStorageKey<String>('desktop:movies:list'),
      header: MovieSummaryListHeader(
        builder: (context, args) => widget.mobile
            ? _buildMobileHeader(context, args, tagSelection)
            : _buildDesktopHeader(context, args, tagSelection),
        leading: widget.mobile
            ? AppMobilePageTitle(title: l10n.routeMoviesTitle)
            : null,
        pinned: widget.mobile,
        showLeadingInSelection: widget.mobile,
      ),
      onMovieTap: (context, movieNumber) => context.push(
        AppPaths.movieDetail(movieNumber, mobile: widget.mobile),
        extra: widget.mobile ? null : desktopMoviesPath,
      ),
    );
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
    TagSelectionState tagSelection,
  ) {
    final l10n = AppLocalizations.of(context);
    final filter = args.filterState;
    final spacing = context.appSpacing;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isPlayableActive = filter.status == MovieStatusFilter.playable;
    final isUnwatchedActive =
        filter.watchStatus == MovieWatchStatusFilter.unwatched;
    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppGlassFilterPopover(
            scrollable: true,
            isDefault: !filter.hasActiveFilters && !tagSelection.hasSelection,
            onReset: () {
              args.onApply(filter.resetFilters());
              ref
                  .read(tagSelectionProvider(_tagSelectionScope).notifier)
                  .clear();
            },
            label: _filterSummaryLabel(
              l10n: l10n,
              filter: filter,
              tagSelection: tagSelection,
            ),
            info: <Widget>[
              AppGlassHeaderText(label: l10n.moviePageMovieCount(args.total)),
            ],
            panelBuilder: (context) => MovieFilterSectionGroup(
              filterState: filter,
              onChanged: args.onApply,
              tagSection: TagFilterSection(scope: _tagSelectionScope),
              mediaTagSection: MediaTagFilterSection(
                mediaTagIds: filter.mediaTagIds,
                mediaTagMatch: filter.mediaTagMatch,
                onChanged: (ids, matchMode) => args.onApply(
                  filter.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
                ),
              ),
            ),
          ),
          SizedBox(width: spacing.sm),
          AppGlassHeaderGroup(
            children: <Widget>[
              AppGlassHeaderButton(
                key: const Key('movies-quick-filter-playable'),
                icon: isPlayableActive
                    ? Icons.check_rounded
                    : Icons.play_circle_outline_rounded,
                label: l10n.movieFilterStatusPlayable,
                foregroundColor: isPlayableActive ? primaryColor : null,
                onTap: () => args.onApply(
                  filter.copyWith(
                    status: isPlayableActive
                        ? MovieStatusFilter.all
                        : MovieStatusFilter.playable,
                  ),
                ),
              ),
              AppGlassHeaderButton(
                key: const Key('movies-quick-filter-unwatched'),
                icon: isUnwatchedActive
                    ? Icons.check_rounded
                    : Icons.visibility_off_outlined,
                label: l10n.movieFilterWatchUnwatched,
                foregroundColor: isUnwatchedActive ? primaryColor : null,
                onTap: () => args.onApply(
                  filter.copyWith(
                    watchStatus: isUnwatchedActive
                        ? MovieWatchStatusFilter.all
                        : MovieWatchStatusFilter.unwatched,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          MovieSortMenuButton(
            filterState: filter,
            glassGrouped: true,
            onChanged: args.onApply,
          ),
          if (args.onEnterSelection != null)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: args.onEnterSelection!,
            ),
        ],
      ),
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
    TagSelectionState tagSelection,
  ) {
    final l10n = AppLocalizations.of(context);
    final filterLabel = _filterSummaryLabel(
      l10n: l10n,
      filter: args.filterState,
      tagSelection: tagSelection,
    );
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        title: l10n.moviePageAllMoviesTitle,
        countLabel: l10n.moviePageMovieCount(args.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          summary: filterLabel,
          isActive:
              args.filterState.hasActiveFilters || tagSelection.hasSelection,
          onPressed: () => _openFilterDrawer(context, args),
        ),
        MovieSortMenuButton(
          filterState: args.filterState,
          onChanged: args.onApply,
          useDrawer: true,
        ),
        AppGlassIconButton(
          key: const Key('mobile-movies-search-button'),
          tooltip: l10n.routeSearchTitle,
          semanticLabel: l10n.routeSearchTitle,
          icon: Icons.search_rounded,
          onPressed: () => context.push(AppPaths.search(mobile: true)),
        ),
      ],
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  Future<void> _openFilterDrawer(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) async {
    final tagSelectionActive = _tagSelectionActive!;
    tagSelectionActive.value = ref
        .read(tagSelectionProvider(_tagSelectionScope))
        .hasSelection;
    await showMobileMovieFilterDrawer(
      context,
      current: args.filterState,
      onChanged: args.onApply,
      tagSection: TagFilterSection(scope: _tagSelectionScope),
      mediaTagSectionBuilder: (context, local, onApply) =>
          MediaTagFilterSection(
            mediaTagIds: local.mediaTagIds,
            mediaTagMatch: local.mediaTagMatch,
            onChanged: (ids, matchMode) => onApply(
              local.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
            ),
          ),
      extraActive: tagSelectionActive,
      onResetExtra: () {
        ref.read(tagSelectionProvider(_tagSelectionScope).notifier).clear();
      },
    );
  }
}

String _filterSummaryLabel({
  required AppLocalizations l10n,
  required MovieFilterState filter,
  required TagSelectionState tagSelection,
}) {
  if (!tagSelection.hasSelection) return filter.triggerLabel(l10n);
  final tagLabel = l10n.moviePageTagFilterCount(tagSelection.selectedCount);
  final hasOtherFilterSummary =
      filter.status != MovieStatusFilter.all ||
      filter.watchStatus != MovieWatchStatusFilter.all ||
      filter.years.isNotEmpty ||
      filter.hasInteractionRange ||
      filter.hasActorAgeRange ||
      filter.resolution != null ||
      filter.mediaTagIds.isNotEmpty;
  return hasOtherFilterSummary
      ? '${filter.triggerLabel(l10n)} · $tagLabel'
      : tagLabel;
}
