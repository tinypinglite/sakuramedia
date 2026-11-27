import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 「任务历史」筛选与排序栏：桌面端用浮层，移动端用底部抽屉。
class ActivityTaskFilterBar extends ConsumerWidget {
  const ActivityTaskFilterBar({super.key});

  static const states = ['running', 'completed', 'failed'];
  static const triggerTypes = [
    'scheduled',
    'manual',
    'startup',
    'internal',
    'plugin',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(
      activityCenterProvider.select(
        (v) => v.value?.taskFilter ?? ActivityTaskFilterState.initial,
      ),
    );
    final taskKeyLabels = ref.watch(
      activityCenterProvider.select(
        (v) => v.value?.knownTaskKeyLabels ?? const <String, String>{},
      ),
    );
    final l10n = AppLocalizations.of(context);
    final summary = _summary(filter, taskKeyLabels, l10n);
    void apply(ActivityTaskFilterState next) =>
        ref.read(activityCenterProvider.notifier).applyTaskFilter(next);

    if (AppPlatformScope.maybeOf(context) == AppPlatform.mobile) {
      return AppMobileListHeader(
        leading: AppMobileHeaderText(
          title: l10n.activityTaskRunHistoryTitle,
          countLabel: summary,
        ),
        actions: [
          AppGlassFilterIconButton(
            key: const Key('mobile-activity-task-filter-button'),
            summary: summary,
            isActive: filter.hasActiveFilters,
            onPressed: () => _openMobileFilterDrawer(
              context,
              current: filter,
              taskKeyLabels: taskKeyLabels,
              onChanged: apply,
            ),
          ),
          _sortButton(context, filter: filter, onChanged: apply, mobile: true),
        ],
      );
    }

    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        panelKey: const Key('activity-task-filter-panel'),
        scrollable: true,
        isDefault: !filter.hasActiveFilters,
        onReset: () => apply(filter.resetFilters()),
        resetKey: const Key('activity-task-filter-reset'),
        triggerKey: const Key('activity-task-filter-trigger'),
        label: summary,
        tooltip: l10n.activityTaskFilterTitle,
        panelBuilder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _buildFilterSections(
            context,
            keyPrefix: 'activity-task',
            filter: filter,
            taskKeyLabels: taskKeyLabels,
            allTriggersLabel: l10n.activityAll,
            onChanged: apply,
          ),
        ),
      ),
      trailing: _sortButton(
        context,
        filter: filter,
        onChanged: apply,
        mobile: false,
      ),
    );
  }

  Widget _sortButton(
    BuildContext context, {
    required ActivityTaskFilterState filter,
    required ValueChanged<ActivityTaskFilterState> onChanged,
    required bool mobile,
  }) {
    final prefix = mobile ? 'mobile-activity-task' : 'activity-task';
    return AppSortMenuButton<ActivityTaskSortField>(
      fields: ActivityTaskSortField.values,
      selectedField: filter.sortField,
      fieldLabelBuilder: (v) => v.label(AppLocalizations.of(context)),
      onFieldChanged: (v) => onChanged(filter.copyWith(sortField: v!)),
      selectedDirection: filter.sortDirection,
      onDirectionChanged: (v) => onChanged(filter.copyWith(sortDirection: v)),
      useDrawer: mobile,
      iconOnly: mobile,
      triggerKey: Key('$prefix-sort-trigger'),
      panelKey: mobile ? null : Key('$prefix-sort-panel'),
      drawerKey: mobile ? Key('$prefix-sort-drawer') : null,
      fieldKeyBuilder: (v) => Key('$prefix-sort-field-${v.name}'),
      directionKeyBuilder: (v) => Key('$prefix-sort-direction-${v.name}'),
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
        scrollViewKey: const Key('mobile-activity-task-filter-scroll-view'),
        contentBuilder: (context, local, onApply) {
          final l10n = AppLocalizations.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.activityTaskFilterTitle, style: context.appText.title),
              SizedBox(height: context.appSpacing.lg),
              ..._buildFilterSections(
                context,
                keyPrefix: 'mobile-activity-task',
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
    required String keyPrefix,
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
        controlKey: Key('$keyPrefix-state-filter'),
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
        controlKey: Key('$keyPrefix-key-filter'),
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
        controlKey: Key('$keyPrefix-trigger-filter'),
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
