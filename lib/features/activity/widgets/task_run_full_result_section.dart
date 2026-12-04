import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';

/// 单任务运行记录弹窗内使用的完整结果展示区：不截断文案、结构化平铺 `resultSummary`、
/// 高亮失败/告警计数，并支持框选复制。
class TaskRunFullResultSection extends StatelessWidget {
  const TaskRunFullResultSection({super.key, required this.taskRun});

  final TaskRunDto taskRun;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    if (taskRun.isActive) {
      final progress = activityCleanProgressText(taskRun);
      if (progress.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: spacing.xs),
        child: SelectionArea(
          child: Text(progress, style: context.appText.caption),
        ),
      );
    }

    final isFailed = taskRun.state == 'failed';
    final errorText = isFailed ? (taskRun.errorMessage ?? '').trim() : '';
    final parsed = _extractSummaryEntries(taskRun);
    final hasStructured = parsed.chips.isNotEmpty || parsed.blocks.isNotEmpty;
    final headline = _resolveFullHeadline(
      taskRun,
      l10n,
      hasErrorText: errorText.isNotEmpty,
      hasStructuredEntries: hasStructured,
    );

    if (errorText.isEmpty && headline == null && !hasStructured) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: spacing.xs),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (errorText.isNotEmpty)
              Text(errorText, style: context.appText.captionError),
            if (headline != null) ...[
              if (errorText.isNotEmpty) SizedBox(height: spacing.xs),
              Text(
                headline,
                style: isFailed
                    ? context.appText.captionError
                    : context.appText.caption,
              ),
            ],
            if (parsed.chips.isNotEmpty) ...[
              if (errorText.isNotEmpty || headline != null)
                SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: [
                  for (final chip in parsed.chips)
                    _SummaryChip(
                      label: chip.key,
                      value: chip.value,
                      isAttention: chip.isAttention,
                      isFailedState: isFailed,
                    ),
                ],
              ),
            ],
            if (parsed.blocks.isNotEmpty) ...[
              SizedBox(height: spacing.sm),
              for (var i = 0; i < parsed.blocks.length; i++) ...[
                if (i > 0) SizedBox(height: spacing.xs),
                _SummaryDetailBlock(
                  title: parsed.blocks[i].title,
                  lines: parsed.blocks[i].lines,
                  isAttention: parsed.blocks[i].isAttention,
                  isFailedState: isFailed,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.isAttention,
    required this.isFailedState,
  });

  final String label;
  final String value;
  final bool isAttention;
  final bool isFailedState;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tone = _resolveSummaryToneColors(
      context,
      isAttention: isAttention,
      isFailedState: isFailedState,
    );
    final keyStyle = isAttention
        ? context.appText.caption.copyWith(color: tone.foreground)
        : context.appText.captionMuted;
    final valueStyle = context.appText.captionMid.copyWith(
      color: tone.foreground,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs / 2,
      ),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: context.appRadius.smBorder,
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: ', style: keyStyle),
            TextSpan(text: value, style: valueStyle),
          ],
        ),
      ),
    );
  }
}

class _SummaryDetailBlock extends StatelessWidget {
  const _SummaryDetailBlock({
    required this.title,
    required this.lines,
    required this.isAttention,
    required this.isFailedState,
  });

  final String title;
  final List<String> lines;
  final bool isAttention;
  final bool isFailedState;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tone = _resolveSummaryToneColors(
      context,
      isAttention: isAttention,
      isFailedState: isFailedState,
    );
    final titleColor = isAttention
        ? tone.foreground
        : context.appTextPalette.secondary;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: context.appRadius.smBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.appText.captionMid.copyWith(color: titleColor),
          ),
          SizedBox(height: spacing.xs / 2),
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) SizedBox(height: spacing.xs / 2),
            Text(
              lines[i],
              style: context.appText.caption.copyWith(color: tone.foreground),
            ),
          ],
        ],
      ),
    );
  }
}

({Color background, Color foreground}) _resolveSummaryToneColors(
  BuildContext context, {
  required bool isAttention,
  required bool isFailedState,
}) {
  final colors = context.appColors;
  final palette = context.appTextPalette;
  if (!isAttention) {
    return (background: colors.surfaceMuted, foreground: palette.primary);
  }
  return isFailedState
      ? (background: colors.errorSurface, foreground: palette.error)
      : (background: colors.warningSurface, foreground: palette.warning);
}

typedef _ChipEntry = ({String key, String value, bool isAttention});
typedef _BlockEntry = ({String title, List<String> lines, bool isAttention});

({List<_ChipEntry> chips, List<_BlockEntry> blocks}) _extractSummaryEntries(
  TaskRunDto taskRun,
) {
  final summary = taskRun.resultSummary;
  if (summary == null || summary.isEmpty) {
    return (chips: const [], blocks: const []);
  }

  final chips = <_ChipEntry>[];
  final blocks = <_BlockEntry>[];
  for (final entry in summary.entries) {
    final key = entry.key;
    final value = entry.value;
    if (value == null) continue;
    // 这两个字段已由卡片底部的独立明细弹窗入口承载，避免把原始明细大数组塞进卡片。
    if (taskRun.taskKey == 'library_import' && key == 'failed_files') continue;
    if (taskRun.taskKey == 'media_storage_transfer' && key == 'file_details') {
      continue;
    }

    if (value is List) {
      if (value.isEmpty) continue;
      final isAttention = _isAttentionKey(key);
      if (value.every(_isScalarSummaryValue)) {
        final joined = value
            .where((item) => item != null)
            .map(_formatScalarValue)
            .join(', ');
        if (joined.isEmpty) continue;
        if (value.length <= 4 && joined.length <= 48) {
          chips.add((key: key, value: joined, isAttention: isAttention));
        } else {
          blocks.add((
            title: '$key (${value.length})',
            lines: [joined],
            isAttention: isAttention,
          ));
        }
      } else {
        final lines = [
          for (final item in value)
            if (item != null) '• ${_formatCollectionItem(item)}',
        ];
        if (lines.isNotEmpty) {
          blocks.add((
            title: '$key (${lines.length})',
            lines: lines,
            isAttention: isAttention,
          ));
        }
      }
      continue;
    }

    if (value is Map) {
      final lines = [
        for (final sub in value.entries)
          if (sub.value != null)
            '• ${sub.key}: ${_formatCollectionItem(sub.value)}',
      ];
      if (lines.isNotEmpty) {
        blocks.add((
          title: key,
          lines: lines,
          isAttention: _isAttentionKey(key),
        ));
      }
      continue;
    }

    chips.add((
      key: key,
      value: _formatScalarValue(value),
      isAttention: _isAttentionKey(key) && value is num && value > 0,
    ));
  }

  return (chips: chips, blocks: blocks);
}

String? _resolveFullHeadline(
  TaskRunDto taskRun,
  AppLocalizations l10n, {
  required bool hasErrorText,
  required bool hasStructuredEntries,
}) {
  if (taskRun.state == 'failed' && hasErrorText) return null;

  if (taskRun.state != 'failed' &&
      (taskRun.taskKey == 'media_storage_transfer' ||
          taskRun.taskKey == 'batch_operation')) {
    final localized = taskRun.displaySummary(l10n)?.trim();
    if (localized != null && localized.isNotEmpty) return localized;
  }

  final rawResult = (taskRun.resultText ?? '').trim();
  if (rawResult.isNotEmpty) {
    if (!hasStructuredEntries ||
        rawResult != _formatBackendResultText(taskRun.resultSummary)) {
      return rawResult;
    }
    return null;
  }

  if (!hasStructuredEntries) {
    final rawProgress = (taskRun.progressText ?? '').trim();
    if (rawProgress.isNotEmpty) return rawProgress;
  }
  return null;
}

String? _formatBackendResultText(Map<String, dynamic>? summary) {
  if (summary == null || summary.isEmpty) return null;
  final fragments = <String>[
    for (final entry in summary.entries)
      if (entry.value != null && entry.value is! Map && entry.value is! List)
        '${entry.key}=${_formatScalarValue(entry.value)}',
  ];
  return fragments.isEmpty ? null : fragments.join(' ');
}

bool _isAttentionKey(String key) =>
    key.contains('failed') || key.contains('failure');

bool _isScalarSummaryValue(Object? value) =>
    value == null || value is num || value is bool || value is String;

String _formatScalarValue(Object? value) {
  if (value is bool) return value ? 'true' : 'false';
  return '$value';
}

String _formatCollectionItem(Object? value) {
  if (value is Map) {
    final parts = <String>[
      for (final entry in value.entries)
        if (entry.value != null)
          '${entry.key}=${_formatCollectionItem(entry.value)}',
    ];
    return parts.isEmpty ? jsonEncode(value) : parts.join(' · ');
  }
  if (value is List) return jsonEncode(value);
  return _formatScalarValue(value);
}
