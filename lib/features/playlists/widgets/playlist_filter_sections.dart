import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 弹出移动端播放列表影片筛选底部抽屉，内容与桌面浮层共用 [PlaylistFilterSectionGroup]。
Future<void> showMobilePlaylistFilterDrawer(
  BuildContext context, {
  required PlaylistFilterState current,
  required PlaylistFilterState initial,
  required ValueChanged<PlaylistFilterState> onChanged,
  required bool Function(PlaylistFilterState value) isDefault,
  Widget? tagSection,
  ValueListenable<bool>? extraActive,
  VoidCallback? onReset,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    maxHeightFactor: 0.6,
    builder: (sheetContext) => AppMobileFilterDrawer<PlaylistFilterState>(
      current: current,
      initial: initial,
      onChanged: onChanged,
      isDefault: isDefault,
      extraActive: extraActive,
      onReset: onReset,
      contentBuilder: (context, local, onApply) => PlaylistFilterSectionGroup(
        filterState: local,
        onChanged: onApply,
        tagSection: tagSection,
      ),
    ),
  );
}

/// 普通播放列表和智能播放列表共用的临时筛选面板。
class PlaylistFilterSectionGroup extends StatelessWidget {
  const PlaylistFilterSectionGroup({
    super.key,
    required this.filterState,
    required this.onChanged,
    this.tagSection,
  });

  final PlaylistFilterState filterState;
  final ValueChanged<PlaylistFilterState> onChanged;

  /// 目录标签选择分节；调用方没有标签选择能力时不渲染。
  final Widget? tagSection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: context.appSpacing.lg,
      children: [
        PlaylistMultiChoiceSection<MovieStatusFilter>(
          title: l10n.widgetMovieFilterStatusTitle,
          values: [
            for (final value in MovieStatusFilter.values)
              if (value != MovieStatusFilter.all) value,
          ],
          selected: filterState.statuses,
          matchMode: filterState.statusMatch,
          labelBuilder: (value) => value.labelWith(l10n),
          onChanged: (values) =>
              onChanged(filterState.copyWith(statuses: values)),
          onMatchModeChanged: (value) =>
              onChanged(filterState.copyWith(statusMatch: value)),
        ),
        PlaylistMultiChoiceSection<MovieWatchStatusFilter>(
          title: l10n.movieFilterWatchStatusTitle,
          values: [
            for (final value in MovieWatchStatusFilter.values)
              if (value != MovieWatchStatusFilter.all) value,
          ],
          selected: filterState.watchStatuses,
          matchMode: filterState.watchMatch,
          labelBuilder: (value) => value.labelWith(l10n),
          onChanged: (values) =>
              onChanged(filterState.copyWith(watchStatuses: values)),
          onMatchModeChanged: (value) =>
              onChanged(filterState.copyWith(watchMatch: value)),
        ),
        AppFilterOptionSection<MovieSubtitleStatusFilter>(
          title: l10n.movieFilterSubtitleStatusTitle,
          options: MovieSubtitleStatusFilter.values,
          selectedValue: filterState.subtitleStatus,
          labelBuilder: (value) => value.labelWith(l10n),
          onSelected: (value) =>
              onChanged(filterState.copyWith(subtitleStatus: value)),
        ),
        PlaylistMultiChoiceSection<PlaylistResolutionFilter>(
          title: l10n.playlistFilterResolution,
          values: PlaylistResolutionFilter.values,
          selected: filterState.resolutions,
          labelBuilder: (value) => value.label,
          onChanged: (values) =>
              onChanged(filterState.copyWith(resolutions: values)),
        ),
        MovieYearFilterSection(
          options: buildDefaultMovieFilterYearOptions(),
          selectedYears: filterState.years,
          isLoading: false,
          errorMessage: null,
          onRetry: null,
          onChanged: (value) => onChanged(filterState.copyWith(years: value)),
        ),
        ?tagSection,
        MediaTagFilterSection(
          mediaTagIds: filterState.mediaTagIds,
          mediaTagMatch: filterState.mediaTagMatch,
          onChanged: (ids, matchMode) => onChanged(
            filterState.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
          ),
        ),
      ],
    );
  }
}

/// 桌面端播放列表详情的多维单行筛选条（方案 A，严格零重复）。
class DesktopPlaylistFilterBar extends ConsumerWidget {
  const DesktopPlaylistFilterBar({
    super.key,
    required this.filterState,
    required this.onChanged,
    required this.tagSelectionScope,
    required this.hasTemporaryChanges,
    required this.onResetAll,
    this.savedFilterState = PlaylistFilterState.initial,
    this.savedTagIds = const <int>[],
    this.savedTagMatch = TagMatchMode.or,
  });

  final PlaylistFilterState filterState;
  final ValueChanged<PlaylistFilterState> onChanged;
  final TagSelectionScope tagSelectionScope;
  final bool hasTemporaryChanges;
  final VoidCallback onResetAll;
  final PlaylistFilterState savedFilterState;
  final List<int> savedTagIds;
  final TagMatchMode savedTagMatch;

  static bool _resolutionsChanged(
    PlaylistFilterState filterState,
    PlaylistFilterState savedFilterState,
  ) => !setEquals(filterState.resolutions, savedFilterState.resolutions);

  static bool _mediaTagsChanged(
    PlaylistFilterState filterState,
    PlaylistFilterState savedFilterState,
  ) =>
      !listEquals(filterState.mediaTagIds, savedFilterState.mediaTagIds) ||
      filterState.mediaTagMatch != savedFilterState.mediaTagMatch;

  static bool _subtitleStatusChanged(
    PlaylistFilterState filterState,
    PlaylistFilterState savedFilterState,
  ) => filterState.subtitleStatus != savedFilterState.subtitleStatus;

  static int _countMoreFilters(
    PlaylistFilterState filterState,
    PlaylistFilterState savedFilterState,
  ) {
    var count = 0;
    if (_subtitleStatusChanged(filterState, savedFilterState)) count += 1;
    if (_resolutionsChanged(filterState, savedFilterState)) count += 1;
    if (_mediaTagsChanged(filterState, savedFilterState)) count += 1;
    return count;
  }

  /// 构建「更多」中已生效条件的次级摘要条；无附加条件时返回 `null`。
  static Widget? buildSecondaryBar(
    BuildContext context, {
    required PlaylistFilterState filterState,
    required ValueChanged<PlaylistFilterState> onChanged,
    required bool hasTemporaryChanges,
    required VoidCallback onResetAll,
    PlaylistFilterState savedFilterState = PlaylistFilterState.initial,
  }) {
    final l10n = AppLocalizations.of(context);
    final chips = <AppGlassActiveFilterChip>[
      if (_subtitleStatusChanged(filterState, savedFilterState))
        AppGlassActiveFilterChip(
          label:
              '${l10n.movieFilterSubtitleStatusTitle}: ${filterState.subtitleStatus.labelWith(l10n)}',
          onRemove: () => onChanged(
            filterState.copyWith(
              subtitleStatus: savedFilterState.subtitleStatus,
            ),
          ),
        ),
      if (_resolutionsChanged(filterState, savedFilterState))
        AppGlassActiveFilterChip(
          label:
              '${l10n.playlistFilterResolution}: ${summarizePlaylistLabels([for (final v in filterState.resolutions) v.label], l10n)}',
          onRemove: () => onChanged(
            filterState.copyWith(resolutions: savedFilterState.resolutions),
          ),
        ),
      if (_mediaTagsChanged(filterState, savedFilterState))
        AppGlassActiveFilterChip(
          label: filterState.mediaTagIds.isEmpty
              ? '${l10n.movieMediaTagFilterTitle}: ${l10n.playlistFilterAll}'
              : l10n.moviePageMediaTagCount(filterState.mediaTagIds.length),
          onRemove: () => onChanged(
            filterState.copyWith(
              mediaTagIds: savedFilterState.mediaTagIds,
              mediaTagMatch: savedFilterState.mediaTagMatch,
            ),
          ),
        ),
    ];
    if (chips.isEmpty) return null;
    return AppGlassActiveFilterBar(
      chips: chips,
      onResetAll: hasTemporaryChanges ? onResetAll : null,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tagSelection = ref.watch(tagSelectionProvider(tagSelectionScope));
    final moreCount = _countMoreFilters(filterState, savedFilterState);
    final statusChanged =
        !setEquals(filterState.statuses, savedFilterState.statuses) ||
        filterState.statusMatch != savedFilterState.statusMatch;
    final watchChanged =
        !setEquals(filterState.watchStatuses, savedFilterState.watchStatuses) ||
        filterState.watchMatch != savedFilterState.watchMatch;
    final yearsChanged = !setEquals(filterState.years, savedFilterState.years);
    final tagsChanged =
        !listEquals(tagSelection.selectedTagIds, savedTagIds) ||
        tagSelection.matchMode != savedTagMatch;

    final statusLabel = filterState.statuses.isEmpty
        ? l10n.filterPillStatus
        : summarizePlaylistLabels([
            for (final v in filterState.statuses) v.labelWith(l10n),
          ], l10n);
    final watchLabel = filterState.watchStatuses.isEmpty
        ? l10n.filterPillWatchStatus
        : summarizePlaylistLabels([
            for (final v in filterState.watchStatuses) v.labelWith(l10n),
          ], l10n);

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing.sm,
      children: [
        AppGlassFilterPopoverPill(
          key: const Key('playlist-filter-pill-status'),
          label: statusLabel,
          active: statusChanged,
          width: AppGlassPopover.mediumWidth,
          showResetFooter: true,
          isDefault: !statusChanged,
          onReset: () => onChanged(
            filterState.copyWith(
              statuses: savedFilterState.statuses,
              statusMatch: savedFilterState.statusMatch,
            ),
          ),
          contentBuilder: (context, _) =>
              PlaylistMultiChoiceSection<MovieStatusFilter>(
                title: l10n.widgetMovieFilterStatusTitle,
                values: [
                  for (final value in MovieStatusFilter.values)
                    if (value != MovieStatusFilter.all) value,
                ],
                selected: filterState.statuses,
                matchMode: filterState.statusMatch,
                labelBuilder: (value) => value.labelWith(l10n),
                onChanged: (values) =>
                    onChanged(filterState.copyWith(statuses: values)),
                onMatchModeChanged: (value) =>
                    onChanged(filterState.copyWith(statusMatch: value)),
              ),
        ),
        AppGlassFilterPopoverPill(
          key: const Key('playlist-filter-pill-watch'),
          label: watchLabel,
          active: watchChanged,
          width: AppGlassPopover.mediumWidth,
          showResetFooter: true,
          isDefault: !watchChanged,
          onReset: () => onChanged(
            filterState.copyWith(
              watchStatuses: savedFilterState.watchStatuses,
              watchMatch: savedFilterState.watchMatch,
            ),
          ),
          contentBuilder: (context, _) =>
              PlaylistMultiChoiceSection<MovieWatchStatusFilter>(
                title: l10n.movieFilterWatchStatusTitle,
                values: [
                  for (final value in MovieWatchStatusFilter.values)
                    if (value != MovieWatchStatusFilter.all) value,
                ],
                selected: filterState.watchStatuses,
                matchMode: filterState.watchMatch,
                labelBuilder: (value) => value.labelWith(l10n),
                onChanged: (values) =>
                    onChanged(filterState.copyWith(watchStatuses: values)),
                onMatchModeChanged: (value) =>
                    onChanged(filterState.copyWith(watchMatch: value)),
              ),
        ),
        AppGlassFilterPopoverPill(
          key: const Key('playlist-filter-pill-year'),
          label: filterState.years.isEmpty
              ? l10n.filterPillYear
              : movieFilterYearsLabel(filterState.years, l10n),
          active: yearsChanged,
          width: AppGlassPopover.mediumWidth,
          scrollable: true,
          showResetFooter: true,
          isDefault: !yearsChanged,
          onReset: () =>
              onChanged(filterState.copyWith(years: savedFilterState.years)),
          contentBuilder: (context, _) => MovieYearFilterSection(
            options: buildDefaultMovieFilterYearOptions(),
            selectedYears: filterState.years,
            isLoading: false,
            errorMessage: null,
            onRetry: null,
            onChanged: (value) => onChanged(filterState.copyWith(years: value)),
          ),
        ),
        AppGlassFilterPopoverPill(
          key: const Key('playlist-filter-pill-tag'),
          label: tagSelection.hasSelection
              ? l10n.moviePageTagFilterCount(tagSelection.selectedCount)
              : l10n.widgetTagFilterTitle,
          active: tagsChanged,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          showResetFooter: savedTagIds.isNotEmpty,
          isDefault: !tagsChanged,
          onReset: () => ref
              .read(tagSelectionProvider(tagSelectionScope).notifier)
              .replaceSelection(savedTagIds, matchMode: savedTagMatch),
          contentBuilder: (context, _) =>
              TagFilterSection(scope: tagSelectionScope),
        ),
        AppGlassFilterPopoverPill(
          key: const Key('playlist-filter-pill-more'),
          icon: Icons.tune_rounded,
          label: l10n.filterPillMore,
          active: moreCount > 0,
          badgeCount: moreCount,
          width: AppGlassPopover.defaultWidth,
          scrollable: true,
          tooltip: l10n.baseFilterTooltip,
          showResetFooter: true,
          isDefault: moreCount == 0,
          onReset: () => onChanged(
            filterState.copyWith(
              subtitleStatus: savedFilterState.subtitleStatus,
              resolutions: savedFilterState.resolutions,
              mediaTagIds: savedFilterState.mediaTagIds,
              mediaTagMatch: savedFilterState.mediaTagMatch,
            ),
          ),
          contentBuilder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFilterOptionSection<MovieSubtitleStatusFilter>(
                title: l10n.movieFilterSubtitleStatusTitle,
                options: MovieSubtitleStatusFilter.values,
                selectedValue: filterState.subtitleStatus,
                labelBuilder: (value) => value.labelWith(l10n),
                onSelected: (value) =>
                    onChanged(filterState.copyWith(subtitleStatus: value)),
              ),
              SizedBox(height: spacing.lg),
              PlaylistMultiChoiceSection<PlaylistResolutionFilter>(
                title: l10n.playlistFilterResolution,
                values: PlaylistResolutionFilter.values,
                selected: filterState.resolutions,
                labelBuilder: (value) => value.label,
                onChanged: (values) =>
                    onChanged(filterState.copyWith(resolutions: values)),
              ),
              SizedBox(height: spacing.lg),
              MediaTagFilterSection(
                mediaTagIds: filterState.mediaTagIds,
                mediaTagMatch: filterState.mediaTagMatch,
                onChanged: (ids, matchMode) => onChanged(
                  filterState.copyWith(
                    mediaTagIds: ids,
                    mediaTagMatch: matchMode,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasTemporaryChanges && moreCount == 0)
          AppTextButton(
            label: l10n.baseFilterReset,
            size: AppTextButtonSize.xSmall,
            onPressed: onResetAll,
          ),
      ],
    );
  }
}

class PlaylistMultiChoiceSection<T> extends StatelessWidget {
  const PlaylistMultiChoiceSection({
    super.key,
    required this.title,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
    this.matchMode,
    this.onMatchModeChanged,
  });

  final String title;
  final List<T> values;
  final Set<T> selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<Set<T>> onChanged;
  final TagMatchMode? matchMode;
  final ValueChanged<TagMatchMode>? onMatchModeChanged;

  void _toggle(T value) {
    final next = Set<T>.of(selected);
    if (!next.remove(value)) next.add(value);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final canChangeMatchMode =
        selected.length > 1 && matchMode != null && onMatchModeChanged != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.sm,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: context.appText.captionMid)),
            if (canChangeMatchMode)
              AppTagMatchModeToggle(
                matchMode: matchMode!,
                onChanged: onMatchModeChanged!,
              ),
          ],
        ),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: [
            AppFilterChip(
              label: l10n.playlistFilterAll,
              selected: selected.isEmpty,
              onPressed: selected.isEmpty ? null : () => onChanged(<T>{}),
            ),
            for (final value in values)
              AppFilterChip(
                label: labelBuilder(value),
                selected: selected.contains(value),
                onPressed: () => _toggle(value),
              ),
          ],
        ),
      ],
    );
  }
}
