import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';

/// 圈选切片状态栏：展示起点/终点/时长并提供「清除」「创建」操作。
class ClipSelectionStatusBar extends StatelessWidget {
  const ClipSelectionStatusBar({
    super.key,
    required this.startSeconds,
    required this.endSeconds,
    required this.durationSeconds,
    required this.canCreate,
    required this.onCreate,
    required this.onClear,
  });

  final int? startSeconds;
  final int? endSeconds;
  final int? durationSeconds;
  final bool canCreate;
  final VoidCallback? onCreate;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final hasSelection = startSeconds != null || endSeconds != null;
    final String hint;
    if (startSeconds == null) {
      hint = l10n.widgetClipSelectionHintStart;
    } else if (endSeconds == null) {
      hint = l10n.widgetClipSelectionHintEnd(
        formatMediaTimecode(startSeconds!),
      );
    } else {
      hint = l10n.widgetClipSelectionHintRange(
        formatMediaTimecode(startSeconds!),
        formatMediaTimecode(endSeconds!),
        formatMediaTimecode(durationSeconds ?? 0),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: context.appRadius.smBorder,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Text(hint, style: context.appText.caption)),
          if (hasSelection) ...[
            AppTextButton(
              label: l10n.widgetClipSelectionClear,
              size: AppTextButtonSize.xSmall,
              onPressed: onClear,
            ),
            SizedBox(width: spacing.sm),
          ],
          AppButton(
            label: l10n.widgetClipSelectionCreate,
            size: AppButtonSize.small,
            variant: AppButtonVariant.primary,
            onPressed: canCreate ? onCreate : null,
          ),
        ],
      ),
    );
  }
}
