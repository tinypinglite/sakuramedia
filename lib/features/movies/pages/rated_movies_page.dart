import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_rating_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_rating_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/widgets/rating_dimensions_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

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
      mobile: mobile,
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:rated:list')
          : const PageStorageKey<String>('desktop:rated:list'),
      emptyMessage: l10n.moviePageEmptyNotRated,
      emptyBuilder: (context) => _RatedMoviesEmptyGuide(mobile: mobile),
      enableSelection: false,
      header: MovieSummaryListHeader(
        builder: (context, args) =>
            RatedMoviesHeader(args: args, isMobile: mobile),
      ),
      trailingLabelForMovie: (movie) =>
          ratedTotalLabel(movie, l10n: AppLocalizations.of(context)),
      onMovieTap: (context, movieNumber) => context.push(
        AppPaths.movieDetail(movieNumber, mobile: mobile),
        extra: mobile ? null : desktopRatingsPath,
      ),
    );
  }
}

class _RatedMoviesEmptyGuide extends ConsumerWidget {
  const _RatedMoviesEmptyGuide({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dimensions = ref.watch(ratingDimensionsProvider).value;
    final hasDimensions = dimensions?.isNotEmpty == true;
    final moviesPath = mobile ? mobileMoviesPath : desktopMoviesPath;

    return FeatureEmptyGuide(
      icon: Icons.star_outline_rounded,
      title: l10n.moviePageEmptyNotRated,
      description: l10n.moviePageRatedEmptyGuideDescription,
      highlights: <String>[
        l10n.moviePageRatedEmptyGuideHighlight1,
        l10n.moviePageRatedEmptyGuideHighlight2,
      ],
      actions: hasDimensions
          ? <Widget>[
              AppButton(
                label: l10n.moviePageRatedGoRateAction,
                variant: AppButtonVariant.primary,
                onPressed: () => context.go(moviesPath),
              ),
              AppButton(
                label: l10n.moviePageDimensionManage,
                variant: AppButtonVariant.tonal,
                onPressed: () => showRatingDimensionsDialog(context, ref: ref),
              ),
            ]
          : <Widget>[
              AppButton(
                label: l10n.moviePageRatedCreateDimensionAction,
                variant: AppButtonVariant.primary,
                onPressed: () => showRatingDimensionsDialog(context, ref: ref),
              ),
              AppButton(
                label: l10n.featureGuideGoMoviesAction,
                variant: AppButtonVariant.tonal,
                onPressed: () => context.go(moviesPath),
              ),
            ],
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
      selectedDirection: args.filterState.sortDirection,
      onSortChanged: (newValue, direction, _) {
        final value = newValue!;
        if (value == 'total') {
          args.onApply(
            args.filterState.copyWith(
              sortField: MovieSortField.myScore,
              dimensionSortId: null,
              sortDirection: direction,
            ),
          );
          return;
        }
        final dimensionId = int.tryParse(value.split(':').last);
        if (dimensionId != null) {
          args.onApply(
            args.filterState.copyWith(
              dimensionSortId: dimensionId,
              sortDirection: direction,
            ),
          );
        }
      },
      useDrawer: isMobile,
      glassGrouped: !isMobile,
    );

    if (!isMobile) {
      return AppGlassListHeader(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: context.appSpacing.sm,
          children: [
            AppGlassFilterPopoverPill(
              label: filterState.status == MovieStatusFilter.all
                  ? l10n.filterPillStatus
                  : filterState.status.labelWith(l10n),
              active: filterState.status != MovieStatusFilter.all,
              width: AppGlassPopover.compactWidth,
              contentBuilder: (context, close) =>
                  AppFilterOptionSection<MovieStatusFilter>(
                    title: l10n.widgetMovieFilterStatusTitle,
                    options: MovieStatusFilter.values,
                    selectedValue: filterState.status,
                    labelBuilder: (value) => value.labelWith(l10n),
                    onSelected: (value) {
                      args.onApply(filterState.copyWith(status: value));
                      close();
                    },
                  ),
            ),
            AppGlassFilterPopoverPill(
              label: filterState.collectionType == MovieCollectionTypeFilter.all
                  ? l10n.filterPillCollection
                  : filterState.collectionType.labelWith(l10n),
              active:
                  filterState.collectionType != MovieCollectionTypeFilter.all,
              width: AppGlassPopover.compactWidth,
              contentBuilder: (context, close) =>
                  AppFilterOptionSection<MovieCollectionTypeFilter>(
                    title: l10n.widgetMovieFilterCollectionTypeTitle,
                    options: MovieCollectionTypeFilter.values,
                    selectedValue: filterState.collectionType,
                    labelBuilder: (value) => value.labelWith(l10n),
                    onSelected: (value) {
                      args.onApply(filterState.copyWith(collectionType: value));
                      close();
                    },
                  ),
            ),
            AppGlassFilterPopoverPill(
              label: filterState.numberSource == MovieNumberSourceFilter.all
                  ? l10n.filterPillNumberSource
                  : filterState.numberSource.labelWith(l10n),
              active: filterState.numberSource != MovieNumberSourceFilter.all,
              width: AppGlassPopover.compactWidth,
              contentBuilder: (context, close) =>
                  AppFilterOptionSection<MovieNumberSourceFilter>(
                    title: l10n.widgetMovieFilterNumberSourceTitle,
                    options: MovieNumberSourceFilter.values,
                    selectedValue: filterState.numberSource,
                    labelBuilder: (value) => value.labelWith(l10n),
                    onSelected: (value) {
                      args.onApply(filterState.copyWith(numberSource: value));
                      close();
                    },
                  ),
            ),
            if (!filterIsDefault)
              AppTextButton(
                label: l10n.baseFilterReset,
                size: AppTextButtonSize.xSmall,
                onPressed: () =>
                    args.onApply(ratedMovieFilterReset(filterState)),
              ),
          ],
        ),
        trailingMeta: AppGlassHeaderMetaText(key: countKey, label: countLabel),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            sortButton,
            AppGlassHeaderButton(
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
          onSelected: (value) => onChanged(filterState.copyWith(status: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<MovieCollectionTypeFilter>(
          title: l10n.widgetMovieFilterCollectionTypeTitle,
          options: MovieCollectionTypeFilter.values,
          selectedValue: filterState.collectionType,
          labelBuilder: (value) => value.labelWith(l10n),
          onSelected: (value) =>
              onChanged(filterState.copyWith(collectionType: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<MovieNumberSourceFilter>(
          title: l10n.widgetMovieFilterNumberSourceTitle,
          options: MovieNumberSourceFilter.values,
          selectedValue: filterState.numberSource,
          labelBuilder: (value) => value.labelWith(l10n),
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
    maxHeightFactor: 0.5,
    builder: (_) => AppMobileFilterDrawer<MovieFilterState>(
      current: current,
      initial: ratedMovieFilterReset(current),
      onChanged: onChanged,
      isDefault: ratedMovieFilterIsDefault,
      contentBuilder: (context, local, onApply) =>
          RatedMovieFilterSections(filterState: local, onChanged: onApply),
    ),
  );
}
