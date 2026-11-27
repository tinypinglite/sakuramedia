import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_rating_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_rating_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/widgets/rating_dimensions_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 「我的评分」页：桌面/移动共用同一 scope 与排序控件，默认按总分倒序。
class RatedMoviesPage extends StatelessWidget {
  const RatedMoviesPage({super.key, required this.mobile});

  final bool mobile;

  static const _scope = MovieSummaryScope.ratedList;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: _scope,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      contentKey: mobile
          ? const Key('mobile-rated-movies-page')
          : const Key('desktop-rated-movies-page'),
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:rated:list')
          : const PageStorageKey<String>('desktop:rated:list'),
      sectionSpacing: mobile ? context.appSpacing.md : context.appSpacing.lg,
      registerPageRefresh: !mobile,
      enableRefresh: mobile,
      emptyMessage: l10n.moviePageEmptyNotRated,
      headerBuilder: (context, args) =>
          RatedMoviesHeader(args: args, isMobile: mobile),
      trailingLabelForMovie: (movie) =>
          ratedTotalLabel(movie, l10n: AppLocalizations.of(context)),
      onMovieTap: (context, movieNumber) =>
          (mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopRatingsPath,
                    ))
              .push(context),
    );
  }
}

/// 「我的评分」页顶栏；桌面浮层与移动抽屉共用同一套筛选和排序入口。
class RatedMoviesHeader extends ConsumerWidget {
  const RatedMoviesHeader({
    super.key,
    required this.args,
    required this.isMobile,
  });

  final MovieSummaryListHeaderArgs args;
  final bool isMobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dimensions =
        ref.watch(ratingDimensionsProvider).value ??
        const <RatingDimensionDto>[];

    ref.listen(ratingDimensionsProvider, (_, next) {
      final loaded = next.value;
      final selectedId = args.filterState.dimensionSortId;
      if (loaded == null ||
          selectedId == null ||
          loaded.any((dimension) => dimension.id == selectedId)) {
        return;
      }
      args.onApply(
        args.filterState.copyWith(
          sortField: MovieSortField.myScore,
          dimensionSortId: null,
        ),
      );
    });

    final selectedValue = args.filterState.dimensionSortId == null
        ? 'total'
        : 'dimension:${args.filterState.dimensionSortId}';
    final l10n = AppLocalizations.of(context);
    final filterState = args.filterState;
    final filterIsDefault = ratedMovieFilterIsDefault(filterState);
    final countKey = Key(
      isMobile ? 'mobile-rated-movies-count' : 'desktop-rated-movies-count',
    );
    final countLabel = l10n.moviePageRatedCount(args.total);
    final sortButton = AppSortMenuButton<String>(
      fields: <String>[
        'total',
        for (final dimension in dimensions) 'dimension:${dimension.id}',
      ],
      selectedField: selectedValue,
      fieldLabelBuilder: (value) =>
          _dimensionLabel(value, dimensions, l10n: l10n),
      onFieldChanged: (newValue) {
        final value = newValue!;
        if (value == 'total') {
          args.onApply(
            args.filterState.copyWith(
              sortField: MovieSortField.myScore,
              dimensionSortId: null,
            ),
          );
          return;
        }
        final dimensionId = int.tryParse(value.split(':').last);
        if (dimensionId != null) {
          args.onApply(args.filterState.copyWith(dimensionSortId: dimensionId));
        }
      },
      selectedDirection: args.filterState.sortDirection,
      onDirectionChanged: (value) =>
          args.onApply(args.filterState.copyWith(sortDirection: value)),
      useDrawer: isMobile,
      glassGrouped: !isMobile,
      iconOnly: isMobile,
      triggerKey: const Key('rated-movies-sort-trigger'),
      panelKey: const Key('rated-movies-sort-panel'),
      drawerKey: const Key('mobile-rated-movies-sort-drawer'),
      fieldKeyBuilder: (value) => Key(
        value == 'total'
            ? 'rated-movies-sort-total'
            : 'rated-movies-sort-dimension-${value.split(':').last}',
      ),
      directionKeyBuilder: (value) =>
          Key('rated-movies-sort-${value.apiValue}'),
    );

    if (!isMobile) {
      return AppGlassListHeader(
        leading: AppGlassFilterPopover(
          panelKey: const Key('rated-movies-filter-panel'),
          scrollable: true,
          isDefault: filterIsDefault,
          onReset: () => args.onApply(ratedMovieFilterReset(filterState)),
          triggerKey: const Key('rated-movies-filter-trigger'),
          label: ratedMovieFilterLabel(filterState, l10n),
          tooltip: l10n.moviePageFilterTooltip,
          info: <Widget>[AppGlassHeaderText(key: countKey, label: countLabel)],
          panelBuilder: (context) => RatedMovieFilterSections(
            filterState: filterState,
            onChanged: args.onApply,
          ),
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            sortButton,
            AppGlassHeaderButton(
              key: const Key('rated-movies-dimension-manage'),
              icon: Icons.tune_rounded,
              label: l10n.moviePageDimensionManage,
              onTap: () => showRatingDimensionsDialog(context, ref: ref),
            ),
          ],
        ),
        filterUpdate: args.filterUpdate,
        hasPreviousFilterItems: args.total > 0,
        onRetryFilter: args.onRetryFilter,
      );
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(key: countKey, countLabel: countLabel),
      actions: [
        AppGlassFilterIconButton(
          key: const Key('rated-movies-filter-trigger'),
          summary: ratedMovieFilterLabel(filterState, l10n),
          isActive: !filterIsDefault,
          onPressed: () => showMobileRatedMoviesFilterDrawer(
            context,
            current: filterState,
            onChanged: args.onApply,
          ),
        ),
        sortButton,
        AppGlassIconButton(
          key: const Key('rated-movies-dimension-manage'),
          tooltip: l10n.moviePageDimensionManage,
          icon: Icons.dashboard_customize_outlined,
          onPressed: () => showRatingDimensionsDialog(context, ref: ref),
        ),
      ],
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }
}

String _dimensionLabel(
  String value,
  List<RatingDimensionDto> dimensions, {
  required AppLocalizations l10n,
}) {
  if (value == 'total') {
    return l10n.moviePageDimensionTotal;
  }
  final dimensionId = int.tryParse(value.split(':').last);
  return dimensions
          .where((dimension) => dimension.id == dimensionId)
          .firstOrNull
          ?.name ??
      l10n.moviePageDimensionFallback;
}

/// 总分为已评维度的平均值，保留一位小数；列表接口已带 `my_score`，缺失时用维度分值兜底。
String? ratedTotalLabel(
  MovieListItemDto movie, {
  required AppLocalizations l10n,
}) {
  final score =
      movie.myScore ??
      (movie.myRatingValues.isEmpty
          ? null
          : movie.myRatingValues.values.reduce((a, b) => a + b) /
                movie.myRatingValues.length);
  return score == null
      ? null
      : l10n.moviePageTotalScore(score.toStringAsFixed(1));
}

bool ratedMovieFilterIsDefault(MovieFilterState filter) {
  return filter.status == MovieStatusFilter.all &&
      filter.collectionType == MovieCollectionTypeFilter.all &&
      filter.numberSource == MovieNumberSourceFilter.all;
}

MovieFilterState ratedMovieFilterReset(MovieFilterState filter) {
  return filter.copyWith(
    status: MovieStatusFilter.all,
    collectionType: MovieCollectionTypeFilter.all,
    numberSource: MovieNumberSourceFilter.all,
  );
}

String ratedMovieFilterLabel(MovieFilterState filter, AppLocalizations l10n) {
  final labels = <String>[
    if (filter.status != MovieStatusFilter.all) filter.status.labelWith(l10n),
    if (filter.collectionType != MovieCollectionTypeFilter.all)
      filter.collectionType.labelWith(l10n),
    if (filter.numberSource != MovieNumberSourceFilter.all)
      filter.numberSource.labelWith(l10n),
  ];
  return labels.isEmpty ? l10n.widgetMovieFilterAll : labels.join(' · ');
}

class RatedMovieFilterSections extends StatelessWidget {
  const RatedMovieFilterSections({
    super.key,
    required this.filterState,
    required this.onChanged,
  });

  final MovieFilterState filterState;
  final ValueChanged<MovieFilterState> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterOptionSection<MovieStatusFilter>(
          title: l10n.widgetMovieFilterStatusTitle,
          options: MovieStatusFilter.values,
          selectedValue: filterState.status,
          labelBuilder: (value) => value.labelWith(l10n),
          optionKeyBuilder: (value) =>
              Key('rated-movies-filter-status-${value.apiValue}'),
          onSelected: (value) => onChanged(filterState.copyWith(status: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<MovieCollectionTypeFilter>(
          title: l10n.widgetMovieFilterCollectionTypeTitle,
          options: MovieCollectionTypeFilter.values,
          selectedValue: filterState.collectionType,
          labelBuilder: (value) => value.labelWith(l10n),
          optionKeyBuilder: (value) =>
              Key('rated-movies-filter-collection-${value.apiValue}'),
          onSelected: (value) =>
              onChanged(filterState.copyWith(collectionType: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<MovieNumberSourceFilter>(
          title: l10n.widgetMovieFilterNumberSourceTitle,
          options: MovieNumberSourceFilter.values,
          selectedValue: filterState.numberSource,
          labelBuilder: (value) => value.labelWith(l10n),
          optionKeyBuilder: (value) =>
              Key('rated-movies-filter-number-source-${value.apiValue}'),
          onSelected: (value) =>
              onChanged(filterState.copyWith(numberSource: value)),
        ),
      ],
    );
  }
}

Future<void> showMobileRatedMoviesFilterDrawer(
  BuildContext context, {
  required MovieFilterState current,
  required ValueChanged<MovieFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-rated-movies-filter-drawer'),
    maxHeightFactor: 0.5,
    builder: (_) => AppMobileFilterDrawer<MovieFilterState>(
      current: current,
      initial: ratedMovieFilterReset(current),
      onChanged: onChanged,
      isDefault: ratedMovieFilterIsDefault,
      scrollViewKey: const Key('mobile-rated-movies-filter-scroll-view'),
      contentBuilder: (context, local, onApply) =>
          RatedMovieFilterSections(filterState: local, onChanged: onApply),
    ),
  );
}
