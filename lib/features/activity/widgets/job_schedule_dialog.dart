import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

const _mobileModalHeightFactor = 0.84;
const _cronFieldCount = 5;
const Set<String> _coreScheduledTaskKeys = <String>{
  'download_task_sync',
  'download_task_auto_import',
  'external_library_auto_scan_tick',
};

typedef JobScheduleDraft = ({bool scheduleEnabled, String cronExpr});

enum _ScheduleMode { minutes, hours, daily, weekly, custom }

Future<JobScheduleDraft?> showJobScheduleDialog(
  BuildContext context, {
  required JobMetadataDto job,
}) {
  final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
  return showAppAdaptiveModal<JobScheduleDraft>(
    context: context,
    modalKey: const Key('activity-job-schedule-dialog'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    mobileHeightFactor: _mobileModalHeightFactor,
    builder: (_) => _JobScheduleDialog(job: job, isMobile: isMobile),
  );
}

class _JobScheduleDialog extends StatefulWidget {
  const _JobScheduleDialog({required this.job, required this.isMobile});

  final JobMetadataDto job;
  final bool isMobile;

  @override
  State<_JobScheduleDialog> createState() => _JobScheduleDialogState();
}

class _JobScheduleDialogState extends State<_JobScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  late bool _scheduleEnabled;
  late _ScheduleMode _mode;
  late final TextEditingController _minutesController;
  late final TextEditingController _hoursController;
  late final TextEditingController _timeController;
  late final TextEditingController _customCronController;
  late int _weekday;

  @override
  void initState() {
    super.initState();
    _scheduleEnabled = widget.job.scheduleEnabled;
    final parsed = _parseCron(widget.job.cronExpr);
    _mode = parsed.mode;
    _minutesController = TextEditingController(text: '${parsed.minutes}');
    _hoursController = TextEditingController(text: '${parsed.hours}');
    _timeController = TextEditingController(text: parsed.time);
    _weekday = parsed.weekday;
    _customCronController = TextEditingController(
      text: widget.job.cronExpr.trim(),
    );
  }

  @override
  void dispose() {
    _minutesController.dispose();
    _hoursController.dispose();
    _timeController.dispose();
    _customCronController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final taskName = activityResolvedJobName(widget.job);
    final isBlockedByService = widget.job.disabledReason != null;

    final formBody = SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSettingsGroup(
              children: [
                AppSettingCell(
                  title: l10n.activityJobScheduleEnabledLabel,
                  subtitle: isBlockedByService
                      ? l10n.activityJobScheduleCoreDisabledHint
                      : l10n.activityJobScheduleEnabledSubtitle,
                  trailing: AppSwitch(
                    value: _scheduleEnabled,
                    onChanged: isBlockedByService
                        ? null
                        : (value) => setState(() => _scheduleEnabled = value),
                  ),
                  onTap: isBlockedByService
                      ? null
                      : () => setState(
                          () => _scheduleEnabled = !_scheduleEnabled,
                        ),
                ),
              ],
            ),
            SizedBox(height: spacing.lg),
            Text(
              l10n.activityJobScheduleModeLabel,
              style: context.appText.captionStrong,
            ),
            SizedBox(height: spacing.sm),
            AppSegmentedControl<_ScheduleMode>(
              selected: _mode,
              layout: AppSegmentedLayout.scrollable,
              size: AppSegmentedSize.compact,
              onChanged: _handleModeChanged,
              items: [
                AppSegmentedItem(
                  value: _ScheduleMode.minutes,
                  label: l10n.activityJobScheduleModeMinutes,
                ),
                AppSegmentedItem(
                  value: _ScheduleMode.hours,
                  label: l10n.activityJobScheduleModeHours,
                ),
                AppSegmentedItem(
                  value: _ScheduleMode.daily,
                  label: l10n.activityJobScheduleModeDaily,
                ),
                AppSegmentedItem(
                  value: _ScheduleMode.weekly,
                  label: l10n.activityJobScheduleModeWeekly,
                ),
                AppSegmentedItem(
                  value: _ScheduleMode.custom,
                  label: l10n.activityJobScheduleModeCustom,
                ),
              ],
            ),
            SizedBox(height: spacing.lg),
            _buildModeFields(context, l10n),
          ],
        ),
      ),
    );

    final content = Column(
      mainAxisSize: widget.isMobile ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.activityJobScheduleTitle,
              style: context.appText.subtitle,
            ),
            SizedBox(height: spacing.xs),
            Text(taskName, style: context.appText.captionMuted),
          ],
        ),
        SizedBox(height: spacing.lg),
        if (widget.isMobile)
          Expanded(child: formBody)
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            child: formBody,
          ),
        SizedBox(height: spacing.xl),
        AppModalActionRow(
          submitLabel: l10n.commonSave,
          equalWidth: widget.isMobile,
          onCancel: () => Navigator.of(context).pop(),
          onSubmit: isBlockedByService ? null : _submit,
        ),
      ],
    );

    return content;
  }

  Widget _buildModeFields(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return switch (_mode) {
      _ScheduleMode.minutes => AppTextField(
        controller: _minutesController,
        label: l10n.activityJobScheduleIntervalLabel,
        hintText: '30',
        keyboardType: TextInputType.number,
        suffix: _unitSuffix(context, l10n.activityJobScheduleMinutesUnit),
        tightSuffix: true,
        validator: (value) => _validateRange(l10n, value, min: 1, max: 59),
      ),
      _ScheduleMode.hours => AppTextField(
        controller: _hoursController,
        label: l10n.activityJobScheduleIntervalLabel,
        hintText: '2',
        keyboardType: TextInputType.number,
        suffix: _unitSuffix(context, l10n.activityJobScheduleHoursUnit),
        tightSuffix: true,
        validator: (value) => _validateRange(l10n, value, min: 1, max: 23),
      ),
      _ScheduleMode.daily => AppTextField(
        controller: _timeController,
        label: l10n.activityJobScheduleTimeLabel,
        hintText: '03:00',
        validator: (value) => _validateTime(l10n, value),
      ),
      _ScheduleMode.weekly => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSelectField<int>(
            label: l10n.activityJobScheduleWeekdayLabel,
            value: _weekday,
            items: [
              for (var day = 0; day <= 6; day++)
                DropdownMenuItem<int>(
                  value: day,
                  child: Text(activityWeekdayLabel(day, l10n)),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _weekday = value);
            },
          ),
          SizedBox(height: spacing.md),
          AppTextField(
            controller: _timeController,
            label: l10n.activityJobScheduleTimeLabel,
            hintText: '04:00',
            validator: (value) => _validateTime(l10n, value),
          ),
        ],
      ),
      _ScheduleMode.custom => AppTextField(
        controller: _customCronController,
        label: l10n.activityJobScheduleCronLabel,
        hintText: '*/30 * * * *',
        helperText: l10n.activityJobScheduleCronHelper,
        validator: (value) {
          final trimmed = value?.trim() ?? '';
          final parts = trimmed.isEmpty
              ? const <String>[]
              : trimmed.split(RegExp(r'\s+'));
          return parts.length == _cronFieldCount ? null : l10n.configCronRequired;
        },
      ),
    };
  }

  Widget _unitSuffix(BuildContext context, String label) {
    return Align(
      widthFactor: 1,
      heightFactor: 1,
      alignment: Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.only(right: context.appSpacing.md),
        child: Text(label, style: context.appText.captionMuted),
      ),
    );
  }

  void _handleModeChanged(_ScheduleMode next) {
    if (next == _ScheduleMode.custom && _mode != _ScheduleMode.custom) {
      final candidate = _buildCronOrNull();
      if (candidate != null) {
        _customCronController.text = candidate;
      }
    }
    setState(() => _mode = next);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cronExpr = _buildCronOrNull();
    if (cronExpr == null) return;

    if (widget.job.scheduleEnabled &&
        !_scheduleEnabled &&
        _coreScheduledTaskKeys.contains(widget.job.taskKey)) {
      final l10n = AppLocalizations.of(context);
      final taskName = activityResolvedJobName(widget.job);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.activityJobScheduleCoreWarningTitle,
        message: l10n.activityJobScheduleCoreWarningMessage(taskName),
        confirmLabel: l10n.activityJobScheduleCoreWarningConfirm,
        danger: true,
      );
      if (!confirmed || !mounted) return;
    }

    Navigator.of(context).pop((
      scheduleEnabled: _scheduleEnabled,
      cronExpr: cronExpr,
    ));
  }

  String? _buildCronOrNull() {
    switch (_mode) {
      case _ScheduleMode.minutes:
        final minutes = int.tryParse(_minutesController.text.trim());
        if (minutes == null || minutes < 1 || minutes > 59) return null;
        return '*/$minutes * * * *';
      case _ScheduleMode.hours:
        final hours = int.tryParse(_hoursController.text.trim());
        if (hours == null || hours < 1 || hours > 23) return null;
        return '0 */$hours * * *';
      case _ScheduleMode.daily:
        final time = _parseTime(_timeController.text.trim());
        if (time == null) return null;
        return '${time.minute} ${time.hour} * * *';
      case _ScheduleMode.weekly:
        final time = _parseTime(_timeController.text.trim());
        if (time == null) return null;
        return '${time.minute} ${time.hour} * * $_weekday';
      case _ScheduleMode.custom:
        final trimmed = _customCronController.text.trim();
        return trimmed.split(RegExp(r'\s+')).length == _cronFieldCount
            ? trimmed
            : null;
    }
  }

  String? _validateRange(
    AppLocalizations l10n,
    String? value, {
    required int min,
    required int max,
  }) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < min || parsed > max) {
      return l10n.activityJobScheduleInvalidRange(min, max);
    }
    return null;
  }

  String? _validateTime(AppLocalizations l10n, String? value) {
    return _parseTime(value?.trim() ?? '') == null
        ? l10n.activityJobScheduleInvalidTime
        : null;
  }
}

({
  _ScheduleMode mode,
  int minutes,
  int hours,
  String time,
  int weekday,
})
_parseCron(String cronExpr) {
  final parsed = activityParseSimpleCron(cronExpr);
  if (parsed != null) {
    return switch (parsed.kind) {
      ActivitySimpleCronKind.everyMinutes => (
        mode: _ScheduleMode.minutes,
        minutes: parsed.minutes!,
        hours: 2,
        time: '03:00',
        weekday: 1,
      ),
      ActivitySimpleCronKind.everyHours => (
        mode: _ScheduleMode.hours,
        minutes: 30,
        hours: parsed.hours!,
        time: '03:00',
        weekday: 1,
      ),
      ActivitySimpleCronKind.dailyAt => (
        mode: _ScheduleMode.daily,
        minutes: 30,
        hours: 2,
        time:
            '${activityTwoDigits(parsed.hour!)}:${activityTwoDigits(parsed.minute!)}',
        weekday: 1,
      ),
      ActivitySimpleCronKind.weeklyAt => (
        mode: _ScheduleMode.weekly,
        minutes: 30,
        hours: 2,
        time:
            '${activityTwoDigits(parsed.hour!)}:${activityTwoDigits(parsed.minute!)}',
        weekday: parsed.weekday!,
      ),
      ActivitySimpleCronKind.hourlyAt => (
        mode: _ScheduleMode.custom,
        minutes: 30,
        hours: 2,
        time: '03:00',
        weekday: 1,
      ),
    };
  }
  return (
    mode: _ScheduleMode.custom,
    minutes: 30,
    hours: 2,
    time: '03:00',
    weekday: 1,
  );
}

({int hour, int minute})? _parseTime(String value) {
  final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return (hour: hour, minute: minute);
}
