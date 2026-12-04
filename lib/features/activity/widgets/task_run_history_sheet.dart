import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/providers/task_run_history_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_run_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_selectable_text_scroll_configuration.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 单个任务的全量运行记录弹层（桌面弹窗 / 移动整屏抽屉）。
Future<void> showTaskRunHistorySheet(
  BuildContext context, {
  required String taskKey,
  required String taskName,
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('activity-history-sheet'),
    desktopWidth: context.appLayoutTokens.dialogWidthLg,
    mobileHeightFactor: 1,
    showDesktopCloseButton: true,
    showDrawerHandle: false,
    builder: (_) => TaskRunHistorySheet(taskKey: taskKey, taskName: taskName),
  );
}

class TaskRunHistorySheet extends ConsumerWidget {
  const TaskRunHistorySheet({
    super.key,
    required this.taskKey,
    required this.taskName,
  });

  final String taskKey;
  final String taskName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final provider = taskRunHistoryProvider(taskKey);
    final async = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);

    final body = async.when(
      loading: () => AppSkeletonizer(
        enabled: true,
        child: Column(
          key: const Key('activity-history-loading'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final run in taskRunPlaceholders(count: 3, l10n: l10n)) ...[
              ActivityTaskRunCard(taskRun: run),
              SizedBox(height: spacing.md),
            ],
          ],
        ),
      ),
      error: (error, _) => AppErrorState(
        key: const Key('activity-history-error'),
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          error,
          fallback: l10n.errorActivityLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => ref.invalidate(provider),
        retryKey: const Key('activity-history-retry-button'),
      ),
      data: (data) => _buildList(context, data, notifier, isDrawer: isDrawer),
    );

    return Column(
      key: const Key('activity-history-sheet-content'),
      mainAxisSize: isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(right: spacing.xxl),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.activityTaskRunHistoryTitle,
                      style: context.appText.subtitle,
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      taskName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.md),
              AppTextButton(
                key: const Key('activity-history-refresh'),
                label: l10n.commonRefresh,
                icon: const Icon(Icons.refresh_rounded),
                size: AppTextButtonSize.xSmall,
                isLoading:
                    async.isLoading || (async.value?.isRefreshing ?? false),
                onPressed: notifier.refresh,
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.lg),
        if (async.value?.refreshErrorMessage case final errorMessage?) ...[
          AppInlineErrorBanner(
            key: const Key('activity-history-refresh-error'),
            message: errorMessage,
            tone: AppInlineErrorTone.error,
            onRetry: notifier.refresh,
          ),
          SizedBox(height: spacing.md),
        ],
        if (isDrawer) Expanded(child: body) else Flexible(child: body),
      ],
    );
  }

  Widget _buildList(
    BuildContext context,
    TaskRunHistoryState state,
    TaskRunHistory notifier, {
    required bool isDrawer,
  }) {
    final l10n = AppLocalizations.of(context);
    final paged = state.paged;
    if (paged.items.isEmpty) {
      return AppEmptyState(
        key: const Key('activity-history-empty'),
        message: l10n.activityHistoryEmpty,
      );
    }
    final list = AppSelectableTextScrollConfiguration(
      child: AppPagedLoadMoreScope(
        canLoadMore: () => state.canAutoLoadMore,
        onLoadMore: notifier.loadMore,
        child: ListView.separated(
          key: const Key('activity-history-list'),
          shrinkWrap: !isDrawer,
          itemCount: paged.items.length + (paged.hasMore ? 1 : 0),
          separatorBuilder: (_, _) => SizedBox(height: context.appSpacing.md),
          itemBuilder: (context, index) {
            if (index >= paged.items.length) {
              return AppPagedLoadMoreFooter(
                isLoading: paged.isLoadingMore,
                errorMessage: paged.loadMoreErrorMessage,
                onRetry: notifier.loadMore,
              );
            }
            return RepaintBoundary(
              child: ActivityTaskRunCard(
                taskRun: paged.items[index],
                showFullResult: true,
              ),
            );
          },
        ),
      ),
    );
    if (isDrawer) return list;
    final maxListHeight = math.max(
      420.0,
      MediaQuery.sizeOf(context).height * 0.65,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxListHeight),
      child: list,
    );
  }
}
