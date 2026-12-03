import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/features/settings/data/strm_export_api.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

/// 卡片底部单主按钮的跨端布局：移动端撑满、桌面端右对齐。
Widget buildStrmExportCardAction({
  required bool mobile,
  required Widget button,
}) {
  if (mobile) {
    return SizedBox(width: double.infinity, child: button);
  }
  return Align(alignment: AlignmentDirectional.centerEnd, child: button);
}

/// STRM 导出页「增量同步」卡片：定时计划、最近一次同步摘要与手动触发按钮。
class StrmExportSyncCard extends StatelessWidget {
  const StrmExportSyncCard({
    super.key,
    required this.settings,
    required this.mobile,
    required this.isDirty,
    required this.isLoading,
    required this.isTriggering,
    required this.onTriggerSync,
  });

  final StrmExportSettingsDto settings;
  final bool mobile;
  final bool isDirty;
  final bool isLoading;
  final bool isTriggering;
  final VoidCallback onTriggerSync;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final lastRun = settings.lastTaskRun;
    final disabledHint = _disabledHint(l10n);

    final syncButton = AppButton(
      label: isTriggering
          ? l10n.strmExportSyncingAction
          : l10n.strmExportSyncAction,
      variant: AppButtonVariant.primary,
      size: mobile ? AppButtonSize.medium : AppButtonSize.small,
      isLoading: isTriggering,
      onPressed: isLoading || isTriggering || disabledHint != null
          ? null
          : onTriggerSync,
    );

    return AppContentCard(
      title: l10n.strmExportSyncTitle,
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_outlined,
                size: context.appComponentTokens.iconSizeSm,
                color: context.appTextPalette.muted,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  l10n.strmExportSyncScheduleLabel,
                  style: context.appText.bodySoft,
                ),
              ),
              SizedBox(width: spacing.md),
              Flexible(
                child: Text(
                  activityHumanizeCron(settings.cronExpr, l10n),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.bodyMid,
                ),
              ),
            ],
          ),
          if (lastRun != null) ...[
            SizedBox(height: spacing.md),
            _LastSyncRunBox(run: lastRun),
          ],
          SizedBox(height: spacing.lg),
          if (mobile) ...[
            if (disabledHint != null) ...[
              Text(disabledHint, style: context.appText.captionMuted),
              SizedBox(height: spacing.sm),
            ],
            SizedBox(width: double.infinity, child: syncButton),
          ] else
            Row(
              children: [
                Expanded(
                  child: disabledHint != null
                      ? Text(disabledHint, style: context.appText.captionMuted)
                      : const SizedBox.shrink(),
                ),
                SizedBox(width: spacing.md),
                syncButton,
              ],
            ),
        ],
      ),
    );
  }

  String? _disabledHint(AppLocalizations l10n) {
    if (isDirty) return l10n.strmExportSyncDisabledUnsavedHint;
    if (!settings.enabled) return l10n.strmExportSyncDisabledHint;
    return null;
  }
}

/// STRM 导出页「签名密钥与安全」卡片：独立只读签名说明、轮换时间与重置密钥入口。
class StrmExportSecurityCard extends StatelessWidget {
  const StrmExportSecurityCard({
    super.key,
    required this.settings,
    required this.mobile,
    required this.isLoading,
    required this.onResetSecret,
  });

  final StrmExportSettingsDto settings;
  final bool mobile;
  final bool isLoading;
  final VoidCallback onResetSecret;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final rotatedAt = settings.secretRotatedAt;

    final resetButton = AppButton(
      label: l10n.strmExportResetSecretAction,
      variant: AppButtonVariant.danger,
      size: mobile ? AppButtonSize.medium : AppButtonSize.small,
      onPressed: isLoading ? null : onResetSecret,
    );

    return AppContentCard(
      title: l10n.strmExportSecurityTitle,
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.strmExportSecurityDescription,
            style: context.appText.bodySoft,
          ),
          if (rotatedAt != null) ...[
            SizedBox(height: spacing.sm),
            Text(
              l10n.strmExportSecretRotatedAt(formatAppDateTime(rotatedAt)),
              style: context.appText.captionMuted,
            ),
          ],
          SizedBox(height: spacing.lg),
          buildStrmExportCardAction(mobile: mobile, button: resetButton),
        ],
      ),
    );
  }
}

class _LastSyncRunBox extends StatelessWidget {
  const _LastSyncRunBox({required this.run});

  final TaskRunDto run;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final timestamp = activityTaskRunTimestamp(run);
    final summary = _buildSummaryWidget(context, l10n);
    final statusBadge = buildActivityTaskStatusBadge(
      run,
      l10n,
      showCompleted: true,
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.strmExportLastRunLabel,
                style: context.appText.captionStrong,
              ),
              ?statusBadge,
              if (timestamp != null)
                Text(
                  formatAppDateTime(timestamp),
                  style: context.appText.captionMuted,
                ),
            ],
          ),
          if (summary != null) ...[SizedBox(height: spacing.xs), summary],
        ],
      ),
    );
  }

  Widget? _buildSummaryWidget(BuildContext context, AppLocalizations l10n) {
    if (run.state == 'failed') {
      final errorText = run.errorMessage?.trim() ?? '';
      if (errorText.isNotEmpty) {
        return Text(errorText, style: context.appText.captionError);
      }
    }
    if (run.isActive) {
      final progress = run.progressText?.trim() ?? '';
      if (progress.isNotEmpty) {
        return Text(progress, style: context.appText.caption);
      }
    }
    final summary = run.resultSummary;
    if (summary != null) {
      if (summary['skipped'] == true) {
        return Text(
          l10n.strmExportSyncSkippedDisabled,
          style: context.appText.captionMuted,
        );
      }
      final created = asIntOrNull(summary['created']);
      final updated = asIntOrNull(summary['updated']);
      final unchanged = asIntOrNull(summary['unchanged']);
      final removed = asIntOrNull(summary['removed']);
      final failed = asIntOrNull(summary['failed']);
      final parts = <String>[
        if (created != null) l10n.strmExportSummaryCreated(created),
        if (updated != null) l10n.strmExportSummaryUpdated(updated),
        if (unchanged != null) l10n.strmExportSummaryUnchanged(unchanged),
        if (removed != null) l10n.strmExportSummaryRemoved(removed),
        if (failed != null) l10n.strmExportSummaryFailed(failed),
      ];
      if (parts.isNotEmpty) {
        return Text(
          parts.join(' · '),
          style: (failed ?? 0) > 0
              ? context.appText.captionWarning
              : context.appText.caption,
        );
      }
    }
    final fallback = run.displaySummary(l10n)?.trim() ?? '';
    if (fallback.isNotEmpty) {
      return Text(fallback, style: context.appText.caption);
    }
    return null;
  }
}
