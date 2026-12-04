import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_range_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 弹出移动端演员筛选底部抽屉，与桌面浮层共用 [ActorFilterSectionGroup]。
Future<void> showMobileActorFilterDrawer(
  BuildContext context, {
  required ActorFilterState current,
  required ValueChanged<ActorFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    maxHeightFactor: 0.85,
    builder: (sheetContext) => AppMobileFilterDrawer<ActorFilterState>(
      current: current,
      initial: current.resetFilters(),
      onChanged: onChanged,
      isDefault: (value) => !value.hasActiveFilters,
      contentBuilder: (context, local, onApply) =>
          ActorFilterSectionGroup(filterState: local, onChanged: onApply),
    ),
  );
}

/// 演员筛选所有 section 的纵向 Column，桌面玻璃浮层与移动抽屉共用。
class ActorFilterSectionGroup extends StatelessWidget {
  const ActorFilterSectionGroup({
    super.key,
    required this.filterState,
    required this.onChanged,
  });

  final ActorFilterState filterState;
  final ValueChanged<ActorFilterState> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterOptionSection<ActorSubscriptionStatus>(
          title: l10n.widgetActorFilterSubscriptionTitle,
          options: ActorSubscriptionStatus.values,
          selectedValue: filterState.subscriptionStatus,
          labelBuilder: (value) => value.label(l10n),
          onSelected: (value) =>
              onChanged(filterState.copyWith(subscriptionStatus: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        _buildGenderFilterSection(context, filterState, onChanged),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<bool>(
          title: l10n.widgetActorFilterPlayableTitle,
          options: const [false, true],
          selectedValue: filterState.hasPlayableMovies,
          labelBuilder: (value) => value
              ? l10n.widgetActorFilterHasPlayable
              : l10n.widgetActorFilterAll,
          onSelected: (value) =>
              onChanged(filterState.copyWith(hasPlayableMovies: value)),
        ),
        SizedBox(height: context.appSpacing.lg),
        _ActorProfileFilterSectionsAsync(
          filterState: filterState,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// 桌面顶栏「资料 ▾」浮层内容：性别、年龄、身高与罩杯（与顶栏订阅状态/可播放开关零重复）。
class ActorProfileFilterSectionGroup extends StatelessWidget {
  const ActorProfileFilterSectionGroup({
    super.key,
    required this.filterState,
    required this.onChanged,
  });

  final ActorFilterState filterState;
  final ValueChanged<ActorFilterState> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGenderFilterSection(context, filterState, onChanged),
        SizedBox(height: context.appSpacing.lg),
        _ActorProfileFilterSectionsAsync(
          filterState: filterState,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

Widget _buildGenderFilterSection(
  BuildContext context,
  ActorFilterState filterState,
  ValueChanged<ActorFilterState> onChanged,
) {
  final l10n = AppLocalizations.of(context);
  return AppFilterOptionSection<ActorGender>(
    title: l10n.widgetActorFilterGenderTitle,
    options: ActorGender.values,
    selectedValue: filterState.gender,
    labelBuilder: (value) => value.label(l10n),
    onSelected: (value) => onChanged(filterState.copyWith(gender: value)),
  );
}

class _ActorProfileFilterSectionsAsync extends ConsumerStatefulWidget {
  const _ActorProfileFilterSectionsAsync({
    required this.filterState,
    required this.onChanged,
  });

  final ActorFilterState filterState;
  final ValueChanged<ActorFilterState> onChanged;

  @override
  ConsumerState<_ActorProfileFilterSectionsAsync> createState() =>
      _ActorProfileFilterSectionsAsyncState();
}

class _ActorProfileFilterSectionsAsyncState
    extends ConsumerState<_ActorProfileFilterSectionsAsync> {
  ActorFilterOptionsDto? _lastOptions;

  Widget _buildProfileSections(
    BuildContext context, {
    required ActorFilterOptionsDto options,
    required ValueChanged<ActorFilterState> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ActorNumericRangeFilterSection(
          title: l10n.widgetActorAgeLabel,
          range: options.age,
          suffix: l10n.widgetActorAgeUnit,
          selectedMin: widget.filterState.ageMin,
          selectedMax: widget.filterState.ageMax,
          onChanged: (range) => onChanged(
            widget.filterState.copyWith(ageMin: range.$1, ageMax: range.$2),
          ),
        ),
        SizedBox(height: context.appSpacing.lg),
        ActorNumericRangeFilterSection(
          title: l10n.widgetActorHeightLabel,
          range: options.heightCm,
          suffix: ' cm',
          selectedMin: widget.filterState.heightMin,
          selectedMax: widget.filterState.heightMax,
          onChanged: (range) => onChanged(
            widget.filterState.copyWith(
              heightMin: range.$1,
              heightMax: range.$2,
            ),
          ),
        ),
        SizedBox(height: context.appSpacing.lg),
        _buildCupSection(context, options.cups, onChanged),
      ],
    );
  }

  Widget _buildCupSection(
    BuildContext context,
    List<ActorCupFilterOptionDto> options,
    ValueChanged<ActorFilterState> onChanged,
  ) {
    final l10n = AppLocalizations.of(context);
    final selectedCups = widget.filterState.cups;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.widgetActorCupLabel, style: context.appText.captionMid),
        SizedBox(height: context.appSpacing.sm),
        if (options.isEmpty)
          Text(
            l10n.widgetActorFilterNoData,
            style: context.appText.captionMuted,
          )
        else
          Wrap(
            spacing: context.appSpacing.sm,
            runSpacing: context.appSpacing.sm,
            children: [
              for (final option in options)
                AppFilterChip(
                  label: '${option.value} (${formatAppCount(option.count)})',
                  selected: selectedCups.contains(option.value),
                  onPressed: () {
                    final next = Set<String>.of(selectedCups);
                    if (!next.add(option.value)) next.remove(option.value);
                    onChanged(
                      widget.filterState.copyWith(cups: next.toList()..sort()),
                    );
                  },
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final optionsScope = (
      subscriptionStatus: widget.filterState.subscriptionStatus,
      gender: widget.filterState.gender,
    );
    final options = ref.watch(actorFilterOptionsProvider(optionsScope));
    final data = options.value;
    if (data != null) {
      _lastOptions = data;
    }
    return options.when(
      data: (value) => _buildProfileSections(
        context,
        options: value,
        onChanged: widget.onChanged,
      ),
      loading: () => AppSkeletonizer(
        child: _buildProfileSections(
          context,
          options: _lastOptions ?? actorFilterOptionsPlaceholder(),
          onChanged: (_) {},
        ),
      ),
      error: (_, _) => Row(
        children: [
          Text(
            AppLocalizations.of(context).widgetActorFilterOptionsLoadFailed,
            style: context.appText.captionMuted,
          ),
          SizedBox(width: context.appSpacing.sm),
          AppTextButton(
            label: AppLocalizations.of(context).commonRetry,
            size: AppTextButtonSize.xSmall,
            onPressed: () =>
                ref.invalidate(actorFilterOptionsProvider(optionsScope)),
          ),
        ],
      ),
    );
  }
}

class ActorNumericRangeFilterSection extends StatelessWidget {
  const ActorNumericRangeFilterSection({
    super.key,
    required this.title,
    required this.range,
    required this.suffix,
    required this.selectedMin,
    required this.selectedMax,
    required this.onChanged,
  });

  final String title;
  final ActorFilterRangeDto range;
  final String suffix;
  final int? selectedMin;
  final int? selectedMax;
  final ValueChanged<(int?, int?)> onChanged;

  RangeValues get _values {
    final lower = range.min!;
    final upper = range.max!;
    final start = (selectedMin ?? lower).clamp(lower, upper).toDouble();
    final end = (selectedMax ?? upper).clamp(lower, upper).toDouble();
    return start <= end
        ? RangeValues(start, end)
        : RangeValues(lower.toDouble(), upper.toDouble());
  }

  void _apply(RangeValues values) {
    final lower = range.min!;
    final upper = range.max!;
    final nextMin = values.start.round() <= lower ? null : values.start.round();
    final nextMax = values.end.round() >= upper ? null : values.end.round();
    if (nextMin != selectedMin || nextMax != selectedMax) {
      onChanged((nextMin, nextMax));
    }
  }

  String _rangeLabel(AppLocalizations l10n, RangeValues values) {
    final lower = values.start.round();
    final upper = values.end.round();
    final min = range.min!;
    final max = range.max!;
    if (lower == min && upper == max) return l10n.widgetActorFilterUnlimited;
    if (lower == min) return '≤ $upper$suffix';
    if (upper == max) return '≥ $lower$suffix';
    return '$lower ~ $upper$suffix';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!range.hasValues) {
      return Text(
        l10n.widgetActorFilterNoProfileData(title),
        style: context.appText.caption.copyWith(
          fontWeight: FontWeight.w500,
          color: context.appTextPalette.muted,
        ),
      );
    }
    if (range.min == range.max) {
      return Text(
        '$title ${range.min}$suffix',
        style: context.appText.captionMid,
      );
    }
    return AppFilterRangeSection(
      title: title,
      values: _values,
      min: range.min!.toDouble(),
      max: range.max!.toDouble(),
      valueLabelBuilder: (values) => _rangeLabel(l10n, values),
      minLabel: '${range.min}$suffix',
      maxLabel: '${range.max}$suffix',
      onChangeEnd: _apply,
    );
  }
}
