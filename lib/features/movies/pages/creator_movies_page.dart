import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/desktop_movie_filter_bar.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/mobile_subpage_title.dart';

enum CreatorMoviesKind { maker, director }

/// 片商 / 导演影片列表页（桌面/移动端共用筛选、排序、多选与列表壳）。
class CreatorMoviesContent extends ConsumerStatefulWidget {
  const CreatorMoviesContent({
    super.key,
    required this.kind,
    required this.name,
    required this.mobile,
    this.onMovieTap,
  });

  final CreatorMoviesKind kind;
  final String name;
  final bool mobile;
  final void Function(BuildContext context, String movieNumber)? onMovieTap;

  @override
  ConsumerState<CreatorMoviesContent> createState() =>
      _CreatorMoviesContentState();
}

class _CreatorMoviesContentState extends ConsumerState<CreatorMoviesContent> {
  late final List<MovieFilterYearOption> _yearOptions =
      buildDefaultMovieFilterYearOptions();

  String get _normalizedName => widget.name.trim();

  @override
  void initState() {
    super.initState();
    _syncMobileTitle();
  }

  @override
  void didUpdateWidget(covariant CreatorMoviesContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name ||
        oldWidget.kind != widget.kind ||
        oldWidget.mobile != widget.mobile) {
      _syncMobileTitle();
    }
  }

  void _syncMobileTitle() {
    if (!widget.mobile || _normalizedName.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = AppMobileSubpageTitle.read(context);
      if (notifier != null && notifier.value != _normalizedName) {
        notifier.value = _normalizedName;
      }
    });
  }

  MovieSummaryScope _buildScope() => switch (widget.kind) {
    CreatorMoviesKind.maker => MovieSummaryScope.maker(
      makerName: _normalizedName,
    ),
    CreatorMoviesKind.director => MovieSummaryScope.director(
      directorName: _normalizedName,
    ),
  };

  void _openMovieDetail(BuildContext context, String movieNumber) {
    final override = widget.onMovieTap;
    if (override != null) {
      override(context, movieNumber);
      return;
    }
    final backRoute = switch (widget.kind) {
      CreatorMoviesKind.maker => AppPaths.movieMaker(
        makerName: _normalizedName,
        mobile: widget.mobile,
      ),
      CreatorMoviesKind.director => AppPaths.movieDirector(
        directorName: _normalizedName,
        mobile: widget.mobile,
      ),
    };
    context.push(
      AppPaths.movieDetail(movieNumber, mobile: widget.mobile),
      extra: widget.mobile ? null : backRoute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_normalizedName.isEmpty) {
      return AppEmptyState(
        title: switch (widget.kind) {
          CreatorMoviesKind.maker => l10n.routeMakerMoviesTitle,
          CreatorMoviesKind.director => l10n.routeDirectorMoviesTitle,
        },
        message: l10n.creatorMoviesMissingName,
      );
    }

    final scope = _buildScope();
    final kindSegment = widget.kind.name;
    return MovieSummaryListContent(
      scope: scope,
      mobile: widget.mobile,
      scrollStorageKey: PageStorageKey<String>(
        '${widget.mobile ? 'mobile' : 'desktop'}:$kindSegment:$_normalizedName',
      ),
      emptyMessage: l10n.moviePageEmptyNoMatches,
      header: MovieSummaryListHeader(
        builder: (context, args) => _buildHeader(context, args),
      ),
      onMovieTap: _openMovieDetail,
    );
  }

  Widget _buildHeader(BuildContext context, MovieSummaryListHeaderArgs args) {
    final l10n = AppLocalizations.of(context);
    final filter = args.filterState;
    final filterIsDefault = !filter.hasActiveFilters;
    final countLabel = l10n.moviePageSeriesTotalCount(args.total);
    final sortButton = MovieSortMenuButton(
      filterState: filter,
      useDrawer: widget.mobile,
      glassGrouped: !widget.mobile,
      onChanged: args.onApply,
    );

    if (!widget.mobile) {
      final typePrefixedName = switch (widget.kind) {
        CreatorMoviesKind.maker => l10n.moviePageMetaStudio(_normalizedName),
        CreatorMoviesKind.director => l10n.moviePageMetaDirector(
          _normalizedName,
        ),
      };
      void resetAll() => args.onApply(filter.resetFilters());

      return AppGlassListHeader(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: context.appSpacing.sm,
          children: [
            AppGlassHeaderGroup(
              children: <Widget>[
                AppGlassHeaderText(
                  key: const Key('creator-movies-title'),
                  label: typePrefixedName,
                ),
              ],
            ),
            DesktopMovieFilterBar(
              filterState: filter,
              onChanged: args.onApply,
              onResetAll: resetAll,
              showMediaTagSection: true,
              yearConfig: (
                options: _yearOptions,
                hasLoaded: true,
                isLoading: false,
                errorMessage: null,
                onRetry: null,
                onOpened: null,
              ),
            ),
          ],
        ),
        trailingMeta: AppGlassHeaderMetaText(
          key: const Key('creator-movies-count'),
          label: countLabel,
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            sortButton,
            if (args.onEnterSelection != null)
              AppGlassHeaderButton(
                key: const Key('creator-movies-enter-selection-button'),
                icon: Icons.check_circle_outline,
                label: l10n.baseSelect,
                onTap: args.onEnterSelection!,
              ),
          ],
        ),
        secondaryBar: DesktopMovieFilterBar.buildSecondaryBar(
          context,
          ref,
          filterState: filter,
          onChanged: args.onApply,
          onResetAll: resetAll,
          showMediaTagSection: true,
        ),
        filterUpdate: args.filterUpdate,
        hasPreviousFilterItems: args.total > 0,
        onRetryFilter: args.onRetryFilter,
      );
    }

    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: const Key('creator-movies-count'),
        countLabel: countLabel,
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          summary: filter.triggerLabel(l10n),
          isActive: !filterIsDefault,
          onPressed: () => showMobileMovieFilterDrawer(
            context,
            current: filter,
            onChanged: args.onApply,
            yearOptions: _yearOptions,
            mediaTagSectionBuilder: (context, local, onApply) =>
                MediaTagFilterSection(
                  mediaTagIds: local.mediaTagIds,
                  mediaTagMatch: local.mediaTagMatch,
                  onChanged: (tagIds, matchMode) => onApply(
                    local.copyWith(
                      mediaTagIds: tagIds,
                      mediaTagMatch: matchMode,
                    ),
                  ),
                ),
          ),
        ),
        sortButton,
      ],
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }
}
