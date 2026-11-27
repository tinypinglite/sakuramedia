import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 活动/通知加载态占位数据：真实 DTO + [BoneMock] 文案，
/// 供 `AppSkeletonizer` 渲染与真实卡片同形的静态骨架。
///
/// 通知占位一律 `isRead: true`，避免构建后触发已读上报副作用。
List<ActivityNotificationDto> activityNotificationPlaceholders({
  int count = 5,
}) {
  return List<ActivityNotificationDto>.generate(
    count,
    (index) => ActivityNotificationDto(
      id: -1 - index,
      category: 'task',
      title: BoneMock.words(2),
      content: BoneMock.words(8),
      eventType: 'task_finished',
      dedupeKey: null,
      resourceType: null,
      resourceId: null,
      isRead: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
      relatedTaskRunId: null,
      relatedResourceType: null,
      relatedResourceId: null,
    ),
    growable: false,
  );
}

/// 可执行任务弹窗加载态占位任务：真实 [JobMetadataDto] + [BoneMock] 文案，
/// 无参数 Schema / 运行记录，供 `AppSkeletonizer` 渲染与真实任务卡同形的骨架。
List<JobMetadataDto> jobMetadataPlaceholders({int count = 3}) {
  return List<JobMetadataDto>.generate(
    count,
    (index) => JobMetadataDto(
      taskKey: 'job-placeholder-${index + 1}',
      logName: BoneMock.words(2),
      cliName: 'placeholder-${index + 1}',
      cliHelp: BoneMock.words(3),
      cronSetting: '',
      cronExpr: '',
      manualTriggerAllowed: true,
      paramsSchema: null,
      lastTaskRun: null,
    ),
    growable: false,
  );
}

List<TaskRunDto> taskRunPlaceholders({
  int count = 3,
  bool finished = true,
  required AppLocalizations l10n,
}) {
  return List<TaskRunDto>.generate(
    count,
    (index) => TaskRunDto(
      id: -1 - index,
      taskKey: 'task-$index',
      taskName: BoneMock.words(2),
      triggerType: 'manual',
      // 不用 running / pending，避免占位卡渲染动画进度条。
      state: finished ? 'completed' : 'failed',
      progressCurrent: 10,
      progressTotal: 10,
      progressText: null,
      resultText: finished
          ? l10n.activityTaskStateCompleted
          : l10n.activityTaskStateFailed,
      resultSummary: null,
      errorMessage: null,
      startedAt: DateTime(2026, 1, 1),
      finishedAt: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
    growable: false,
  );
}

/// 互动数同步任务；未绑定互动数来源时不在可执行任务里展示。
const String movieStatsSyncTaskKey = 'movie_stats_sync';

List<JobMetadataDto> visibleActivityJobs(
  List<JobMetadataDto> jobs, {
  required bool statsEnabled,
}) {
  if (statsEnabled) return jobs;
  return <JobMetadataDto>[
    for (final job in jobs)
      if (job.taskKey != movieStatsSyncTaskKey) job,
  ];
}

/// 概览固定展示的常用任务；顺序即卡片顺序。
const List<String> activityCommonJobKeys = <String>[
  'actor_subscription_sync',
  'subscribed_movie_auto_download',
  'download_task_sync',
  'download_task_auto_import',
  'media_thumbnail_generation',
  'image_search_index',
  'media_file_scan',
];

enum ActivityJobSectionKind { common, system, plugin }

@immutable
class ActivityJobSection {
  ActivityJobSection({
    required this.kind,
    required List<JobMetadataDto> jobs,
    this.pluginId,
  }) : jobs = List<JobMetadataDto>.unmodifiable(jobs);

  final ActivityJobSectionKind kind;
  final String? pluginId;
  final List<JobMetadataDto> jobs;
}

/// 常用任务 → 系统任务 → 各插件任务。
///
/// 常用项只从系统任务里取；各分段内部保持接口顺序，插件分段按首次出现顺序。
List<ActivityJobSection> buildActivityJobSections(List<JobMetadataDto> jobs) {
  final systemJobs = jobs
      .where((job) => (job.pluginId ?? '').trim().isEmpty)
      .toList(growable: false);
  final systemJobsByKey = <String, JobMetadataDto>{
    for (final job in systemJobs) job.taskKey: job,
  };
  final commonJobs = <JobMetadataDto>[
    for (final key in activityCommonJobKeys)
      if (systemJobsByKey[key] case final JobMetadataDto job) job,
  ];
  final commonKeys = {for (final job in commonJobs) job.taskKey};
  final remainingSystemJobs = systemJobs
      .where((job) => !commonKeys.contains(job.taskKey))
      .toList(growable: false);
  final pluginJobs = <String, List<JobMetadataDto>>{};
  for (final job in jobs) {
    final pluginId = (job.pluginId ?? '').trim();
    if (pluginId.isEmpty) continue;
    pluginJobs.putIfAbsent(pluginId, () => <JobMetadataDto>[]).add(job);
  }

  return <ActivityJobSection>[
    if (commonJobs.isNotEmpty)
      ActivityJobSection(kind: ActivityJobSectionKind.common, jobs: commonJobs),
    if (remainingSystemJobs.isNotEmpty)
      ActivityJobSection(
        kind: ActivityJobSectionKind.system,
        jobs: remainingSystemJobs,
      ),
    for (final entry in pluginJobs.entries)
      ActivityJobSection(
        kind: ActivityJobSectionKind.plugin,
        pluginId: entry.key,
        jobs: entry.value,
      ),
  ];
}

/// 插件任务分段标题优先使用插件显示名，缺失时回退 plugin_id。
Map<String, String> activityPluginDisplayNames(
  Iterable<PluginSummaryDto> plugins,
) {
  return <String, String>{
    for (final plugin in plugins)
      if (plugin.displayName.trim().isNotEmpty)
        plugin.pluginId: plugin.displayName.trim(),
  };
}

String activityPluginDisplayName(
  String pluginId,
  Map<String, String> displayNames,
) {
  final name = displayNames[pluginId]?.trim();
  return name == null || name.isEmpty ? pluginId : name;
}

/// 状态域加载态占位数据：真实 DTO + 中性数值，
/// 供概览 / 系统维护的 `AppSkeletonizer` 渲染与真实卡片同形的静态骨架。
StatusDto statusSummaryPlaceholder() {
  return const StatusDto(
    backendVersion: '0.0.0',
    actors: ActorStatsDto(femaleTotal: 128, femaleSubscribed: 24),
    movies: MovieStatsDto(total: 1024, subscribed: 256, playable: 896),
    mediaFiles: MediaFileStatsDto(
      total: 2048,
      totalSizeBytes: 2048 * 1024 * 1024,
    ),
    mediaLibraries: MediaLibraryStatsDto(total: 4),
    thumbnails: ThumbnailStatsDto(
      pendingMedia: 16,
      retryWaitMedia: 0,
      terminalFailedMedia: 0,
    ),
  );
}

StatusInsightsDto statusInsightsPlaceholder() {
  return StatusInsightsDto(
    downloadTasks: const StatusDownloadTaskSummaryDto(
      downloading: 3,
      importing: 2,
      imported: 64,
      importFailed: 1,
      skipped: 4,
      downloadFailed: 1,
      total: 75,
    ),
    mediaLibraries: mediaLibraryUsagePlaceholders(),
    collections: const CollectionsStatsDto(
      playlists: CollectionSummaryDto(count: 2, itemCount: 64),
      videoCollections: CollectionSummaryDto(count: 2, itemCount: 48),
      clipCollections: CollectionSummaryDto(count: 2, itemCount: 96),
      momentCollections: CollectionSummaryDto(count: 2, itemCount: 128),
    ),
  );
}

List<MediaLibraryUsageDto> mediaLibraryUsagePlaceholders({int count = 4}) {
  return List<MediaLibraryUsageDto>.generate(
    count,
    (index) => MediaLibraryUsageDto(
      libraryId: -1 - index,
      name: 'Library ${index + 1}',
      providerKey: 'provider',
      fileCount: 512,
      totalSizeBytes: 512 * 1024 * 1024,
      spaceTotalBytes: 2 * 1024 * 1024 * 1024,
      spaceUsedBytes: 1024 * 1024 * 1024,
      spaceFreeBytes: 1024 * 1024 * 1024,
    ),
    growable: false,
  );
}

StatusWatchTrendDto statusWatchTrendPlaceholder({
  required WatchTrendRange range,
}) {
  return StatusWatchTrendDto(
    range: range,
    granularity: range == WatchTrendRange.all ? 'month' : 'day',
    watchedMovieCount: 28,
    buckets: List<WatchTrendBucketDto>.generate(
      12,
      (index) => WatchTrendBucketDto(period: '2026-01', count: 2 + index % 5),
      growable: false,
    ),
  );
}

StatusImageSearchDto imageSearchStatusPlaceholder() {
  return const StatusImageSearchDto(
    healthy: true,
    embeddingService: ImageSearchEmbeddingServiceStatsDto(
      healthy: true,
      endpoint: 'http://embedding.example.com',
      dimension: 512,
    ),
    indexing: ImageSearchIndexingStatsDto(
      pendingThumbnails: 0,
      failedThumbnails: 0,
    ),
    indexSpace: ImageSearchIndexSpaceStatsDto(
      state: 'ready',
      indexedSpaceId: 'space',
    ),
  );
}
