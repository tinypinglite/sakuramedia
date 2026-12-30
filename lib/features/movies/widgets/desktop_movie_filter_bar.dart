import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

typedef DesktopMovieYearConfig = ({
  List<MovieFilterYearOption>? options,
  bool hasLoaded,
  bool isLoading,
  String? errorMessage,
  VoidCallback? onRetry,
  VoidCallback? onOpened,
});

/// 桌面端影片列表的多维单行筛选条（方案 A）。
///
/// 高频维度拆成独立胶囊直达，低频维度统一收进「更多」且严格零重复；
/// 仅当「更多」里有条件生效时，通过 [buildSecondaryBar] 在下方轻展示可清除摘要条。
class DesktopMovieFilterBar extends ConsumerWidget {
  const DesktopMovieFilterBar({
    super.key,
    required this.filterState,
    required this.onChanged,
    this.onResetAll,
    this.tagSelectionScope,
    this.tagSelectorConfig,
    this.showActorAgeSection = true,
    this.showMediaTagSection = false,
    this.yearConfig,
    this.compact = false,
    this.defaultCollectionType = MovieCollectionTypeFilter.single,
  });

  final MovieFilterState filterState;
  final ValueChanged<MovieFilterState> onChanged;
  final VoidCallback? onResetAll;
  final TagSelectionScope? tagSelectionScope;
  final TagSelectorConfig? tagSelectorConfig;
  final bool showActorAgeSection;
  final bool showMediaTagSection;
  final DesktopMovieYearConfig? yearConfig;

  /// 搜索结果等右侧空间受限场景：只外露「状态 / 观看 / 更多」，其余收进「更多」。
  final bool compact;
  final MovieCollectionTypeFilter defaultCollectionType;

  static int countMoreFilters({
    required MovieFilterState filterState,
    required bool statsEnabled,
    required bool compact,
    required bool showActorAgeSection,
    required bool showMediaTagSection,
    MovieCollectionTypeFilter defaultCollectionType =
        MovieCollectionTypeFilter.single,
  }) {
    var count = 0;
    if (compact &&
        filterState.status == MovieStatusFilter.playable &&
        filterState.resolution != null) {
      count += 1;
    }
    if (compact && filterState.years.isNotEmpty) {
      count += 1;
    }
    if (filterState.subtitleStatus != MovieSubtitleStatusFilter.all) {
      count += 1;
    }
    if (filterState.collectionType != defaultCollectionType) {
      count += 1;
    }
    if (filterState.numberSource != MovieNumberSourceFilter.all) {
      count += 1;
    }
    if (statsEnabled && filterState.hasInteractionRange) {
      count += 1;
    }
    if (showActorAgeSection && filterState.hasActorAgeRange) {
      count += 1;
    }
    if (showMediaTagSection && filterState.mediaTagIds.isNotEmpty) {
      count += 1;
    }
    if (filterState.libraryId != null) {
      count += 1;
    }
    return count;
  }

  /// 构建「更多」里生效条件的次级摘要条；无附加条件时返回 `null`。
  static Widget? buildSecondaryBar(
    BuildContext context,
    WidgetRef ref, {
    required MovieFilterState filterState,
    required ValueChanged<MovieFilterState> onChanged,
    required VoidCallback onResetAll,
    bool compact = false,
    bool showActorAgeSection = true,
    bool showMediaTagSection = false,
    MovieCollectionTypeFilter defaultCollectionType =
        MovieCollectionTypeFilter.single,
  }) {
    final l10n = AppLocalizations.of(context);
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final libraries = movieFilterLibraries(ref);
    String? activeLibraryName;
    if (filterState.libraryId != null) {
      for (final lib in libraries) {
        if (lib.id == filterState.libraryId) {
          activeLibraryName = lib.name;
          break;
        }
      }
    }
    final chips = <AppGlassActiveFilterChip>[
      if (filterState.libraryId != null)
        AppGlassActiveFilterChip(
          label:
              '${l10n.filterPillLibrary}: ${activeLibraryName ?? '#${filterState.libraryId}'}',
          onRemove: () => onChanged(filterState.copyWith(libraryId: null)),
        ),
      if (compact &&
          filterState.status == MovieStatusFilter.playable &&
          filterState.resolution != null)
        AppGlassActiveFilterChip(
          label:
              '${l10n.widgetMovieFilterResolutionTitle}: ${filterState.resolution!.label}',
          onRemove: () => onChanged(filterState.copyWith(resolution: null)),
        ),
      if (compact && filterState.years.isNotEmpty)
        AppGlassActiveFilterChip(
          label:
              '${l10n.filterPillYear}: ${movieFilterYearsLabel(filterState.years, l10n)}',
          onRemove: () => onChanged(filterState.copyWith(years: const <int>{})),
        ),
      if (filterState.subtitleStatus != MovieSubtitleStatusFilter.all)
        AppGlassActiveFilterChip(
          label:
              '${l10n.movieFilterSubtitleStatusTitle}: ${filterState.subtitleStatus.labelWith(l10n)}',
          onRemove: () => onChanged(
            filterState.copyWith(subtitleStatus: MovieSubtitleStatusFilter.all),
          ),
        ),
      if (filterState.collectionType != defaultCollectionType)
        AppGlassActiveFilterChip(
          label:
              '${l10n.widgetMovieFilterCollectionTypeTitle}: ${filterState.collectionType.labelWith(l10n)}',
          onRemove: () => onChanged(
            filterState.copyWith(collectionType: defaultCollectionType),
          ),
        ),
      if (filterState.numberSource != MovieNumberSourceFilter.all)
        AppGlassActiveFilterChip(
          label: filterState.numberSource.labelWith(l10n),
          onRemove: () => onChanged(
            filterState.copyWith(numberSource: MovieNumberSourceFilter.all),
          ),
        ),
      if (statsEnabled && filterState.hasInteractionRange)
        AppGlassActiveFilterChip(
          label: filterState.interaction.localizedSummaryLabel(l10n),
          onRemove: () => onChanged(
            filterState.copyWith(interaction: MovieInteractionFilter.initial),
          ),
        ),
      if (showActorAgeSection && filterState.hasActorAgeRange)
        AppGlassActiveFilterChip(
          label:
              '${l10n.widgetMovieFilterActorAgeTitle}: ${movieActorAgeRangeLabel(filterState.actorAgeMin, filterState.actorAgeMax, l10n)}',
          onRemove: () => onChanged(
            filterState.copyWith(actorAgeMin: null, actorAgeMax: null),
          ),
        ),
      if (showMediaTagSection && filterState.mediaTagIds.isNotEmpty)
        AppGlassActiveFilterChip(
          label: l10n.moviePageMediaTagCount(filterState.mediaTagIds.length),
          onRemove: () => onChanged(
            filterState.copyWith(
              mediaTagIds: const <int>[],
              mediaTagMatch: TagMatchMode.or,
            ),
          ),
        ),
    ];
    if (chips.isEmpty) {
      return null;
    }
    return AppGlassActiveFilterBar(chips: chips, onResetAll: onResetAll);
  }

  bool get _shouldShowYearSection {
    final config = yearConfig;
    if (config == null) return true;
    final options = config.options;
    return options == null ||
        options.isNotEmpty ||
        !config.hasLoaded ||
        config.isLoading ||
        config.errorMessage != null ||
        filterState.years.isNotEmpty;
  }

  void _resetMoreFilters(bool statsEnabled) {
    onChanged(
      filterState.copyWith(
        resolution: compact ? null : filterState.resolution,
        years: compact ? const <int>{} : filterState.years,
        subtitleStatus: MovieSubtitleStatusFilter.all,
        collectionType: defaultCollectionType,
        numberSource: MovieNumberSourceFilter.all,
        interaction: statsEnabled
            ? MovieInteractionFilter.initial
            : filterState.interaction,
        actorAgeMin: showActorAgeSection ? null : filterState.actorAgeMin,
        actorAgeMax: showActorAgeSection ? null : filterState.actorAgeMax,
        mediaTagIds: showMediaTagSection
            ? const <int>[]
            : filterState.mediaTagIds,
        mediaTagMatch: showMediaTagSection
            ? TagMatchMode.or
            : filterState.mediaTagMatch,
        libraryId: null,
      ),
    );
  }

  void _handleResetAll(WidgetRef ref) {
    if (onResetAll != null) {
      onResetAll!();
      return;
    }
    onChanged(
      filterState.resetFilters().copyWith(
        collectionType: defaultCollectionType,
      ),
    );
    final scope = tagSelectionScope;
    if (scope != null) {
      ref.read(tagSelectionProvider(scope).notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final tagScope = !compact ? tagSelectionScope : null;
    final tagSelection = tagScope == null
        ? null
        : ref.watch(tagSelectionProvider(tagScope));

    final moreCount = countMoreFilters(
      filterState: filterState,
      statsEnabled: statsEnabled,
      compact: compact,
      showActorAgeSection: showActorAgeSection,
      showMediaTagSection: showMediaTagSection,
      defaultCollectionType: defaultCollectionType,
    );
    final hasAnyActive =
        filterState.status != MovieStatusFilter.all ||
        filterState.watchStatus != MovieWatchStatusFilter.all ||
        filterState.resolution != null ||
        filterState.years.isNotEmpty ||
        moreCount > 0 ||
        (tagSelection?.hasSelection ?? false);

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing.sm,
      children: [
        AppGlassFilterPopoverPill(
          key: const Key('movies-filter-pill-status'),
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
                  onChanged(filterState.copyWith(status: value));
                  close();
                },
              ),
        ),
        if (!compact && filterState.status == MovieStatusFilter.playable)
          AppGlassFilterPopoverPill(
            key: const Key('movies-filter-pill-resolution'),
            label:
                filterState.resolution?.label ??
                l10n.widgetMovieFilterResolutionTitle,
            active: filterState.resolution != null,
            width: AppGlassPopover.compactWidth,
            contentBuilder: (context, close) =>
                AppFilterOptionSection<PlaylistResolutionFilter?>(
                  title: l10n.widgetMovieFilterResolutionTitle,
                  options: const [null, ...PlaylistResolutionFilter.values],
                  selectedValue: filterState.resolution,
                  labelBuilder: (value) =>
                      value?.label ?? l10n.widgetMovieFilterAll,
                  onSelected: (value) {
                    onChanged(filterState.copyWith(resolution: value));
                    close();
                  },
                ),
          ),
        AppGlassFilterPopoverPill(
          key: const Key('movies-filter-pill-watch'),
          label: filterState.watchStatus == MovieWatchStatusFilter.all
              ? l10n.filterPillWatchStatus
              : filterState.watchStatus.labelWith(l10n),
          active: filterState.watchStatus != MovieWatchStatusFilter.all,
          width: AppGlassPopover.compactWidth,
          contentBuilder: (context, close) =>
              AppFilterOptionSection<MovieWatchStatusFilter>(
                title: l10n.movieFilterWatchStatusTitle,
                options: MovieWatchStatusFilter.values,
                selectedValue: filterState.watchStatus,
                labelBuilder: (value) => value.labelWith(l10n),
                onSelected: (value) {
                  onChanged(filterState.copyWith(watchStatus: value));
                  close();
                },
              ),
        ),
        if (!compact && _shouldShowYearSection)
          AppGlassFilterPopoverPill(
            key: const Key('movies-filter-pill-year'),
            label: filterState.years.isEmpty
                ? l10n.filterPillYear
                : movieFilterYearsLabel(filterState.years, l10n),
            active: filterState.years.isNotEmpty,
            width: AppGlassPopover.mediumWidth,
            scrollable: true,
            onOpened: yearConfig?.onOpened,
            showResetFooter: true,
            isDefault: filterState.years.isEmpty,
            onReset: () =>
                onChanged(filterState.copyWith(years: const <int>{})),
            contentBuilder: (context, _) => MovieYearFilterSection(
              options:
                  yearConfig?.options ?? buildDefaultMovieFilterYearOptions(),
              selectedYears: filterState.years,
              isLoading:
                  (yearConfig?.isLoading ?? false) ||
                  (yearConfig != null &&
                      !yearConfig!.hasLoaded &&
                      yearConfig!.errorMessage == null &&
                      (yearConfig!.options?.isEmpty ?? false)),
              errorMessage: yearConfig?.errorMessage,
              onRetry: yearConfig?.onRetry,
              onChanged: (value) =>
                  onChanged(filterState.copyWith(years: value)),
            ),
          ),
        if (tagScope != null)
          AppGlassFilterPopoverPill(
            key: const Key('movies-filter-pill-tag'),
            label: tagSelection!.hasSelection
                ? l10n.moviePageTagFilterCount(tagSelection.selectedCount)
                : l10n.widgetTagFilterTitle,
            active: tagSelection.hasSelection,
            width: AppGlassPopover.defaultWidth,
            scrollable: true,
            contentBuilder: (context, _) => tagSelectorConfig == null
                ? TagFilterSection(scope: tagScope)
                : TagSelectorPanel(
                    scope: tagScope,
                    title: l10n.widgetTagFilterTitle,
                    config: tagSelectorConfig!,
                  ),
          ),
        AppGlassFilterPopoverPill(
          key: const Key('movies-filter-pill-more'),
          icon: Icons.tune_rounded,
          label: l10n.filterPillMore,
          active: moreCount > 0,
          badgeCount: moreCount,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          tooltip: l10n.baseFilterTooltip,
          onOpened: compact ? yearConfig?.onOpened : null,
          showResetFooter: true,
          isDefault: moreCount == 0,
          onReset: () => _resetMoreFilters(statsEnabled),
          contentBuilder: (context, _) =>
              _buildMorePanel(context, ref, statsEnabled),
        ),
        if (hasAnyActive && moreCount == 0)
          AppTextButton(
            key: const Key('movies-filter-reset-inline'),
            label: l10n.baseFilterReset,
            size: AppTextButtonSize.xSmall,
            onPressed: () => _handleResetAll(ref),
          ),
      ],
    );
  }

  Widget _buildMorePanel(
    BuildContext context,
    WidgetRef ref,
    bool statsEnabled,
  ) {
    final l10n = AppLocalizations.of(context);
    final sections = <Widget>[
      ?buildMovieLibraryFilterSection(
        context,
        ref,
        selectedLibraryId: filterState.libraryId,
        onSelected: (value) =>
            onChanged(filterState.copyWith(libraryId: value)),
      ),
      if (compact)
        AppFilterOptionSection<PlaylistResolutionFilter?>(
          title: l10n.widgetMovieFilterResolutionTitle,
          options: const [null, ...PlaylistResolutionFilter.values],
          selectedValue: filterState.resolution,
          labelBuilder: (value) => value?.label ?? l10n.widgetMovieFilterAll,
          enabled: filterState.status == MovieStatusFilter.playable,
          onSelected: (value) =>
              onChanged(filterState.copyWith(resolution: value)),
        ),
      AppFilterOptionSection<MovieSubtitleStatusFilter>(
        title: l10n.movieFilterSubtitleStatusTitle,
        options: MovieSubtitleStatusFilter.values,
        selectedValue: filterState.subtitleStatus,
        labelBuilder: (value) => value.labelWith(l10n),
        onSelected: (value) =>
            onChanged(filterState.copyWith(subtitleStatus: value)),
      ),
      AppFilterOptionSection<MovieCollectionTypeFilter>(
        title: l10n.widgetMovieFilterCollectionTypeTitle,
        options: MovieCollectionTypeFilter.values,
        selectedValue: filterState.collectionType,
        labelBuilder: (value) => value.labelWith(l10n),
        onSelected: (value) =>
            onChanged(filterState.copyWith(collectionType: value)),
      ),
      AppFilterOptionSection<MovieNumberSourceFilter>(
        title: l10n.widgetMovieFilterNumberSourceTitle,
        options: MovieNumberSourceFilter.values,
        selectedValue: filterState.numberSource,
        labelBuilder: (value) => value.labelWith(l10n),
        onSelected: (value) =>
            onChanged(filterState.copyWith(numberSource: value)),
      ),
      if (statsEnabled)
        MovieInteractionRangeFilterSectionGroup(
          filter: filterState.interaction,
          onChanged: (interaction) =>
              onChanged(filterState.copyWith(interaction: interaction)),
        ),
      if (showActorAgeSection)
        MovieActorAgeRangeFilterSection(
          actorAgeMin: filterState.actorAgeMin,
          actorAgeMax: filterState.actorAgeMax,
          onChanged: (range) => onChanged(
            filterState.copyWith(actorAgeMin: range.$1, actorAgeMax: range.$2),
          ),
        ),
      if (compact && _shouldShowYearSection)
        MovieYearFilterSection(
          options: yearConfig?.options ?? buildDefaultMovieFilterYearOptions(),
          selectedYears: filterState.years,
          isLoading: yearConfig?.isLoading ?? false,
          errorMessage: yearConfig?.errorMessage,
          onRetry: yearConfig?.onRetry,
          onChanged: (value) => onChanged(filterState.copyWith(years: value)),
        ),
      if (showMediaTagSection)
        MediaTagFilterSection(
          mediaTagIds: filterState.mediaTagIds,
          mediaTagMatch: filterState.mediaTagMatch,
          onChanged: (ids, matchMode) => onChanged(
            filterState.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
          ),
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) SizedBox(height: context.appSpacing.lg),
          sections[i],
        ],
      ],
    );
  }
}
