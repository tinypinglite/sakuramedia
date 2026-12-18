import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';
import 'package:sakuramedia/features/activity/widgets/activity_job_overview_card.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/activity/widgets/activity_task_format.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_wrap.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';

/// 概览中的可执行任务区：常用任务采用 Bento 卡片网格，系统与插件任务采用分组列表卡。
class ActivityExecutableJobsSliver extends ConsumerWidget {
  const ActivityExecutableJobsSliver({
    super.key,
    required this.isInitialLoading,
    required this.onTriggerJob,
    this.onEditSchedule,
  });

  final bool isInitialLoading;
  final Future<void> Function(JobMetadataDto job) onTriggerJob;
  final Future<void> Function(JobMetadataDto job)? onEditSchedule;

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

    return SliverMainAxisGroup(
      slivers: _buildBody(
        context,
        l10n: l10n,
        jobs: jobs,
        errorMessage: view.errorMessage,
        triggeringTaskKeys: view.triggeringTaskKeys,
        isLoading: isLoading,
        pluginNames: pluginNames,
        onRefresh: notifier.refreshJobs,
      ),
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
      final placeholders = jobMetadataPlaceholders(count: 5);
      return [
        SliverToBoxAdapter(
          child: _ActivitySectionHeader(
            title: l10n.activityCommonTasks,
            subtitle: l10n.activityCommonTasksSubtitle,
            countLabel: l10n.activityJobsLoading,
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
        AppSkeletonizer.sliver(
          enabled: true,
          child: AppAdaptiveCardWrapSliver<JobMetadataDto>(
            items: placeholders.sublist(0, 3),
            orientation: AppCardGridOrientation.mixed,
            minColumns: 1,
            maxColumns: 3,
            stretchRows: true,
            itemBuilder: (context, job, _) => ActivityJobOverviewCard(
              job: job,
              icon: activityJobIcon(job.taskKey),
              emphasizeIcon: true,
              isTriggering: false,
              onTrigger: () {},
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.xl)),
        SliverToBoxAdapter(
          child: _ActivitySectionHeader(
            icon: Icons.tune_rounded,
            title: l10n.activityFilterSystemTasks,
            countLabel: l10n.activityJobsLoading,
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
        AppSkeletonizer.sliver(
          enabled: true,
          child: SliverToBoxAdapter(
            child: _GroupedJobsListCard(
              jobs: placeholders.sublist(3),
              isPlugin: false,
              triggeringTaskKeys: const <String>{},
              onTriggerJob: (_) async {},
            ),
          ),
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
          SliverToBoxAdapter(child: SizedBox(height: spacing.xl)),
      ],
    ];
  }

  List<Widget> _buildSectionSlivers(
    BuildContext context, {
    required ActivityJobSection section,
    required Map<String, String> pluginNames,
    required Set<String> triggeringTaskKeys,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final sectionKey = section.kind == ActivityJobSectionKind.plugin
        ? 'activity-job-section-plugin-${section.pluginId}'
        : 'activity-job-section-${section.kind.name}';
    final countLabel = l10n.activitySectionItemCount(section.jobs.length);

    if (section.kind == ActivityJobSectionKind.common) {
      return [
        SliverToBoxAdapter(
          child: _ActivitySectionHeader(
            key: Key(sectionKey),
            title: l10n.activityCommonTasks,
            subtitle: l10n.activityCommonTasksSubtitle,
            countLabel: countLabel,
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
        AppAdaptiveCardWrapSliver<JobMetadataDto>(
          key: Key('$sectionKey-grid'),
          items: section.jobs,
          orientation: AppCardGridOrientation.mixed,
          minColumns: 1,
          maxColumns: 3,
          stretchRows: true,
          itemBuilder: (context, job, _) => ActivityJobOverviewCard(
            job: job,
            icon: activityJobIcon(job.taskKey),
            emphasizeIcon: true,
            isTriggering: triggeringTaskKeys.contains(job.taskKey),
            onTrigger: () => onTriggerJob(job),
            onEditSchedule: onEditSchedule != null &&
                    job.isScheduled &&
                    job.disabledReason == null
                ? () => onEditSchedule!(job)
                : null,
          ),
        ),
      ];
    }

    final isPlugin = section.kind == ActivityJobSectionKind.plugin;
    final title = isPlugin
        ? l10n.activityPluginSectionTitle(
            activityPluginDisplayName(section.pluginId ?? '', pluginNames),
          )
        : l10n.activityFilterSystemTasks;

    return [
      SliverToBoxAdapter(
        child: _ActivitySectionHeader(
          key: Key(sectionKey),
          icon: isPlugin ? Icons.extension_outlined : Icons.tune_rounded,
          title: title,
          countLabel: countLabel,
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
      SliverToBoxAdapter(
        child: _GroupedJobsListCard(
          key: Key('$sectionKey-grid'),
          jobs: section.jobs,
          isPlugin: isPlugin,
          triggeringTaskKeys: triggeringTaskKeys,
          onTriggerJob: onTriggerJob,
          onEditSchedule: onEditSchedule,
        ),
      ),
    ];
  }
}

class _ActivitySectionHeader extends StatelessWidget {
  const _ActivitySectionHeader({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.countLabel,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final String countLabel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: context.appComponentTokens.iconSize2xs,
            color: context.appTextPalette.muted,
          ),
          SizedBox(width: spacing.sm),
        ],
        Expanded(
          child: Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tooltip(
                message: title,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionStrong,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
            ],
          ),
        ),
        SizedBox(width: spacing.md),
        Text(countLabel, style: context.appText.captionMuted),
      ],
    );
  }
}

class _GroupedJobsListCard extends StatelessWidget {
  const _GroupedJobsListCard({
    super.key,
    required this.jobs,
    required this.isPlugin,
    required this.triggeringTaskKeys,
    required this.onTriggerJob,
    this.onEditSchedule,
  });

  final List<JobMetadataDto> jobs;
  final bool isPlugin;
  final Set<String> triggeringTaskKeys;
  final Future<void> Function(JobMetadataDto job) onTriggerJob;
  final Future<void> Function(JobMetadataDto job)? onEditSchedule;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final dividerIndent =
        spacing.lg + ActivityJobListRow.iconBoxSize(context) + spacing.md;
    return AppSettingsGroup(
      dividerIndent: dividerIndent,
      children: [
        for (final job in jobs)
          ActivityJobListRow(
            job: job,
            icon: activityJobIcon(job.taskKey, isPlugin: isPlugin),
            isTriggering: triggeringTaskKeys.contains(job.taskKey),
            onTrigger: () => onTriggerJob(job),
            onEditSchedule: onEditSchedule != null &&
                    job.isScheduled &&
                    job.disabledReason == null
                ? () => onEditSchedule!(job)
                : null,
          ),
      ],
    );
  }
}
