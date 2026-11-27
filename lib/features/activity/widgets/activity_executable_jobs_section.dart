import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_job_overview_card.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_wrap.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';

/// 概览中的可执行任务区：常用 / 系统 / 各插件分组。
class ActivityExecutableJobsSliver extends ConsumerWidget {
  const ActivityExecutableJobsSliver({
    super.key,
    required this.isInitialLoading,
    required this.onTriggerJob,
  });

  final bool isInitialLoading;
  final Future<void> Function(JobMetadataDto job) onTriggerJob;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(
      activityCenterProvider.select((async) {
        final s = async.value;
        return (
          jobs: s?.jobs ?? const <JobMetadataDto>[],
          isLoading: s?.isLoadingJobs ?? false,
          errorMessage: s?.jobErrorMessage,
          triggeringTaskKeys: s?.triggeringTaskKeys ?? const <String>{},
        );
      }),
    );
    final notifier = ref.read(activityCenterProvider.notifier);
    final isLoading = isInitialLoading || view.isLoading;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final jobs = visibleActivityJobs(view.jobs, statsEnabled: statsEnabled);
    final hasPluginJob = jobs.any((j) => (j.pluginId ?? '').trim().isNotEmpty);
    final pluginNames = hasPluginJob
        ? activityPluginDisplayNames(
            ref.watch(pluginsProvider).value?.plugins ?? const [],
          )
        : const <String, String>{};
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    final countLabel = isLoading && jobs.isEmpty
        ? l10n.activityJobsLoading
        : view.errorMessage != null && jobs.isEmpty
        ? l10n.activityJobsLoadFailed
        : jobs.isEmpty
        ? l10n.activityJobsEmpty
        : l10n.activityJobsCount(jobs.length);

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Wrap(
            key: const Key('activity-executable-jobs-toolbar'),
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.activityExecutableJobsTitle,
                style: context.appText.subtitle,
              ),
              AppBadge(
                key: const Key('activity-executable-jobs-count'),
                label: countLabel,
                size: AppBadgeSize.compact,
                tone: AppBadgeTone.neutral,
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
        ..._buildBody(
          context,
          l10n: l10n,
          jobs: jobs,
          errorMessage: view.errorMessage,
          triggeringTaskKeys: view.triggeringTaskKeys,
          isLoading: isLoading,
          pluginNames: pluginNames,
          onRefresh: notifier.refreshJobs,
        ),
      ],
    );
  }

  List<Widget> _buildBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required List<JobMetadataDto> jobs,
    required String? errorMessage,
    required Set<String> triggeringTaskKeys,
    required bool isLoading,
    required Map<String, String> pluginNames,
    required Future<void> Function() onRefresh,
  }) {
    final spacing = context.appSpacing;
    if (isLoading && jobs.isEmpty) {
      final placeholders = jobMetadataPlaceholders(count: 4);
      return [
        ..._buildSkeletonGroup(
          context,
          title: l10n.activityCommonTasks,
          countLabel: l10n.activityJobsLoading,
          items: placeholders.sublist(0, 2),
          icon: Icons.bolt_rounded,
          emphasizeIcon: true,
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
        ..._buildSkeletonGroup(
          context,
          title: l10n.activityFilterSystemTasks,
          countLabel: l10n.activityJobsLoading,
          items: placeholders.sublist(2),
          icon: Icons.tune_rounded,
          emphasizeIcon: false,
        ),
      ];
    }
    if (errorMessage != null && jobs.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: AppErrorState(
            key: const Key('activity-jobs-overview-error'),
            title: l10n.baseActionFailed,
            message: errorMessage,
            onRetry: onRefresh,
            retryKey: const Key('activity-jobs-overview-retry'),
          ),
        ),
      ];
    }
    if (jobs.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: AppEmptyState(
            key: const Key('activity-jobs-overview-empty'),
            message: l10n.activityExecutableJobsEmpty,
          ),
        ),
      ];
    }

    final sections = buildActivityJobSections(jobs);
    return [
      if (errorMessage != null) ...[
        SliverToBoxAdapter(
          child: AppInlineErrorBanner(
            message: errorMessage,
            onRetry: onRefresh,
            retryKey: const Key('activity-jobs-overview-retry'),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
      ],
      for (var i = 0; i < sections.length; i++) ...[
        ..._buildSectionSlivers(
          context,
          section: sections[i],
          pluginNames: pluginNames,
          triggeringTaskKeys: triggeringTaskKeys,
        ),
        if (i < sections.length - 1)
          SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
      ],
    ];
  }

  List<Widget> _buildSkeletonGroup(
    BuildContext context, {
    required String title,
    required String countLabel,
    required List<JobMetadataDto> items,
    required IconData icon,
    required bool emphasizeIcon,
  }) => [
    SliverToBoxAdapter(
      child: _JobSectionHeader(title: title, countLabel: countLabel),
    ),
    SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.sm)),
    AppSkeletonizer.sliver(
      enabled: true,
      child: AppAdaptiveCardWrapSliver<JobMetadataDto>(
        items: items,
        orientation: AppCardGridOrientation.mixed,
        minColumns: 1,
        maxColumns: 2,
        stretchRows: true,
        itemBuilder: (context, job, _) => ActivityJobOverviewCard(
          job: job,
          icon: icon,
          emphasizeIcon: emphasizeIcon,
          isTriggering: false,
          onTrigger: () {},
        ),
      ),
    ),
  ];

  List<Widget> _buildSectionSlivers(
    BuildContext context, {
    required ActivityJobSection section,
    required Map<String, String> pluginNames,
    required Set<String> triggeringTaskKeys,
  }) {
    final l10n = AppLocalizations.of(context);
    final (title, icon) = switch (section.kind) {
      ActivityJobSectionKind.common => (
        l10n.activityCommonTasks,
        Icons.bolt_rounded,
      ),
      ActivityJobSectionKind.system => (
        l10n.activityFilterSystemTasks,
        Icons.tune_rounded,
      ),
      ActivityJobSectionKind.plugin => (
        activityPluginDisplayName(section.pluginId ?? '', pluginNames),
        Icons.extension_rounded,
      ),
    };
    final sectionKey = section.kind == ActivityJobSectionKind.plugin
        ? 'activity-job-section-plugin-${section.pluginId}'
        : 'activity-job-section-${section.kind.name}';

    return [
      SliverToBoxAdapter(
        child: _JobSectionHeader(
          key: Key(sectionKey),
          title: title,
          countLabel: l10n.activityJobsCount(section.jobs.length),
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.sm)),
      AppAdaptiveCardWrapSliver<JobMetadataDto>(
        key: Key('$sectionKey-grid'),
        items: section.jobs,
        orientation: AppCardGridOrientation.mixed,
        minColumns: 1,
        maxColumns: 2,
        stretchRows: true,
        itemBuilder: (context, job, _) => ActivityJobOverviewCard(
          job: job,
          icon: icon,
          emphasizeIcon: section.kind == ActivityJobSectionKind.common,
          isTriggering: triggeringTaskKeys.contains(job.taskKey),
          onTrigger: () => onTriggerJob(job),
        ),
      ),
    ];
  }
}

class _JobSectionHeader extends StatelessWidget {
  const _JobSectionHeader({
    super.key,
    required this.title,
    required this.countLabel,
  });

  final String title;
  final String countLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: title,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodyBold,
            ),
          ),
        ),
        SizedBox(width: context.appSpacing.md),
        Text(countLabel, style: context.appText.caption),
      ],
    );
  }
}
