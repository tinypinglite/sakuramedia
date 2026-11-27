import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_transfer_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 打开一次媒体迁移任务的逐文件结果。
///
/// 未成功项排在成功项之前；每一行保留细分状态徽标，区分失败 / 源文件待确认 /
/// 已跳过 / 未执行。
Future<void> showMediaTransferResultDialog({
  required BuildContext context,
  required int taskRunId,
  required String taskName,
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('media-transfer-result-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopHeight: MediaQuery.sizeOf(context).height * 0.72,
    builder: (_) => _MediaTransferResultDialogBody(
      taskRunId: taskRunId,
      taskName: taskName,
    ),
  );
}

class _MediaTransferResultDialogBody extends ConsumerStatefulWidget {
  const _MediaTransferResultDialogBody({
    required this.taskRunId,
    required this.taskName,
  });

  final int taskRunId;
  final String taskName;

  @override
  ConsumerState<_MediaTransferResultDialogBody> createState() =>
      _MediaTransferResultDialogBodyState();
}

class _MediaTransferResultDialogBodyState
    extends ConsumerState<_MediaTransferResultDialogBody> {
  late Future<List<MediaTransferFileDto>> _filesFuture = _loadFiles();

  Future<List<MediaTransferFileDto>> _loadFiles() {
    return ref
        .read(mediaApiProvider)
        .getMediaTransferFiles(taskRunId: widget.taskRunId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaTransferFileDto>>(
      future: _filesFuture,
      builder: (context, snapshot) {
        final files = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).widgetMediaTransferResultTitle,
              style: context.appText.title,
            ),
            SizedBox(height: context.appSpacing.xs),
            Text(_subtitle(files), style: context.appText.captionMuted),
            SizedBox(height: context.appSpacing.lg),
            Expanded(child: _buildContent(snapshot)),
          ],
        );
      },
    );
  }

  String _subtitle(List<MediaTransferFileDto>? files) {
    final l10n = AppLocalizations.of(context);
    final taskName = widget.taskName.trim();
    if (files == null) return taskName;
    final succeeded = files.where((item) => item.status.isTransferred).length;
    final unsuccessful = files.length - succeeded;
    return <String>[
      if (taskName.isNotEmpty) taskName,
      l10n.widgetMediaTransferSummarySucceeded(succeeded),
      l10n.widgetMediaTransferSummaryUnsuccessful(unsuccessful),
    ].join(' · ');
  }

  Widget _buildContent(AsyncSnapshot<List<MediaTransferFileDto>> snapshot) {
    final l10n = AppLocalizations.of(context);
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: AppInlineSpinner());
    }
    if (snapshot.hasError) {
      return AppErrorState(
        key: const Key('media-transfer-result-error'),
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          snapshot.error!,
          fallback: l10n.widgetMediaTransferFilesLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => setState(() => _filesFuture = _loadFiles()),
        retryKey: const Key('media-transfer-result-retry'),
        variant: AppStatePanelVariant.section,
      );
    }
    final files = snapshot.data ?? const <MediaTransferFileDto>[];
    if (files.isEmpty) {
      return AppEmptyState(message: l10n.widgetMediaTransferFilesEmpty);
    }

    final unsuccessful = files
        .where((item) => !item.status.isTransferred)
        .toList(growable: false);
    final successful = files
        .where((item) => item.status.isTransferred)
        .toList(growable: false);
    final entries = <({String? title, MediaTransferFileDto? file})>[
      if (unsuccessful.isNotEmpty)
        (
          title: l10n.widgetMediaTransferUnsuccessfulHeader(
            unsuccessful.length,
          ),
          file: null,
        ),
      for (final file in unsuccessful) (title: null, file: file),
      if (successful.isNotEmpty)
        (
          title: l10n.widgetMediaTransferSuccessfulHeader(successful.length),
          file: null,
        ),
      for (final file in successful) (title: null, file: file),
    ];

    return ListView.builder(
      padding: EdgeInsets.only(bottom: context.appSpacing.lg),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final file = entry.file;
        if (file == null) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              context.appSpacing.xs,
              index == 0 ? 0 : context.appSpacing.lg,
              context.appSpacing.xs,
              context.appSpacing.sm,
            ),
            child: Text(entry.title!, style: context.appText.captionMuted),
          );
        }
        final hasNextFile =
            index + 1 < entries.length && entries[index + 1].file != null;
        return _MediaTransferFileRow(file: file, showDivider: hasNextFile);
      },
    );
  }
}

class _MediaTransferFileRow extends StatelessWidget {
  const _MediaTransferFileRow({required this.file, required this.showDivider});

  final MediaTransferFileDto file;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final (statusLabel, statusTone, icon, iconColor) = switch (file.status) {
      MediaTransferFileStatus.transferred => (
        l10n.widgetMediaTransferStatusTransferred,
        AppBadgeTone.success,
        Icons.check_circle_outline_rounded,
        palette.success,
      ),
      MediaTransferFileStatus.failed => (
        l10n.widgetMediaTransferStatusFailed,
        AppBadgeTone.error,
        Icons.error_outline_rounded,
        palette.error,
      ),
      MediaTransferFileStatus.cleanupIncomplete => (
        l10n.widgetMediaTransferStatusCleanupIncomplete,
        AppBadgeTone.warning,
        Icons.warning_amber_rounded,
        palette.warning,
      ),
      MediaTransferFileStatus.skipped => (
        l10n.widgetMediaTransferStatusSkipped,
        AppBadgeTone.neutral,
        Icons.remove_circle_outline_rounded,
        palette.muted,
      ),
      MediaTransferFileStatus.unexecuted || MediaTransferFileStatus.pending => (
        l10n.widgetMediaTransferStatusUnexecuted,
        AppBadgeTone.neutral,
        Icons.schedule_rounded,
        palette.muted,
      ),
    };
    final subtitleParts = <String>[
      if ((file.movieNumber ?? '').trim().isNotEmpty) file.movieNumber!.trim(),
      if ((file.reasonCode ?? '').trim().isNotEmpty)
        describeMediaTransferReason(file.reasonCode!, l10n),
      if (file.sizeBytes > 0) formatFileSize(file.sizeBytes),
    ];
    final fileName = file.fileName.trim().isEmpty
        ? l10n.widgetMediaTransferFileFallback(file.mediaId)
        : file.fileName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.all(context.appSpacing.md),
          child: Row(
            children: [
              Icon(
                icon,
                size: context.appComponentTokens.iconSizeSm,
                color: iconColor,
              ),
              SizedBox(width: context.appSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.body,
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      SizedBox(height: context.appSpacing.xs),
                      Text(
                        subtitleParts.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.captionMuted,
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: context.appSpacing.sm),
              AppBadge(
                label: statusLabel,
                tone: statusTone,
                size: AppBadgeSize.compact,
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, thickness: 1, color: colors.divider),
      ],
    );
  }
}
