import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/relative_time_label.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_dialogs.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_magnet_search_launcher.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_check_badge.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

typedef _RowActionEntry = ({
  Key buttonKey,
  Key menuKey,
  IconData icon,
  String label,
  String subtitle,
  bool danger,
  bool disabled,
  VoidCallback onTap,
});

/// 订阅列表单行卡片：直接订阅本行 pending 状态与关联下载任务，双端动作共用同一份定义。
class MovieSubscriptionRow extends ConsumerStatefulWidget {
  const MovieSubscriptionRow({
    super.key,
    required this.item,
    required this.mobile,
    this.selection,
    this.isSkeleton = false,
  });

  final MovieSubscriptionListItemDto item;
  final bool mobile;
  final SelectionController<String>? selection;
  final bool isSkeleton;

  @override
  ConsumerState<MovieSubscriptionRow> createState() =>
      _MovieSubscriptionRowState();
}

class _MovieSubscriptionRowState extends ConsumerState<MovieSubscriptionRow> {
  bool _deleting = false;
  bool _retriggering = false;

  void _openMovie() {
    final movieNumber = widget.item.movieNumber;
    if (widget.mobile) {
      MobileRoutes.movieDetail(movieNumber: movieNumber).push(context);
    } else {
      DesktopRoutes.movieDetail(
        movieNumber: movieNumber,
        fallbackPath: desktopMovieSubscriptionsPath,
      ).push(context);
    }
  }

  void _openDownloads() {
    final movieNumber = widget.item.movieNumber;
    if (widget.mobile) {
      MobileRoutes.downloadTasks(movieNumber: movieNumber).go(context);
    } else {
      DesktopRoutes.downloadTasks(movieNumber: movieNumber).go(context);
    }
  }

  void _openFiles(DownloadTaskDto task) {
    unawaited(
      showDownloadTaskFilesDialog(
        context: context,
        taskId: task.id,
        movieNumber: widget.item.movieNumber,
        title: widget.item.title,
      ),
    );
  }

  void _searchMagnet() => showMovieMagnetSearchDialog(
    context: context,
    movieNumber: widget.item.movieNumber,
  );

  Future<void> _retriggerImport(DownloadTaskDto task) async {
    if (_retriggering) return;
    final managerProvider = movieSubscriptionManagerProvider(
      ref.read(movieSubscriptionStatusSelectionProvider),
    );
    setState(() => _retriggering = true);
    try {
      await ref.read(downloadsApiProvider).triggerDownloadTaskImport(task.id);
      if (!mounted) return;
      showToast(
        AppLocalizations.of(context).subscriptionImportTaskSubmitted,
        tone: AppToastTone.success,
      );
      ref.invalidate(downloadTaskCenterProvider);
      await ref.read(managerProvider.notifier).refresh();
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.subscriptionImportSubmitFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _retriggering = false);
    }
  }

  Future<void> _deleteDownloads() async {
    final tasksProvider = movieDownloadTasksProvider(widget.item.movieNumber);
    final managerProvider = movieSubscriptionManagerProvider(
      ref.read(movieSubscriptionStatusSelectionProvider),
    );
    setState(() => _deleting = true);
    try {
      final currentTasks = await ref.refresh(tasksProvider.future);
      if (!mounted) return;
      if (currentTasks.isEmpty) {
        showToast(
          AppLocalizations.of(context).subscriptionDownloadTaskMissing,
          tone: AppToastTone.warning,
        );
        await ref.read(managerProvider.notifier).refresh();
        return;
      }
      setState(() => _deleting = false);
      final deleteFiles = await showDownloadTaskDeleteDialog(
        context,
        tasks: currentTasks,
      );
      if (!mounted || deleteFiles == null) return;
      await submitBatchOperation(
        context,
        ref,
        operation: BatchOperationType.downloadTaskDelete,
        ids: currentTasks.map((task) => task.id).toList(growable: false),
        deleteFiles: deleteFiles,
      );
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.subscriptionDownloadTasksLoadFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _unsubscribe() async {
    final l10n = AppLocalizations.of(context);
    final managerProvider = movieSubscriptionManagerProvider(
      ref.read(movieSubscriptionStatusSelectionProvider),
    );
    final result = await ref
        .read(managerProvider.notifier)
        .unsubscribe(widget.item.movieNumber);
    showMovieSubscriptionFeedback(result, l10n: l10n);
  }

  List<_RowActionEntry> _buildActions(
    AppLocalizations l10n, {
    required bool hasDownloads,
    required DownloadTaskDto? completedTask,
    required DownloadTaskDto? retriggerTask,
  }) {
    return <_RowActionEntry>[
      if (hasDownloads)
        (
          buttonKey: const Key('movie-subscription-row-downloads'),
          menuKey: const Key('movie-subscription-row-action-downloads'),
          icon: Icons.download_outlined,
          label: l10n.subscriptionActionViewDownloads,
          subtitle: l10n.subscriptionActionViewDownloadsSubtitle,
          danger: false,
          disabled: false,
          onTap: _openDownloads,
        ),
      if (completedTask != null)
        (
          buttonKey: const Key('movie-subscription-row-files'),
          menuKey: const Key('movie-subscription-row-action-files'),
          icon: Icons.folder_open_rounded,
          label: l10n.subscriptionActionViewFiles,
          subtitle: l10n.subscriptionActionViewFilesSubtitle,
          danger: false,
          disabled: false,
          onTap: () => _openFiles(completedTask),
        ),
      if (retriggerTask != null)
        (
          buttonKey: const Key('movie-subscription-row-retrigger-import'),
          menuKey: const Key('movie-subscription-row-action-retrigger-import'),
          icon: Icons.refresh_rounded,
          label: l10n.subscriptionActionRetriggerImport,
          subtitle: l10n.subscriptionActionRetriggerImportSubtitle,
          danger: false,
          disabled: _retriggering,
          onTap: () => unawaited(_retriggerImport(retriggerTask)),
        ),
      (
        buttonKey: const Key('movie-subscription-row-magnet-search'),
        menuKey: const Key('movie-subscription-row-action-magnet-search'),
        icon: Icons.search_rounded,
        label: l10n.subscriptionActionSearchMagnet,
        subtitle: l10n.subscriptionActionSearchMagnetSubtitle,
        danger: false,
        disabled: false,
        onTap: widget.isSkeleton ? () {} : _searchMagnet,
      ),
      if (hasDownloads)
        (
          buttonKey: const Key('movie-subscription-row-delete-downloads'),
          menuKey: const Key('movie-subscription-row-action-delete-downloads'),
          icon: Icons.delete_outline_rounded,
          label: l10n.subscriptionActionDeleteDownloads,
          subtitle: l10n.subscriptionActionDeleteDownloadsSubtitle,
          danger: true,
          disabled: false,
          onTap: () => unawaited(_deleteDownloads()),
        ),
      (
        buttonKey: const Key('movie-subscription-row-unsubscribe'),
        menuKey: const Key('movie-subscription-row-action-unsubscribe'),
        icon: Icons.bookmark_remove_outlined,
        label: l10n.subscriptionActionUnsubscribe,
        subtitle: l10n.subscriptionActionUnsubscribeSubtitle,
        danger: true,
        disabled: false,
        onTap: widget.isSkeleton ? () {} : () => unawaited(_unsubscribe()),
      ),
    ];
  }

  Future<void> _openMobileActions(List<_RowActionEntry> actions) async {
    final number = widget.item.movieNumber.trim();
    final title = widget.item.title.trim();
    final primaryTitle = number.isNotEmpty ? number : title;
    final subtitle = title.isNotEmpty && title != primaryTitle ? title : null;

    final selected = await showAppActionMenu<VoidCallback>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      drawerKey: const Key('movie-subscription-row-actions'),
      title: primaryTitle,
      titleSubtitle: subtitle,
      items: <AppMenuItem<VoidCallback>>[
        for (final action in actions)
          AppMenuItem<VoidCallback>(
            key: action.menuKey,
            value: action.onTap,
            label: action.label,
            subtitle: action.subtitle,
            icon: action.icon,
            tone: action.danger ? AppTextTone.error : AppTextTone.primary,
          ),
      ],
    );
    if (mounted) selected?.call();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final selection = widget.selection;
    final selectionMode = !widget.isSkeleton && (selection?.active ?? false);
    final isSelected = selectionMode && selection!.isSelected(item.movieNumber);

    var isPending = _deleting;
    List<DownloadTaskDto>? tasks;
    if (!widget.isSkeleton) {
      final managerProvider = movieSubscriptionManagerProvider(
        ref.watch(movieSubscriptionStatusSelectionProvider),
      );
      isPending =
          isPending ||
          ref.watch(
            managerProvider.select(
              (asyncState) =>
                  asyncState.value?.isPending(item.movieNumber) ?? false,
            ),
          );
      tasks = ref.watch(movieDownloadTasksProvider(item.movieNumber)).value;
    }

    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final l10n = AppLocalizations.of(context);
    final actions = _buildActions(
      l10n,
      hasDownloads: tasks != null && tasks.isNotEmpty,
      completedTask: tasks?.where((t) => t.state == 'completed').firstOrNull,
      retriggerTask: tasks?.where((t) => t.canRetriggerImport).firstOrNull,
    );
    final onTap = widget.isSkeleton
        ? () {}
        : selection != null
        ? selection.tapHandler(item.movieNumber, _openMovie)
        : _openMovie;

    return AppLeftCoverCard(
      key: Key('movie-subscription-row-${item.movieNumber}'),
      coverWidth: tokens.listRowCoverWidth,
      bodyMinHeight: tokens.listRowCoverHeight,
      bodyPadding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      selected: isSelected,
      onTap: onTap,
      cover: _CoverSlot(
        item: item,
        mobile: widget.mobile,
        selectionMode: selectionMode,
        isSelected: isSelected,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeadingLine(item: item),
          SizedBox(height: spacing.md),
          _SearchProgressLine(item: item),
          if (item.status == MovieSubscriptionStatus.importFailed &&
              item.importStatusLabel?.isNotEmpty == true) ...[
            SizedBox(height: spacing.sm),
            _LastErrorLine(
              movieNumber: item.movieNumber,
              message: item.isImportedMediaRemoved
                  ? l10n.subscriptionImportMediaRemovedHint
                  : l10n.subscriptionImportStatusHint(item.importStatusLabel!),
              keySuffix: 'import-hint',
            ),
          ],
          if (item.lastError?.isNotEmpty ?? false) ...[
            SizedBox(height: spacing.sm),
            _LastErrorLine(
              movieNumber: item.movieNumber,
              message: item.lastError!,
            ),
          ],
          SizedBox(height: spacing.sm),
          _buildFooterLine(
            context,
            l10n: l10n,
            selectionMode: selectionMode,
            isPending: isPending,
            actions: actions,
          ),
        ],
      ),
    );
  }

  Widget _buildFooterLine(
    BuildContext context, {
    required AppLocalizations l10n,
    required bool selectionMode,
    required bool isPending,
    required List<_RowActionEntry> actions,
  }) {
    final item = widget.item;
    final spacing = context.appSpacing;
    final facts = <String>[
      if (item.releaseDate != null)
        l10n.subscriptionReleasedAt(formatAppDate(item.releaseDate!)),
      if (item.subscribedAt != null)
        l10n.subscriptionSubscribedAt(
          formatRelativeTimeLabel(item.subscribedAt!, l10n: l10n),
        ),
      if (item.mediaCount > 0)
        l10n.subscriptionLocalMediaCount(item.mediaCount),
    ];
    final factsLine = Row(
      children: [
        Icon(
          Icons.event_outlined,
          size: context.appComponentTokens.iconSize3xs,
          color: context.appTextPalette.muted,
        ),
        SizedBox(width: spacing.xs),
        Expanded(
          child: Text(
            facts.isEmpty
                ? l10n.subscriptionRowNoReleaseInfo
                : facts.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted,
          ),
        ),
      ],
    );

    if (widget.mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          factsLine,
          if (!selectionMode) ...[
            SizedBox(height: spacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: isPending
                  ? const AppInlineSpinner()
                  : AppIconButton(
                      key: const Key('movie-subscription-row-more'),
                      icon: const Icon(Icons.more_horiz_rounded),
                      size: AppIconButtonSize.compact,
                      tooltip: l10n.subscriptionRowMoreActions,
                      semanticLabel: l10n.subscriptionRowMoreActions,
                      onPressed: widget.isSkeleton
                          ? null
                          : () => unawaited(_openMobileActions(actions)),
                    ),
            ),
          ],
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: factsLine),
        if (!selectionMode) ...[
          SizedBox(width: spacing.sm),
          if (isPending)
            const AppInlineSpinner()
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in actions)
                  AppIconButton(
                    key: action.buttonKey,
                    icon: Icon(action.icon),
                    size: AppIconButtonSize.compact,
                    tooltip: action.label,
                    semanticLabel: action.label,
                    onPressed: action.disabled ? null : action.onTap,
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _CoverSlot extends StatelessWidget {
  const _CoverSlot({
    required this.item,
    required this.mobile,
    required this.selectionMode,
    required this.isSelected,
  });

  final MovieSubscriptionListItemDto item;
  final bool mobile;
  final bool selectionMode;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final url = mobile ? item.preferredCoverUrl : item.wideCoverUrl;
    final fit = mobile
        ? (item.usesThinCover ? BoxFit.cover : BoxFit.contain)
        : (item.hasWideCover ? BoxFit.cover : BoxFit.contain);
    final image = url != null && url.isNotEmpty
        ? MaskedImage(
            key: Key('movie-subscription-cover-${item.movieNumber}'),
            url: url,
            fit: fit,
          )
        : Container(
            key: Key(
              'movie-subscription-cover-placeholder-${item.movieNumber}',
            ),
            color: context.appColors.surfaceMuted,
            alignment: Alignment.center,
            child: Icon(
              Icons.movie_creation_outlined,
              size: context.appComponentTokens.iconSize2xl,
              color: context.appTextPalette.muted,
            ),
          );
    if (!selectionMode) return image;
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        PositionedDirectional(
          top: context.appSpacing.sm,
          start: context.appSpacing.sm,
          child: SelectionCheckBadge(isSelected: isSelected),
        ),
      ],
    );
  }
}

class _HeadingLine extends StatelessWidget {
  const _HeadingLine({required this.item});

  final MovieSubscriptionListItemDto item;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.movieNumber,
                key: Key('movie-subscription-row-number-${item.movieNumber}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.bodyBold,
              ),
              SizedBox(height: spacing.xs),
              Text(
                item.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.caption,
              ),
            ],
          ),
        ),
        SizedBox(width: spacing.sm),
        AppStatusChip(
          key: Key('movie-subscription-row-status-${item.movieNumber}'),
          label: item.displayStatusLabel(AppLocalizations.of(context)),
          palette: _statusPalette(item),
          dense: true,
        ),
      ],
    );
  }
}

AppStatusChipPalette _statusPalette(MovieSubscriptionListItemDto item) {
  if (item.isImportedMediaRemoved) {
    return AppStatusChipPalette.muted(icon: Icons.link_off_rounded);
  }
  return switch (item.status) {
    MovieSubscriptionStatus.imported => AppStatusChipPalette.success(),
    MovieSubscriptionStatus.importFailed => AppStatusChipPalette.error(),
    MovieSubscriptionStatus.downloading => AppStatusChipPalette.info(
      icon: Icons.download_outlined,
    ),
    MovieSubscriptionStatus.exhausted => AppStatusChipPalette.warning(
      icon: Icons.search_off_rounded,
    ),
    MovieSubscriptionStatus.failed => AppStatusChipPalette.error(),
    MovieSubscriptionStatus.missing => AppStatusChipPalette.neutral(
      icon: Icons.search_rounded,
    ),
    MovieSubscriptionStatus.pending => AppStatusChipPalette.forSemantic(
      AppStatusSemantic.queued,
    ),
    MovieSubscriptionStatus.unknown => AppStatusChipPalette.neutral(
      icon: Icons.help_outline_rounded,
    ),
  };
}

class _SearchProgressLine extends StatelessWidget {
  const _SearchProgressLine({required this.item});

  final MovieSubscriptionListItemDto item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = context.appText.captionMuted;
    final showProgress = switch (item.status) {
      MovieSubscriptionStatus.pending ||
      MovieSubscriptionStatus.missing ||
      MovieSubscriptionStatus.failed ||
      MovieSubscriptionStatus.exhausted => true,
      _ => false,
    };
    return Wrap(
      spacing: context.appSpacing.sm,
      runSpacing: context.appSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showProgress) ...[
          if (item.isFresh)
            Text(l10n.subscriptionNewMovieSearching, style: style)
          else if (item.status == MovieSubscriptionStatus.exhausted)
            Text(
              l10n.subscriptionSearchedTimes(item.attemptCount),
              style: style,
            )
          else if (item.attemptCount > 0 &&
              item.attemptCount < item.attemptLimit)
            Text(
              l10n.subscriptionRetryBeforeGivingUp(
                item.attemptLimit - item.attemptCount,
              ),
              style: style,
            ),
          Text(
            item.lastSearchedAt == null
                ? l10n.subscriptionNotSearched
                : l10n.subscriptionLastSearchedAt(
                    formatRelativeTimeLabel(item.lastSearchedAt!, l10n: l10n),
                  ),
            style: style,
          ),
        ],
        if (item.deadDownloadTaskCount > 0)
          AppBadge(
            key: Key('movie-subscription-row-dead-${item.movieNumber}'),
            label: l10n.subscriptionDeadTorrents(item.deadDownloadTaskCount),
            tone: AppBadgeTone.warning,
            size: AppBadgeSize.compact,
          ),
      ],
    );
  }
}

class _LastErrorLine extends StatelessWidget {
  const _LastErrorLine({
    required this.movieNumber,
    required this.message,
    this.keySuffix = 'error',
  });

  final String movieNumber;
  final String message;
  final String keySuffix;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: context.appComponentTokens.iconSize3xs,
            color: context.appTextPalette.error,
          ),
          SizedBox(width: context.appSpacing.xs),
          Expanded(
            child: Text(
              message,
              key: Key('movie-subscription-row-$keySuffix-$movieNumber'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.captionError,
            ),
          ),
        ],
      ),
    );
  }
}
