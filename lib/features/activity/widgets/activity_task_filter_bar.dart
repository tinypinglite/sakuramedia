import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 「任务历史」筛选与排序栏：快捷状态胶囊 + 任务类型/来源浮层（移动抽屉） + 排序。
class ActivityTaskFilterBar extends ConsumerWidget {
  const ActivityTaskFilterBar({super.key});

  static const states = ['running', 'completed', 'failed', 'cancelled'];
  static const triggerTypes = [
    'scheduled',
    'manual',
    'startup',
    'internal',
    'plugin',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(
      activityCenterProvider.select((v) {
        final s = v.value;
        return (
          filter: s?.taskFilter ?? ActivityTaskFilterState.initial,
          taskKeyLabels: s?.knownTaskKeyLabels ?? const <String, String>{},
          totalCount: s?.taskPaged.total,
        );
      }),
    );
    final filter = view.filter;
    final taskKeyLabels = view.taskKeyLabels;
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final fullSummary = _summary(filter, taskKeyLabels, l10n);
    void apply(ActivityTaskFilterState next) =>
        ref.read(activityCenterProvider.notifier).applyTaskFilter(next);

    if (AppPlatformScope.maybeOf(context) == AppPlatform.mobile) {
      final statePills = _QuickStateFilterStrip(
        selectedState: filter.state,
        totalCount: !filter.hasActiveFilters ? view.totalCount : null,
        onSelected: (state) => apply(filter.copyWith(state: state)),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppMobileListHeader(
            leading: AppMobileHeaderText(countLabel: fullSummary),
            actions: [
              AppGlassFilterIconButton(
                key: const Key('mobile-activity-task-filter-button'),
                summary: fullSummary,
                isActive: filter.hasActiveFilters,
                onPressed: () => _openMobileFilterDrawer(
                  context,
                  current: filter,
                  taskKeyLabels: taskKeyLabels,
                  onChanged: apply,
                ),
              ),
              _sortButton(
                context,
                filter: filter,
                onChanged: apply,
                mobile: true,
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: statePills,
          ),
        ],
      );
    }

    final taskKeyOptions = <String?>[
      null,
      ...{...taskKeyLabels.keys, ?filter.taskKey},
    ];
    final triggerOptions = <String?>[
      null,
      ...{...triggerTypes, ?filter.triggerType},
    ];

    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: spacing.sm,
        children: [
          AppGlassSegmentedStrip<String?>(
            items: <AppSegmentedItem<String?>>[
              AppSegmentedItem(
                key: const Key('activity-filter-state-all'),
                value: null,
                label: l10n.activityAll,
              ),
              AppSegmentedItem(
                key: const Key('activity-filter-state-running'),
                value: 'running',
                label: l10n.activityTaskStateRunning,
              ),
              AppSegmentedItem(
                key: const Key('activity-filter-state-completed'),
                value: 'completed',
                label: l10n.activityTaskStateCompleted,
              ),
              AppSegmentedItem(
                key: const Key('activity-filter-state-failed'),
                value: 'failed',
                label: l10n.activityTaskStateFailed,
              ),
              AppSegmentedItem(
                key: const Key('activity-filter-state-cancelled'),
                value: 'cancelled',
                label: l10n.activityTaskStateCancelled,
              ),
            ],
            selected: filter.state,
            onChanged: (state) => apply(filter.copyWith(state: state)),
          ),
          AppGlassFilterPopoverPill(
            label: filter.taskKey == null
                ? l10n.activityTaskTypeLabel
                : (taskKeyLabels[filter.taskKey] ?? filter.taskKey!),
            active: filter.taskKey != null,
            width: AppGlassPopover.mediumWidth,
            scrollable: true,
            contentBuilder: (context, close) => AppFilterOptionSection<String?>(
              title: l10n.activityTaskTypeLabel,
              options: taskKeyOptions,
              selectedValue: filter.taskKey,
              labelBuilder: (value) => value == null
                  ? l10n.activityFilterAllTaskTypes
                  : (taskKeyLabels[value] ?? value),
              onSelected: (value) {
                apply(filter.copyWith(taskKey: value));
                close();
              },
            ),
          ),
          AppGlassFilterPopoverPill(
            label: filter.triggerType == null
                ? l10n.activityTaskTriggerLabel
                : activityTriggerTypeLabel(filter.triggerType!, l10n),
            active: filter.triggerType != null,
            width: AppGlassPopover.compactWidth,
            contentBuilder: (context, close) => AppFilterOptionSection<String?>(
              title: l10n.activityTaskTriggerLabel,
              options: triggerOptions,
              selectedValue: filter.triggerType,
              labelBuilder: (value) => value == null
                  ? l10n.activityAll
                  : activityTriggerTypeLabel(value, l10n),
              onSelected: (value) {
                apply(filter.copyWith(triggerType: value));
                close();
              },
            ),
          ),
          if (filter.hasActiveFilters)
            AppTextButton(
              label: l10n.baseFilterReset,
              size: AppTextButtonSize.xSmall,
              onPressed: () => apply(filter.resetFilters()),
            ),
        ],
      ),
      trailingMeta: view.totalCount != null
          ? AppGlassHeaderMetaText(
              label: l10n.activityHistoryGroupCount(view.totalCount!),
            )
          : null,
      trailing: AppGlassHeaderGroup(
        children: [
          _sortButton(context, filter: filter, onChanged: apply, mobile: false),
        ],
      ),
    );
  }

  Widget _sortButton(
    BuildContext context, {
    required ActivityTaskFilterState filter,
    required ValueChanged<ActivityTaskFilterState> onChanged,
    required bool mobile,
  }) {
    return AppSortMenuButton<ActivityTaskSortField>(
      fields: ActivityTaskSortField.values,
      selectedField: filter.sortField,
      fieldLabelBuilder: (v) => v.label(AppLocalizations.of(context)),
      selectedDirection: filter.sortDirection,
      onSortChanged: (field, direction, _) => onChanged(
        filter.copyWith(sortField: field!, sortDirection: direction),
      ),
      useDrawer: mobile,
      glassGrouped: !mobile,
    );
  }

  Future<void> _openMobileFilterDrawer(
    BuildContext context, {
    required ActivityTaskFilterState current,
    required Map<String, String> taskKeyLabels,
    required ValueChanged<ActivityTaskFilterState> onChanged,
  }) {
    return showAppBottomDrawer<void>(
      context: context,
      drawerKey: const Key('mobile-activity-task-filter-drawer'),
      maxHeightFactor: 0.68,
      builder: (_) => AppMobileFilterDrawer<ActivityTaskFilterState>(
        current: current,
        initial: current.resetFilters(),
        onChanged: onChanged,
        isDefault: (v) => !v.hasActiveFilters,
        contentBuilder: (context, local, onApply) {
          final l10n = AppLocalizations.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.activityTaskFilterTitle,
                style: context.appText.subtitle,
              ),
              SizedBox(height: context.appSpacing.lg),
              ..._buildFilterSections(
                context,
                filter: local,
                taskKeyLabels: taskKeyLabels,
                allTriggersLabel: l10n.activityFilterAllTriggers,
                onChanged: onApply,
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildFilterSections(
    BuildContext context, {
    required ActivityTaskFilterState filter,
    required Map<String, String> taskKeyLabels,
    required String allTriggersLabel,
    required ValueChanged<ActivityTaskFilterState> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    final stateOptions = {...states, ?filter.state};
    final taskKeyOptions = {...taskKeyLabels.keys, ?filter.taskKey};
    final triggerOptions = {...triggerTypes, ?filter.triggerType};

    return [
      AppFilterChoiceSection<String?>(
        title: l10n.activityTaskStateLabel,
        items: [
          AppSegmentedItem(value: null, label: l10n.activityFilterAllStates),
          for (final value in stateOptions)
            AppSegmentedItem(
              value: value,
              label: activityTaskStateLabel(value, l10n),
            ),
        ],
        selected: filter.state,
        onChanged: (value) => onChanged(filter.copyWith(state: value)),
      ),
      SizedBox(height: context.appSpacing.lg),
      AppFilterChoiceSection<String?>(
        title: l10n.activityTaskTypeLabel,
        items: [
          AppSegmentedItem(value: null, label: l10n.activityFilterAllTaskTypes),
          for (final value in taskKeyOptions)
            AppSegmentedItem(
              value: value,
              label: taskKeyLabels[value] ?? value,
            ),
        ],
        selected: filter.taskKey,
        onChanged: (value) => onChanged(filter.copyWith(taskKey: value)),
      ),
      SizedBox(height: context.appSpacing.lg),
      AppFilterChoiceSection<String?>(
        title: l10n.activityTaskTriggerLabel,
        items: [
          AppSegmentedItem(value: null, label: allTriggersLabel),
          for (final value in triggerOptions)
            AppSegmentedItem(
              value: value,
              label: activityTriggerTypeLabel(value, l10n),
            ),
        ],
        selected: filter.triggerType,
        onChanged: (value) => onChanged(filter.copyWith(triggerType: value)),
      ),
    ];
  }

  String _summary(
    ActivityTaskFilterState filter,
    Map<String, String> taskKeyLabels,
    AppLocalizations l10n,
  ) {
    final parts = [
      if (filter.state != null) activityTaskStateLabel(filter.state!, l10n),
      if (filter.taskKey != null)
        taskKeyLabels[filter.taskKey] ?? filter.taskKey!,
      if (filter.triggerType != null)
        activityTriggerTypeLabel(filter.triggerType!, l10n),
    ];
    return parts.isEmpty ? l10n.activityFilterAllTasks : parts.join(' · ');
  }
}

class _QuickStateFilterStrip extends StatelessWidget {
  const _QuickStateFilterStrip({
    required this.selectedState,
    required this.totalCount,
    required this.onSelected,
  });

  final String? selectedState;
  final int? totalCount;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final items = <(String?, String, int?)>[
      (null, l10n.activityAll, totalCount),
      ('running', l10n.activityTaskStateRunning, null),
      ('completed', l10n.activityTaskStateCompleted, null),
      ('failed', l10n.activityTaskStateFailed, null),
      ('cancelled', l10n.activityTaskStateCancelled, null),
    ];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(width: spacing.sm),
          Builder(
            builder: (context) {
              final (value, label, count) = items[i];
              final selected = selectedState == value;
              final tone = selected
                  ? (value == 'failed'
                        ? AppPillTone.error
                        : AppPillTone.primary)
                  : AppPillTone.neutral;
              return AppPillButton(
                key: Key('activity-filter-state-${value ?? 'all'}'),
                label: label,
                tone: tone,
                size: AppPillSize.prominent,
                emphasis: selected
                    ? AppPillEmphasis.semibold
                    : AppPillEmphasis.regular,
                isSelected: selected,
                trailing: count != null && count > 0
                    ? Text(
                        '$count',
                        style: context.appText.captionMuted.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : null,
                onTap: () => onSelected(value),
              );
            },
          ),
        ],
      ],
    );
  }
}
