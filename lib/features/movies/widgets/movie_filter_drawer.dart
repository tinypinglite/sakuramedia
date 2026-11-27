import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 弹出移动端影片筛选底部抽屉，内容与桌面玻璃筛选浮层共用 [MovieFilterSectionGroup]。
Future<void> showMobileMovieFilterDrawer(
  BuildContext context, {
  required MovieFilterState current,
  required ValueChanged<MovieFilterState> onChanged,
  Widget? tagSection,
  Widget Function(
    BuildContext context,
    MovieFilterState local,
    ValueChanged<MovieFilterState> onApply,
  )?
  mediaTagSectionBuilder,
  bool showActorAgeSection = true,
  ValueListenable<bool>? extraActive,
  VoidCallback? onResetExtra,
  List<MovieFilterYearOption>? yearOptions,
  bool isYearOptionsLoading = false,
  String? yearOptionsErrorMessage,
  VoidCallback? onYearOptionsRetry,
  MovieFilterState Function(MovieFilterState current)? resetBuilder,
  bool Function(MovieFilterState value)? isDefault,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-movies-filter-drawer'),
    maxHeightFactor: 0.6,
    builder: (sheetContext) => AppMobileFilterDrawer<MovieFilterState>(
      current: current,
      initial: resetBuilder?.call(current) ?? current.resetFilters(),
      onChanged: onChanged,
      isDefault: isDefault ?? (value) => !value.hasActiveFilters,
      extraActive: extraActive,
      onExtraReset: onResetExtra,
      scrollViewKey: const Key('mobile-movies-filter-scroll-view'),
      contentBuilder: (context, local, onApply) => MovieFilterSectionGroup(
        filterState: local,
        onChanged: onApply,
        tagSection: tagSection,
        mediaTagSection: mediaTagSectionBuilder?.call(context, local, onApply),
        showActorAgeSection: showActorAgeSection,
        yearOptions: yearOptions,
        isYearOptionsLoading: isYearOptionsLoading,
        yearOptionsErrorMessage: yearOptionsErrorMessage,
        onYearOptionsRetry: onYearOptionsRetry,
      ),
    ),
  );
}

/// 影片筛选状态的排序入口适配器；外层交互交给 [AppSortMenuButton]。
class MovieSortMenuButton extends ConsumerWidget {
  const MovieSortMenuButton({
    super.key,
    required this.filterState,
    required this.onChanged,
    this.useDrawer = false,
    this.glassGrouped = false,
    this.iconOnly = false,
    this.triggerKey,
    this.panelKey,
    this.drawerKey,
  });

  final MovieFilterState filterState;
  final ValueChanged<MovieFilterState> onChanged;
  final bool useDrawer;
  final bool glassGrouped;
  final bool iconOnly;
  final Key? triggerKey;
  final Key? panelKey;
  final Key? drawerKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    return AppSortMenuButton<MovieSortField>(
      fields: visibleMovieSortFields(statsEnabled: statsEnabled),
      selectedField: visibleMovieSortField(
        filterState.sortField,
        statsEnabled: statsEnabled,
      ),
      fieldLabelBuilder: (value) => value.labelWith(l10n),
      onFieldChanged: (value) => onChanged(
        filterState.copyWith(sortField: value!, dimensionSortId: null),
      ),
      selectedDirection: filterState.sortDirection,
      onDirectionChanged: (value) =>
          onChanged(filterState.copyWith(sortDirection: value)),
      useDrawer: useDrawer,
      glassGrouped: glassGrouped,
      iconOnly: iconOnly,
      triggerKey: triggerKey,
      panelKey: panelKey,
      drawerKey: drawerKey,
      fieldKeyBuilder: (value) => Key('movie-sort-field-${value.name}'),
      directionKeyBuilder: (value) => Key('movie-sort-direction-${value.name}'),
    );
  }
}
