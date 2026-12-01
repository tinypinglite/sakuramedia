import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 下载任务删除确认弹窗：返回用户勾选的「同时删除下载器文件」选项；取消返回 `null`。
///
/// 传 [onConfirm] 时在弹窗内执行删除并在完成后关闭；不传时仅收集选项供批量操作使用。
Future<bool?> showDownloadTaskDeleteDialog(
  BuildContext context, {
  required List<DownloadTaskDto> tasks,
  Future<void> Function(bool deleteFiles)? onConfirm,
}) async {
  var deleteFiles = false;
  final l10n = AppLocalizations.of(context);
  final blacklistableCount = tasks.where((task) => task.blacklistable).length;
  final confirmed = await showAppConfirmDialog(
    context,
    dialogKey: const Key('download-task-delete-dialog'),
    title: l10n.widgetDownloadDeleteTitle,
    message: l10n.widgetDownloadDeleteMessage(tasks.length),
    danger: true,
    confirmLabel: l10n.commonDelete,
    failureFallback: l10n.widgetDownloadDeleteFailure,
    onConfirm: onConfirm == null ? null : () => onConfirm(deleteFiles),
    extraContent: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (blacklistableCount > 0) ...[
          AppNoticeCard(
            leadingIcon: Icons.warning_amber_rounded,
            description: l10n.widgetDownloadDeleteBlacklistNotice(
              blacklistableCount,
            ),
          ),
          SizedBox(height: context.appSpacing.sm),
        ],
        _DeleteFilesCheckbox(onChanged: (value) => deleteFiles = value),
      ],
    ),
  );
  return confirmed ? deleteFiles : null;
}

class _DeleteFilesCheckbox extends StatefulWidget {
  const _DeleteFilesCheckbox({required this.onChanged});

  final ValueChanged<bool> onChanged;

  @override
  State<_DeleteFilesCheckbox> createState() => _DeleteFilesCheckboxState();
}

class _DeleteFilesCheckboxState extends State<_DeleteFilesCheckbox> {
  bool _deleteFiles = false;

  void _toggle(bool value) {
    setState(() => _deleteFiles = value);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return AppInteractiveSurface(
      onTap: () => _toggle(!_deleteFiles),
      focusRingRadius: context.appRadius.smBorder,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          children: [
            Checkbox(
              key: const Key('download-task-delete-files-checkbox'),
              value: _deleteFiles,
              onChanged: (value) => _toggle(value ?? false),
            ),
            SizedBox(width: spacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.widgetDownloadDeleteFilesLabel,
                    style: context.appText.caption,
                  ),
                  SizedBox(height: spacing.xs / 2),
                  Text(
                    l10n.widgetDownloadDeleteFilesHint,
                    style: context.appText.micro,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 打开某个下载任务的文件清单（只读展示，按大小降序）。
Future<void> showDownloadTaskFilesDialog({
  required BuildContext context,
  required int taskId,
  required String movieNumber,
  String title = '',
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('download-task-files-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopHeight: MediaQuery.sizeOf(context).height * 0.6,
    builder: (_) => _DownloadTaskFilesDialogBody(
      taskId: taskId,
      movieNumber: movieNumber,
      title: title,
    ),
  );
}

class _DownloadTaskFilesDialogBody extends ConsumerStatefulWidget {
  const _DownloadTaskFilesDialogBody({
    required this.taskId,
    required this.movieNumber,
    required this.title,
  });

  final int taskId;
  final String movieNumber;
  final String title;

  @override
  ConsumerState<_DownloadTaskFilesDialogBody> createState() =>
      _DownloadTaskFilesDialogBodyState();
}

class _DownloadTaskFilesDialogBodyState
    extends ConsumerState<_DownloadTaskFilesDialogBody> {
  late Future<List<DownloadTaskFileDto>> _filesFuture;

  @override
  void initState() {
    super.initState();
    _filesFuture = _loadFiles();
  }

  Future<List<DownloadTaskFileDto>> _loadFiles() =>
      ref.read(downloadsApiProvider).getDownloadTaskFiles(widget.taskId);

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final number = widget.movieNumber.trim();
    final title = widget.title.trim();
    final primaryTitle = number.isNotEmpty ? number : title;
    final secondaryTitle = title.isNotEmpty && title != primaryTitle
        ? title
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.widgetDownloadFilesTitle, style: context.appText.title),
        SizedBox(height: spacing.xs),
        Text(
          primaryTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.bodyMid,
        ),
        if (secondaryTitle != null) ...[
          SizedBox(height: spacing.xs / 2),
          Text(
            secondaryTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted,
          ),
        ],
        SizedBox(height: spacing.lg),
        Expanded(
          child: FutureBuilder<List<DownloadTaskFileDto>>(
            future: _filesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: AppInlineSpinner());
              }
              if (snapshot.hasError) {
                return AppErrorState(
                  key: const Key('download-task-files-error'),
                  title: l10n.baseActionFailed,
                  message: apiErrorMessage(
                    snapshot.error!,
                    fallback: l10n.widgetDownloadFilesLoadFailed,
                    l10n: l10n,
                  ),
                  retryKey: const Key('download-task-files-retry'),
                  onRetry: () => setState(() => _filesFuture = _loadFiles()),
                  variant: AppStatePanelVariant.section,
                );
              }
              final files = List<DownloadTaskFileDto>.of(
                snapshot.data ?? const <DownloadTaskFileDto>[],
              )..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
              if (files.isEmpty) {
                return AppEmptyState(message: l10n.widgetDownloadFilesEmpty);
              }
              return ListView.separated(
                padding: EdgeInsets.symmetric(vertical: spacing.xs),
                itemCount: files.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: context.appColors.divider),
                itemBuilder: (context, index) =>
                    _DownloadTaskFileRow(file: files[index]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DownloadTaskFileRow extends StatelessWidget {
  const _DownloadTaskFileRow({required this.file});

  final DownloadTaskFileDto file;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final showPath =
        file.relativePath.isNotEmpty && file.relativePath != file.name;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: isMobile ? spacing.md : spacing.sm,
      ),
      child: Row(
        children: [
          Icon(
            file.isVideo
                ? Icons.movie_outlined
                : Icons.insert_drive_file_outlined,
            size: context.appComponentTokens.iconSizeSm,
            color: context.appTextPalette.muted,
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  style: isMobile
                      ? context.appText.body
                      : context.appText.caption.copyWith(
                          color: context.appTextPalette.primary,
                        ),
                ),
                if (showPath) ...[
                  SizedBox(height: spacing.xs),
                  Text(file.relativePath, style: context.appText.micro),
                ],
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          Text(
            formatFileSize(file.sizeBytes),
            style: context.appText.captionMuted,
          ),
        ],
      ),
    );
  }
}
