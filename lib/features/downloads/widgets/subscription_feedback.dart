import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/presentation/actor_subscription_toggle_result.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/presentation/movie_subscription_toggle_result.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

String? movieSubscriptionFeedbackMessage(
  MovieSubscriptionToggleResult result, {
  required AppLocalizations l10n,
}) => switch (result.status) {
  MovieSubscriptionToggleStatus.subscribed =>
    l10n.subscriptionFeedbackMovieSubscribed,
  MovieSubscriptionToggleStatus.unsubscribed =>
    l10n.subscriptionFeedbackMovieUnsubscribed,
  MovieSubscriptionToggleStatus.blockedByMedia =>
    l10n.subscriptionFeedbackMovieBlockedByMedia,
  MovieSubscriptionToggleStatus.failed => result.message,
  MovieSubscriptionToggleStatus.ignored => null,
};

String? actorSubscriptionFeedbackMessage(
  ActorSubscriptionToggleResult result, {
  required AppLocalizations l10n,
}) => switch (result.status) {
  ActorSubscriptionToggleStatus.subscribed =>
    l10n.subscriptionFeedbackActorSubscribed,
  ActorSubscriptionToggleStatus.unsubscribed =>
    l10n.subscriptionFeedbackActorUnsubscribed,
  ActorSubscriptionToggleStatus.failed => result.message,
  ActorSubscriptionToggleStatus.ignored => null,
};

void showMovieSubscriptionFeedback(
  MovieSubscriptionToggleResult result, {
  required AppLocalizations l10n,
}) {
  _showFeedback(
    movieSubscriptionFeedbackMessage(result, l10n: l10n),
    tone: switch (result.status) {
      MovieSubscriptionToggleStatus.subscribed ||
      MovieSubscriptionToggleStatus.unsubscribed => AppToastTone.success,
      MovieSubscriptionToggleStatus.blockedByMedia => AppToastTone.warning,
      MovieSubscriptionToggleStatus.failed => AppToastTone.error,
      MovieSubscriptionToggleStatus.ignored => AppToastTone.info,
    },
  );
}

void showActorSubscriptionFeedback(
  ActorSubscriptionToggleResult result, {
  required AppLocalizations l10n,
}) {
  _showFeedback(
    actorSubscriptionFeedbackMessage(result, l10n: l10n),
    tone: switch (result.status) {
      ActorSubscriptionToggleStatus.subscribed ||
      ActorSubscriptionToggleStatus.unsubscribed => AppToastTone.success,
      ActorSubscriptionToggleStatus.failed => AppToastTone.error,
      ActorSubscriptionToggleStatus.ignored => AppToastTone.info,
    },
  );
}

/// 女优订阅切换 + 统一 toast 反馈，供各女优卡片入口复用。
Future<void> toggleActorSubscriptionWithFeedback(
  BuildContext context,
  WidgetRef ref, {
  required int actorId,
  required bool isSubscribed,
}) async {
  final result = await ref
      .read(actorSubscriptionToggleProvider.notifier)
      .toggle(actorId: actorId, isSubscribed: isSubscribed);
  if (context.mounted) {
    showActorSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }
}

void _showFeedback(String? message, {required AppToastTone tone}) {
  if (message != null && message.isNotEmpty) showToast(message, tone: tone);
}

/// 影片批量订阅/取消订阅结果反馈：摘要 toast + 跳过清单弹层 + 可选强制删除媒体并取消订阅。
Future<MovieSubscriptionBatchToggleResult> showMovieSubscriptionBatchFeedback(
  BuildContext context,
  MovieSubscriptionBatchToggleResult result, {
  required bool subscribe,
}) async {
  final l10n = AppLocalizations.of(context);

  if (result.hasError) {
    showToast(
      result.errorMessage ??
          (subscribe
              ? l10n.subscriptionBatchSubscribeFailed
              : l10n.errorBatchUnsubscribeMoviesFailed),
      tone: AppToastTone.error,
    );
    return result;
  }

  if (result.skippedCount == 0) {
    if (result.updatedCount > 0) {
      showToast(
        subscribe
            ? l10n.subscriptionBatchSubscribedCount(result.updatedCount)
            : l10n.subscriptionBatchUnsubscribedCount(result.updatedCount),
        tone: AppToastTone.success,
      );
    }
    return result;
  }

  if (result.updatedCount > 0) {
    showToast(
      subscribe
          ? l10n.subscriptionBatchSubscribedPartial(
              result.updatedCount,
              result.skippedCount,
            )
          : l10n.subscriptionBatchUnsubscribedPartial(
              result.updatedCount,
              result.skippedCount,
            ),
      tone: AppToastTone.warning,
    );
  } else {
    showToast(
      l10n.subscriptionBatchSkippedCount(result.skippedCount),
      tone: AppToastTone.info,
    );
  }

  if (!context.mounted) return result;

  final force = await showAppAdaptiveModal<bool>(
    context: context,
    modalKey: const Key('movie-list-batch-skipped-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthSm,
    mobileMaxHeightFactor: 0.85,
    builder: (_) => _MovieSubscriptionBatchSkippedContent(
      result: result,
      subscribe: subscribe,
    ),
  );
  if (force != true || !context.mounted) return result;

  final executor = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(movieSubscriptionToggleProvider.notifier);
  MovieSubscriptionBatchToggleResult? forcedResult;
  final progress = ValueNotifier<MovieForceUnsubscribeProgress?>(null);
  var showProgress = true;
  late final bool confirmed;
  try {
    confirmed = await showAppConfirmDialog(
      context,
      title: l10n.subscriptionForceUnsubscribeTitle,
      message: l10n.subscriptionForceUnsubscribeMessage(
        result.skippedHasMediaNumbers.length,
      ),
      confirmLabel: l10n.subscriptionForceUnsubscribeConfirmLabel,
      danger: true,
      dialogKey: const Key('movie-batch-force-unsubscribe-dialog'),
      confirmKey: const Key('movie-batch-force-unsubscribe-confirm'),
      extraContent: ValueListenableBuilder<MovieForceUnsubscribeProgress?>(
        valueListenable: progress,
        builder: (context, current, _) {
          if (current == null) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: context.appRadius.smBorder,
                child: LinearProgressIndicator(
                  key: const Key('movie-batch-force-unsubscribe-progress'),
                  value: current.value,
                  backgroundColor: context.appColors.surfaceMuted,
                ),
              ),
              SizedBox(height: context.appSpacing.sm),
              Text(
                current.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.appText.caption,
              ),
            ],
          );
        },
      ),
      onConfirm: () async {
        forcedResult = await executor.forceUnsubscribeBatch(
          result.skippedHasMediaNumbers,
          onProgress: (value) {
            if (showProgress) progress.value = value;
          },
        );
      },
    );
  } finally {
    showProgress = false;
    progress.dispose();
  }
  final forced = forcedResult;
  if (!confirmed || forced == null) return result;
  if (forced.hasError) {
    showToast(forced.errorMessage!, tone: AppToastTone.error);
    return result;
  }
  final combined = MovieSubscriptionBatchToggleResult(
    requestedCount: result.requestedCount,
    updatedCount: result.updatedCount + forced.updatedCount,
    skippedMovieNotFoundNumbers: <String>[
      ...result.skippedMovieNotFoundNumbers,
      ...forced.skippedMovieNotFoundNumbers,
    ],
    skippedHasMediaNumbers: forced.skippedHasMediaNumbers,
  );
  if (!context.mounted) return combined;
  return showMovieSubscriptionBatchFeedback(
    context,
    combined,
    subscribe: false,
  );
}

class _MovieSubscriptionBatchSkippedContent extends StatelessWidget {
  const _MovieSubscriptionBatchSkippedContent({
    required this.result,
    required this.subscribe,
  });

  final MovieSubscriptionBatchToggleResult result;
  final bool subscribe;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final subtitle = result.updatedCount > 0
        ? (subscribe
              ? l10n.subscriptionBatchSubscribedSkippedSummary(
                  result.updatedCount,
                  result.skippedCount,
                )
              : l10n.subscriptionBatchUnsubscribedSkippedSummary(
                  result.updatedCount,
                  result.skippedCount,
                ))
        : l10n.subscriptionBatchAllSkippedSummary(result.skippedCount);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.subscriptionBatchSkippedTitle, style: context.appText.title),
        SizedBox(height: spacing.xs),
        Text(subtitle, style: context.appText.bodySoft),
        SizedBox(height: spacing.lg),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.skippedHasMediaNumbers.isNotEmpty)
                  _SkippedNumbersGroup(
                    header: l10n.subscriptionBatchSkippedHasMediaHeader,
                    numbers: result.skippedHasMediaNumbers,
                  ),
                if (result.skippedHasMediaNumbers.isNotEmpty &&
                    result.skippedMovieNotFoundNumbers.isNotEmpty)
                  SizedBox(height: spacing.lg),
                if (result.skippedMovieNotFoundNumbers.isNotEmpty)
                  _SkippedNumbersGroup(
                    header: l10n.subscriptionBatchSkippedNotFoundHeader,
                    numbers: result.skippedMovieNotFoundNumbers,
                  ),
              ],
            ),
          ),
        ),
        if (!subscribe && result.skippedHasMediaNumbers.isNotEmpty) ...[
          SizedBox(height: spacing.lg),
          AppButton(
            key: const Key('movie-batch-force-unsubscribe-button'),
            label: l10n.subscriptionBatchForceDeleteLabel,
            variant: AppButtonVariant.danger,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ],
    );
  }
}

class _SkippedNumbersGroup extends StatelessWidget {
  const _SkippedNumbersGroup({required this.header, required this.numbers});

  final String header;
  final List<String> numbers;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$header · ${AppLocalizations.of(context).subscriptionSkippedNumbersCount(numbers.length)}',
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.sm),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: [
            for (final number in numbers)
              AppBadge(label: number, tone: AppBadgeTone.neutral),
          ],
        ),
      ],
    );
  }
}
