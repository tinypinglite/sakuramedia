import 'package:sakuramedia/core/json/json_parse.dart';

class ServerCapabilities {
  const ServerCapabilities({
    this.imageSearch = true,
    this.movieSimilarity = true,
  });

  final bool imageSearch;
  final bool movieSimilarity;

  factory ServerCapabilities.fromJson(Map<String, dynamic> json) =>
      ServerCapabilities(
        imageSearch: json['image_search'] as bool? ?? true,
        movieSimilarity: json['movie_similarity'] as bool? ?? true,
      );
}

class ActorStatsDto {
  const ActorStatsDto({
    required this.femaleTotal,
    required this.femaleSubscribed,
  });

  final int femaleTotal;
  final int femaleSubscribed;

  factory ActorStatsDto.fromJson(Map<String, dynamic> json) {
    return ActorStatsDto(
      femaleTotal: asInt(json['female_total']),
      femaleSubscribed: asInt(json['female_subscribed']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'female_total': femaleTotal,
      'female_subscribed': femaleSubscribed,
    };
  }
}

class MovieStatsDto {
  const MovieStatsDto({
    required this.total,
    required this.subscribed,
    required this.playable,
  });

  final int total;
  final int subscribed;
  final int playable;

  factory MovieStatsDto.fromJson(Map<String, dynamic> json) {
    return MovieStatsDto(
      total: asInt(json['total']),
      subscribed: asInt(json['subscribed']),
      playable: asInt(json['playable']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'total': total,
      'subscribed': subscribed,
      'playable': playable,
    };
  }
}

class MediaFileStatsDto {
  const MediaFileStatsDto({required this.total, required this.totalSizeBytes});

  final int total;
  final int totalSizeBytes;

  factory MediaFileStatsDto.fromJson(Map<String, dynamic> json) {
    return MediaFileStatsDto(
      total: asInt(json['total']),
      totalSizeBytes: asInt(json['total_size_bytes']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'total': total,
      'total_size_bytes': totalSizeBytes,
    };
  }
}

class MediaLibraryStatsDto {
  const MediaLibraryStatsDto({required this.total});

  final int total;

  factory MediaLibraryStatsDto.fromJson(Map<String, dynamic> json) {
    return MediaLibraryStatsDto(total: asInt(json['total']));
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'total': total};
  }
}

class ThumbnailStatsDto {
  const ThumbnailStatsDto({
    required this.pendingMedia,
    required this.retryWaitMedia,
    required this.terminalFailedMedia,
  });

  final int pendingMedia;
  final int retryWaitMedia;
  final int terminalFailedMedia;

  factory ThumbnailStatsDto.fromJson(Map<String, dynamic> json) {
    return ThumbnailStatsDto(
      pendingMedia: asInt(json['pending_media']),
      retryWaitMedia: asInt(json['retry_wait_media']),
      terminalFailedMedia: asInt(json['terminal_failed_media']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'pending_media': pendingMedia,
      'retry_wait_media': retryWaitMedia,
      'terminal_failed_media': terminalFailedMedia,
    };
  }
}

class ImageSearchEmbeddingServiceStatsDto {
  const ImageSearchEmbeddingServiceStatsDto({
    required this.healthy,
    this.endpoint,
    this.spaceId,
    this.dimension,
    this.modalities = const <String>[],
    this.error,
  });

  final bool healthy;
  final String? endpoint;
  final String? spaceId;
  final int? dimension;
  final List<String> modalities;

  /// 探测失败原因；healthy 为 true 时后端不返回。诊断页要用它给出可定位的文案。
  final String? error;

  factory ImageSearchEmbeddingServiceStatsDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return ImageSearchEmbeddingServiceStatsDto(
      healthy: asBool(json['healthy']),
      endpoint: json['endpoint'] as String?,
      spaceId: json['space_id'] as String?,
      dimension: asIntOrNull(json['dimension']),
      modalities: asStringList(json['modalities'], trim: true),
      error: json['error'] as String?,
    );
  }
}

class ImageSearchIndexSpaceStatsDto {
  const ImageSearchIndexSpaceStatsDto({
    required this.state,
    this.indexedSpaceId,
    this.currentSpaceId,
    this.isRebuilding = false,
  });

  final String state;
  final String? indexedSpaceId;
  final String? currentSpaceId;
  final bool isRebuilding;

  bool get requiresRebuild => state == 'rebuild_required';

  factory ImageSearchIndexSpaceStatsDto.fromJson(Map<String, dynamic> json) {
    return ImageSearchIndexSpaceStatsDto(
      state: json['state'] as String? ?? 'unknown',
      indexedSpaceId: json['indexed_space_id'] as String?,
      currentSpaceId: json['current_space_id'] as String?,
      isRebuilding: asBool(json['is_rebuilding']),
    );
  }
}

class ImageSearchIndexingStatsDto {
  const ImageSearchIndexingStatsDto({
    required this.pendingThumbnails,
    required this.failedThumbnails,
  });

  final int pendingThumbnails;
  final int failedThumbnails;

  factory ImageSearchIndexingStatsDto.fromJson(Map<String, dynamic> json) {
    return ImageSearchIndexingStatsDto(
      pendingThumbnails: asInt(json['pending_thumbnails']),
      failedThumbnails: asInt(json['failed_thumbnails']),
    );
  }
}

class StatusImageSearchDto {
  const StatusImageSearchDto({
    this.enabled = true,
    required this.healthy,
    required this.embeddingService,
    required this.indexing,
    required this.indexSpace,
  });

  final bool enabled;

  /// 后端口径是嵌入服务与向量库（Qdrant）的 AND。向量库不单独做诊断项，
  /// 所以这里只透出聚合值，不解析 `image_search_vector_store` 节。
  final bool healthy;
  final ImageSearchEmbeddingServiceStatsDto embeddingService;
  final ImageSearchIndexingStatsDto indexing;
  final ImageSearchIndexSpaceStatsDto indexSpace;

  factory StatusImageSearchDto.fromJson(Map<String, dynamic> json) {
    return StatusImageSearchDto(
      enabled: json['enabled'] as bool? ?? true,
      healthy: asBool(json['healthy']),
      embeddingService: asObject(
        json['embedding_service'],
        ImageSearchEmbeddingServiceStatsDto.fromJson,
      ),
      indexing: asObject(
        json['indexing'],
        ImageSearchIndexingStatsDto.fromJson,
      ),
      indexSpace: asObject(
        json['index_space'],
        ImageSearchIndexSpaceStatsDto.fromJson,
      ),
    );
  }
}

/// 单个媒体库的用量；各库 [fileCount] 之和恒等于全局媒体文件总数。
class MediaLibraryUsageDto {
  const MediaLibraryUsageDto({
    required this.libraryId,
    required this.name,
    required this.providerKey,
    required this.fileCount,
    required this.totalSizeBytes,
    this.spaceTotalBytes,
    this.spaceUsedBytes,
    this.spaceFreeBytes,
  });

  final int libraryId;
  final String name;
  final String providerKey;
  final int fileCount;

  /// 本库 SakuraMedia 媒体文件合计大小；含失效媒体。
  final int totalSizeBytes;

  /// provider 上报的存储端容量；null 表示提供方不支持或查询失败。
  final int? spaceTotalBytes;
  final int? spaceUsedBytes;
  final int? spaceFreeBytes;

  factory MediaLibraryUsageDto.fromJson(Map<String, dynamic> json) {
    return MediaLibraryUsageDto(
      libraryId: asInt(json['library_id']),
      name: json['name'] as String? ?? '',
      providerKey: json['provider_key'] as String? ?? '',
      fileCount: asInt(json['file_count']),
      totalSizeBytes: asInt(json['total_size_bytes']),
      spaceTotalBytes: asIntOrNull(json['space_total_bytes']),
      spaceUsedBytes: asIntOrNull(json['space_used_bytes']),
      spaceFreeBytes: asIntOrNull(json['space_free_bytes']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'library_id': libraryId,
      'name': name,
      'provider_key': providerKey,
      'file_count': fileCount,
      'total_size_bytes': totalSizeBytes,
      'space_total_bytes': spaceTotalBytes,
      'space_used_bytes': spaceUsedBytes,
      'space_free_bytes': spaceFreeBytes,
    };
  }
}

class CollectionSummaryDto {
  const CollectionSummaryDto({this.count = 0, this.itemCount = 0});

  final int count;
  final int itemCount;

  factory CollectionSummaryDto.fromJson(Map<String, dynamic> json) {
    return CollectionSummaryDto(
      count: asInt(json['count']),
      itemCount: asInt(json['item_count']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'count': count, 'item_count': itemCount};
  }
}

/// 用户创建的合集资产统计；`playlists` 不含系统「最近播放」列表。
class CollectionsStatsDto {
  const CollectionsStatsDto({
    this.playlists = const CollectionSummaryDto(),
    this.videoCollections = const CollectionSummaryDto(),
    this.clipCollections = const CollectionSummaryDto(),
    this.momentCollections = const CollectionSummaryDto(),
  });

  final CollectionSummaryDto playlists;
  final CollectionSummaryDto videoCollections;
  final CollectionSummaryDto clipCollections;
  final CollectionSummaryDto momentCollections;

  bool get isEmpty =>
      playlists.count == 0 &&
      videoCollections.count == 0 &&
      clipCollections.count == 0 &&
      momentCollections.count == 0;

  factory CollectionsStatsDto.fromJson(Map<String, dynamic> json) {
    return CollectionsStatsDto(
      playlists: asObject(json['playlists'], CollectionSummaryDto.fromJson),
      videoCollections: asObject(
        json['video_collections'],
        CollectionSummaryDto.fromJson,
      ),
      clipCollections: asObject(
        json['clip_collections'],
        CollectionSummaryDto.fromJson,
      ),
      momentCollections: asObject(
        json['moment_collections'],
        CollectionSummaryDto.fromJson,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'playlists': playlists.toJson(),
      'video_collections': videoCollections.toJson(),
      'clip_collections': clipCollections.toJson(),
      'moment_collections': momentCollections.toJson(),
    };
  }
}

/// 下载任务状态分布（当前任务快照，非历史累计）。
///
/// 六类互斥，合计恒等于 [total]；概览工作台只消费进行中与已导入的数量。
class StatusDownloadTaskSummaryDto {
  const StatusDownloadTaskSummaryDto({
    this.downloading = 0,
    this.importing = 0,
    this.imported = 0,
    this.importFailed = 0,
    this.skipped = 0,
    this.downloadFailed = 0,
    this.total = 0,
  });

  final int downloading;
  final int importing;
  final int imported;
  final int importFailed;
  final int skipped;
  final int downloadFailed;
  final int total;

  factory StatusDownloadTaskSummaryDto.fromJson(Map<String, dynamic> json) {
    return StatusDownloadTaskSummaryDto(
      downloading: asInt(json['downloading']),
      importing: asInt(json['importing']),
      imported: asInt(json['imported']),
      importFailed: asInt(json['import_failed']),
      skipped: asInt(json['skipped']),
      downloadFailed: asInt(json['download_failed']),
      total: asInt(json['total']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'downloading': downloading,
      'importing': importing,
      'imported': imported,
      'import_failed': importFailed,
      'skipped': skipped,
      'download_failed': downloadFailed,
      'total': total,
    };
  }
}

class StatusInsightsDto {
  const StatusInsightsDto({
    this.downloadTasks = const StatusDownloadTaskSummaryDto(),
    this.mediaLibraries = const <MediaLibraryUsageDto>[],
    this.collections = const CollectionsStatsDto(),
  });

  final StatusDownloadTaskSummaryDto downloadTasks;
  final List<MediaLibraryUsageDto> mediaLibraries;
  final CollectionsStatsDto collections;

  factory StatusInsightsDto.fromJson(Map<String, dynamic> json) {
    return StatusInsightsDto(
      downloadTasks: asObject(
        json['download_tasks'],
        StatusDownloadTaskSummaryDto.fromJson,
      ),
      mediaLibraries: asObjectList(
        json['media_libraries'],
        MediaLibraryUsageDto.fromJson,
      ),
      collections: asObject(json['collections'], CollectionsStatsDto.fromJson),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'download_tasks': downloadTasks.toJson(),
      'media_libraries': mediaLibraries.map((e) => e.toJson()).toList(),
      'collections': collections.toJson(),
    };
  }
}

/// 观看趋势时间窗口；粒度由后端随窗口推导（7d/30d/90d 按天，1y/all 按月）。
enum WatchTrendRange {
  last7Days('7d'),
  last30Days('30d'),
  last90Days('90d'),
  lastYear('1y'),
  all('all');

  const WatchTrendRange(this.apiValue);

  final String apiValue;

  static WatchTrendRange fromWire(Object? value) => switch (value) {
    '7d' => WatchTrendRange.last7Days,
    '30d' => WatchTrendRange.last30Days,
    '90d' => WatchTrendRange.last90Days,
    '1y' => WatchTrendRange.lastYear,
    'all' => WatchTrendRange.all,
    _ => WatchTrendRange.last30Days,
  };
}

class WatchTrendBucketDto {
  const WatchTrendBucketDto({required this.period, required this.count});

  /// 天粒度 `YYYY-MM-DD`；月粒度 `YYYY-MM`。
  final String period;
  final int count;

  factory WatchTrendBucketDto.fromJson(Map<String, dynamic> json) {
    return WatchTrendBucketDto(
      period: json['period'] as String? ?? '',
      count: asInt(json['count']),
    );
  }
}

/// 观看趋势。
///
/// 数据源是「每个媒体最后一次观看时间」的分布，不是完整观看历史——
/// 更早的记录已被覆盖，文案不要写成「观看历史」。
class StatusWatchTrendDto {
  const StatusWatchTrendDto({
    required this.range,
    required this.granularity,
    this.watchedMovieCount = 0,
    this.buckets = const <WatchTrendBucketDto>[],
  });

  final WatchTrendRange range;

  /// `day` 或 `month`。
  final String granularity;
  final int watchedMovieCount;
  final List<WatchTrendBucketDto> buckets;

  factory StatusWatchTrendDto.fromJson(Map<String, dynamic> json) {
    return StatusWatchTrendDto(
      range: WatchTrendRange.fromWire(json['range']),
      granularity: json['granularity'] as String? ?? 'day',
      watchedMovieCount: asInt(json['watched_movie_count']),
      buckets: asObjectList(json['buckets'], WatchTrendBucketDto.fromJson),
    );
  }
}

class StatusDto {
  const StatusDto({
    required this.backendVersion,
    required this.actors,
    required this.movies,
    required this.mediaFiles,
    required this.mediaLibraries,
    required this.thumbnails,
  });

  final String backendVersion;
  final ActorStatsDto actors;
  final MovieStatsDto movies;
  final MediaFileStatsDto mediaFiles;
  final MediaLibraryStatsDto mediaLibraries;
  final ThumbnailStatsDto thumbnails;

  factory StatusDto.fromJson(Map<String, dynamic> json) {
    return StatusDto(
      backendVersion: json['backend_version'] as String? ?? '',
      actors: asObject(json['actors'], ActorStatsDto.fromJson),
      movies: asObject(json['movies'], MovieStatsDto.fromJson),
      mediaFiles: asObject(json['media_files'], MediaFileStatsDto.fromJson),
      mediaLibraries: asObject(
        json['media_libraries'],
        MediaLibraryStatsDto.fromJson,
      ),
      thumbnails: asObject(json['thumbnails'], ThumbnailStatsDto.fromJson),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'backend_version': backendVersion,
      'actors': actors.toJson(),
      'movies': movies.toJson(),
      'media_files': mediaFiles.toJson(),
      'media_libraries': mediaLibraries.toJson(),
      'thumbnails': thumbnails.toJson(),
    };
  }
}
