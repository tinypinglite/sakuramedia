import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_dialogs.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_check_badge.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 下载任务单行卡片：独立订阅对应行状态，避免轮询进度 tick 重建整表。
class DownloadTaskCard extends ConsumerWidget {
  const DownloadTaskCard({
    super.key,
    required this.row,
    required this.selection,
  });

  final DownloadTaskRowState row;
  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final taskId = row.task.id;
    final liveRow = ref.watch(
      downloadTaskCenterProvider.select(
        (asyncState) => _rowById(asyncState.value, taskId),
      ),
    );
    final isPending = ref.watch(
      downloadTaskCenterProvider.select(
        (asyncState) => asyncState.value?.isTaskPending(taskId) ?? false,
      ),
    );
    final task = liveRow?.task ?? row.task;
    final clientName = ref.watch(
      downloadTaskCenterProvider.select(
        (asyncState) => asyncState.value?.clientNames[task.clientId],
      ),
    );
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final progress = (liveRow?.progress ?? row.progress).clamp(0.0, 1.0);
    final taskState = liveRow?.state ?? row.state;
    final isImportRunning = task.importStatus == 'running';
    final movieNumber = task.movieNumber;
    final hasMovieNumber = (movieNumber ?? '').isNotEmpty;
    final displayTitle = _resolveDisplayTitle(task);
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final selectionMode = selection.active;
    final isSelected = selection.isSelected(taskId);
    final thinCoverUrl = task.movieThinCover?.origin.trim() ?? '';
    final wideCoverUrl = task.movieCover?.origin.trim() ?? '';
    final coverUrl = isMobile && thinCoverUrl.isNotEmpty
        ? thinCoverUrl
        : wideCoverUrl;
    final createdAtLabel = formatUpdatedAtLabel(task.createdAt);
    final footnoteStyle = context.appText.micro.copyWith(
      color: context.appTextPalette.tertiary,
    );

    return AppSkeletonUnite(
      borderRadius: context.appRadius.mdBorder,
      child: AppLeftCoverCard(
        key: Key('download-task-${task.id}'),
        coverWidth: tokens.downloadTaskCoverWidth,
        bodyMinHeight: tokens.downloadTaskCardMinHeight,
        selected: selectionMode && isSelected,
        onTap: selectionMode
            ? () => selection.handleSelectionTap(taskId)
            : null,
        cover: _DownloadTaskCover(
          coverUrl: coverUrl,
          movieNumber: hasMovieNumber ? movieNumber : null,
          selectionMode: selectionMode,
          isSelected: isSelected,
          onTap: selectionMode || !hasMovieNumber
              ? null
              : selection.tapHandler(taskId, () {
                  if (isMobile) {
                    MobileRoutes.movieDetail(
                      movieNumber: movieNumber!,
                    ).push(context);
                  } else {
                    DesktopRoutes.movieDetail(
                      movieNumber: movieNumber!,
                      fallbackPath: desktopDownloadTasksPath,
                    ).push(context);
                  }
                }),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasMovieNumber) ...[
              AppBadge(
                key: Key('download-task-movie-number-${movieNumber!}'),
                label: movieNumber,
                tone: AppBadgeTone.neutral,
                size: AppBadgeSize.compact,
              ),
              SizedBox(height: spacing.xs),
            ],
            Text(
              displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodyMid,
            ),
            SizedBox(height: spacing.sm),
            ClipRRect(
              borderRadius: context.appRadius.pillBorder,
              child: LinearProgressIndicator(
                minHeight: tokens.downloadTaskProgressHeight,
                value: progress,
                backgroundColor: colors.surfaceMuted,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _progressBarColor(context, taskState),
                ),
              ),
            ),
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppStatusChip(
                  label: _labelForDownloadState(taskState, l10n),
                  palette: _paletteForDownloadState(taskState),
                  dense: true,
                ),
                Text(
                  formatAppPercent(progress),
                  style: context.appText.captionMuted,
                ),
                if (task.importStatusLabel.isNotEmpty)
                  Tooltip(
                    message: task.importStatusLabel,
                    child: AppStatusChip(
                      label: _shortImportLabel(
                        task.importStatus,
                        fallback: task.importStatusLabel,
                        l10n: l10n,
                      ),
                      palette: _paletteForImportStatus(task.importStatus),
                      dense: true,
                    ),
                  ),
              ],
            ),
            SizedBox(height: spacing.sm),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        clientName ??
                            l10n.downloadClientFallbackName(task.clientId),
                        style: footnoteStyle,
                      ),
                      if (createdAtLabel != null)
                        Text(
                          l10n.downloadCreatedAt(createdAtLabel),
                          style: footnoteStyle,
                        ),
                    ],
                  ),
                ),
                if (!selectionMode && task.state == 'completed') ...[
                  AppIconButton(
                    key: Key('download-task-files-${task.id}'),
                    icon: const Icon(Icons.folder_open_rounded),
                    size: AppIconButtonSize.compact,
                    tooltip: l10n.downloadViewFiles,
                    onPressed: () => showDownloadTaskFilesDialog(
                      context: context,
                      taskId: task.id,
                      movieNumber: movieNumber ?? '',
                      title: displayTitle,
                    ),
                  ),
                  SizedBox(width: spacing.xs),
                ],
                if (!selectionMode && task.canRetriggerImport) ...[
                  AppIconButton(
                    key: Key('download-task-retrigger-import-${task.id}'),
                    icon: const Icon(Icons.refresh_rounded),
                    size: AppIconButtonSize.compact,
                    tooltip: l10n.downloadRetriggerImport,
                    onPressed: isPending
                        ? null
                        : () =>
                              unawaited(_triggerImport(context, ref, task.id)),
                  ),
                  SizedBox(width: spacing.xs),
                ],
                if (!selectionMode)
                  AppIconButton(
                    key: Key('download-task-delete-${task.id}'),
                    icon: const Icon(Icons.delete_outline_rounded),
                    size: AppIconButtonSize.compact,
                    tooltip: isImportRunning
                        ? l10n.downloadDeleteBlockedImporting
                        : l10n.commonDelete,
                    onPressed: (isPending || isImportRunning)
                        ? null
                        : () => unawaited(_deleteTask(context, ref, task)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

DownloadTaskRowState? _rowById(DownloadTaskCenterState? state, int taskId) {
  final items = state?.paged.items;
  if (items == null) return null;
  for (final row in items) {
    if (row.task.id == taskId) return row;
  }
  return null;
}

String _resolveDisplayTitle(DownloadTaskDto task) {
  final displayName = (task.displayName ?? '').trim();
  if (displayName.isNotEmpty) return displayName;
  final movieTitle = (task.movieTitle ?? '').trim();
  if (movieTitle.isNotEmpty) return movieTitle;
  return task.name.isEmpty ? task.remoteId : task.name;
}

Color _progressBarColor(BuildContext context, String state) {
  final palette = context.appTextPalette;
  return switch (state) {
    'downloading' => palette.info,
    'failed' => palette.error,
    'completed' => palette.success,
    _ => context.appColors.borderStrong,
  };
}

String _shortImportLabel(
  String status, {
  required String fallback,
  required AppLocalizations l10n,
}) => switch (status) {
  'pending' => l10n.downloadImportStatusPending,
  'running' => l10n.downloadImportStatusRunning,
  'completed' => l10n.downloadImportStatusCompleted,
  'failed' => l10n.downloadImportStatusFailed,
  'skipped' => l10n.downloadImportStatusSkipped,
  _ => fallback,
};

Future<void> _triggerImport(
  BuildContext context,
  WidgetRef ref,
  int taskId,
) async {
  try {
    await ref.read(downloadTaskCenterProvider.notifier).triggerImport(taskId);
    if (context.mounted) {
      showToast(
        AppLocalizations.of(context).downloadImportSubmitted,
        tone: AppToastTone.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.downloadImportSubmitFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }
}

Future<void> _deleteTask(
  BuildContext context,
  WidgetRef ref,
  DownloadTaskDto task,
) async {
  final notifier = ref.read(downloadTaskCenterProvider.notifier);
  await showDownloadTaskDeleteDialog(
    context,
    tasks: <DownloadTaskDto>[task],
    onConfirm: (deleteFiles) =>
        notifier.deleteTask(task.id, deleteFiles: deleteFiles),
  );
}

class _DownloadTaskCover extends StatelessWidget {
  const _DownloadTaskCover({
    required this.coverUrl,
    required this.movieNumber,
    required this.onTap,
    required this.selectionMode,
    required this.isSelected,
  });

  final String coverUrl;
  final String? movieNumber;
  final VoidCallback? onTap;
  final bool selectionMode;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final image = MaskedImage(
      url: coverUrl,
      fit: BoxFit.cover,
      alignment: Alignment.center,
    );
    final Widget content = onTap == null
        ? image
        : Semantics(
            button: true,
            label: AppLocalizations.of(
              context,
            ).downloadViewMovieDetails(movieNumber ?? ''),
            child: Material(
              color: Colors.transparent,
              child: AppInteractiveSurface(
                key: Key('download-task-cover-tap-${movieNumber ?? ''}'),
                onTap: onTap,
                child: image,
              ),
            ),
          );

    if (!selectionMode) return content;
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        PositionedDirectional(
          top: context.appSpacing.sm,
          start: context.appSpacing.sm,
          child: SelectionCheckBadge(isSelected: isSelected),
        ),
      ],
    );
  }
}

String _labelForDownloadState(String state, AppLocalizations l10n) =>
    switch (state) {
      'downloading' => l10n.downloadStateDownloading,
      'queued' => l10n.downloadStateQueued,
      'completed' => l10n.downloadStateCompleted,
      'failed' => l10n.downloadStateFailed,
      _ => state.isEmpty ? l10n.commonUnknown : state,
    };

AppStatusChipPalette _paletteForDownloadState(String state) => switch (state) {
  'downloading' => AppStatusChipPalette.forSemantic(
    AppStatusSemantic.inProgress,
    icon: Icons.downloading_rounded,
  ),
  'queued' => AppStatusChipPalette.forSemantic(AppStatusSemantic.queued),
  'completed' => AppStatusChipPalette.forSemantic(AppStatusSemantic.success),
  'failed' => AppStatusChipPalette.forSemantic(AppStatusSemantic.error),
  _ => AppStatusChipPalette.neutral(),
};

AppStatusChipPalette _paletteForImportStatus(String state) => switch (state) {
  'running' => AppStatusChipPalette.forSemantic(
    AppStatusSemantic.inProgress,
    icon: Icons.sync_rounded,
  ),
  'completed' => AppStatusChipPalette.forSemantic(AppStatusSemantic.success),
  'failed' => AppStatusChipPalette.forSemantic(AppStatusSemantic.error),
  'pending' => AppStatusChipPalette.forSemantic(AppStatusSemantic.queued),
  'skipped' => AppStatusChipPalette.muted(icon: Icons.skip_next_rounded),
  _ => AppStatusChipPalette.neutral(),
};
