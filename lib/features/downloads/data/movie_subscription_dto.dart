import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 订阅影片的七个互斥资源查询状态；[unknown] 兜底后端将来新增取值。
///
/// 枚举顺序即后端 CASE 判定优先级；tab 展示顺序在 UI 层单独定义。
enum MovieSubscriptionStatus {
  imported,
  downloading,
  importFailed,
  exhausted,
  failed,
  missing,
  pending,
  unknown,
}

extension MovieSubscriptionStatusX on MovieSubscriptionStatus {
  /// 下发给 `GET /movie-subscriptions?status=` 的值；[unknown] 无对应线上值。
  String? get apiValue => switch (this) {
    MovieSubscriptionStatus.imported => 'imported',
    MovieSubscriptionStatus.downloading => 'downloading',
    MovieSubscriptionStatus.importFailed => 'import_failed',
    MovieSubscriptionStatus.exhausted => 'exhausted',
    MovieSubscriptionStatus.failed => 'failed',
    MovieSubscriptionStatus.missing => 'missing',
    MovieSubscriptionStatus.pending => 'pending',
    MovieSubscriptionStatus.unknown => null,
  };

  String label(AppLocalizations l10n) => switch (this) {
    MovieSubscriptionStatus.imported => l10n.subscriptionStatusImported,
    MovieSubscriptionStatus.downloading => l10n.subscriptionStatusDownloading,
    MovieSubscriptionStatus.importFailed => l10n.subscriptionStatusImportFailed,
    MovieSubscriptionStatus.exhausted => l10n.subscriptionStatusExhausted,
    MovieSubscriptionStatus.failed => l10n.subscriptionStatusFailed,
    MovieSubscriptionStatus.missing => l10n.subscriptionStatusMissing,
    MovieSubscriptionStatus.pending => l10n.subscriptionStatusPending,
    MovieSubscriptionStatus.unknown => l10n.subscriptionStatusUnknown,
  };

  static MovieSubscriptionStatus fromWire(dynamic value) => switch (value) {
    'imported' => MovieSubscriptionStatus.imported,
    'downloading' => MovieSubscriptionStatus.downloading,
    'import_failed' => MovieSubscriptionStatus.importFailed,
    'exhausted' => MovieSubscriptionStatus.exhausted,
    'failed' => MovieSubscriptionStatus.failed,
    'missing' => MovieSubscriptionStatus.missing,
    'pending' => MovieSubscriptionStatus.pending,
    _ => MovieSubscriptionStatus.unknown,
  };

  /// 搜索阶段状态可手动清零预算并回到待查。
  bool get supportsSearchReset => switch (this) {
    MovieSubscriptionStatus.exhausted ||
    MovieSubscriptionStatus.failed ||
    MovieSubscriptionStatus.missing => true,
    _ => false,
  };

  /// 全量重置只开放已放弃与查询出错，避免误清自动重试中的缺资源状态。
  bool get supportsSearchResetAll =>
      this == MovieSubscriptionStatus.exhausted ||
      this == MovieSubscriptionStatus.failed;
}

/// `GET /movie-subscriptions?sort=` 的可选值。
enum MovieSubscriptionSort {
  subscribedAtDesc,
  subscribedAtAsc,
  releaseDateDesc,
  releaseDateAsc,
  lastSearchedAtDesc,
  lastSearchedAtAsc,
  attemptCountDesc,
}

enum MovieSubscriptionSortField {
  subscribedAt,
  releaseDate,
  lastSearchedAt,
  attemptCount,
}

extension MovieSubscriptionSortFieldX on MovieSubscriptionSortField {
  String label(AppLocalizations l10n) => switch (this) {
    MovieSubscriptionSortField.subscribedAt =>
      l10n.subscriptionSortFieldSubscribedAt,
    MovieSubscriptionSortField.releaseDate =>
      l10n.subscriptionSortFieldReleaseDate,
    MovieSubscriptionSortField.lastSearchedAt =>
      l10n.subscriptionSortFieldLastSearchedAt,
    MovieSubscriptionSortField.attemptCount =>
      l10n.subscriptionSortFieldAttemptCount,
  };

  /// 没找到次数只有「多到少」，不提供升序。
  bool get supportsDirection => this != MovieSubscriptionSortField.attemptCount;

  MovieSubscriptionSort withDirection(SortDirection direction) =>
      switch ((this, direction)) {
        (MovieSubscriptionSortField.subscribedAt, SortDirection.desc) =>
          MovieSubscriptionSort.subscribedAtDesc,
        (MovieSubscriptionSortField.subscribedAt, SortDirection.asc) =>
          MovieSubscriptionSort.subscribedAtAsc,
        (MovieSubscriptionSortField.releaseDate, SortDirection.desc) =>
          MovieSubscriptionSort.releaseDateDesc,
        (MovieSubscriptionSortField.releaseDate, SortDirection.asc) =>
          MovieSubscriptionSort.releaseDateAsc,
        (MovieSubscriptionSortField.lastSearchedAt, SortDirection.desc) =>
          MovieSubscriptionSort.lastSearchedAtDesc,
        (MovieSubscriptionSortField.lastSearchedAt, SortDirection.asc) =>
          MovieSubscriptionSort.lastSearchedAtAsc,
        (MovieSubscriptionSortField.attemptCount, _) =>
          MovieSubscriptionSort.attemptCountDesc,
      };
}

extension MovieSubscriptionSortX on MovieSubscriptionSort {
  String get apiValue => switch (this) {
    MovieSubscriptionSort.subscribedAtDesc => 'subscribed_at:desc',
    MovieSubscriptionSort.subscribedAtAsc => 'subscribed_at:asc',
    MovieSubscriptionSort.releaseDateDesc => 'release_date:desc',
    MovieSubscriptionSort.releaseDateAsc => 'release_date:asc',
    MovieSubscriptionSort.lastSearchedAtDesc => 'last_searched_at:desc',
    MovieSubscriptionSort.lastSearchedAtAsc => 'last_searched_at:asc',
    MovieSubscriptionSort.attemptCountDesc => 'attempt_count:desc',
  };

  MovieSubscriptionSortField get field => switch (this) {
    MovieSubscriptionSort.subscribedAtDesc ||
    MovieSubscriptionSort.subscribedAtAsc =>
      MovieSubscriptionSortField.subscribedAt,
    MovieSubscriptionSort.releaseDateDesc ||
    MovieSubscriptionSort.releaseDateAsc =>
      MovieSubscriptionSortField.releaseDate,
    MovieSubscriptionSort.lastSearchedAtDesc ||
    MovieSubscriptionSort.lastSearchedAtAsc =>
      MovieSubscriptionSortField.lastSearchedAt,
    MovieSubscriptionSort.attemptCountDesc =>
      MovieSubscriptionSortField.attemptCount,
  };

  SortDirection get direction => switch (this) {
    MovieSubscriptionSort.subscribedAtAsc ||
    MovieSubscriptionSort.releaseDateAsc ||
    MovieSubscriptionSort.lastSearchedAtAsc => SortDirection.asc,
    _ => SortDirection.desc,
  };
}

/// `GET /movie-subscriptions` 的单条订阅影片。
class MovieSubscriptionListItemDto with MovieCoverSelection {
  const MovieSubscriptionListItemDto({
    required this.movieId,
    required this.movieNumber,
    required this.title,
    required this.status,
    this.coverImage,
    this.thinCoverImage,
    this.releaseDate,
    this.subscribedAt,
    this.isFresh = false,
    this.attemptCount = 0,
    this.attemptLimit = 0,
    this.lastSearchedAt,
    this.lastError,
    this.importStatus,
    this.importStatusLabel,
    this.deadDownloadTaskCount = 0,
    this.mediaCount = 0,
  });

  final int movieId;
  final String movieNumber;
  final String title;
  @override
  final MovieImageDto? coverImage;
  @override
  final MovieImageDto? thinCoverImage;
  final DateTime? releaseDate;
  final DateTime? subscribedAt;
  final MovieSubscriptionStatus status;
  final bool isFresh;
  final int attemptCount;
  final int attemptLimit;
  final DateTime? lastSearchedAt;
  final String? lastError;
  final String? importStatus;
  final String? importStatusLabel;
  final int deadDownloadTaskCount;
  final int mediaCount;

  factory MovieSubscriptionListItemDto.fromJson(Map<String, dynamic> json) {
    return MovieSubscriptionListItemDto(
      movieId: asInt(json['movie_id']),
      movieNumber: asStringOrNull(json['movie_number']) ?? '',
      title: asStringOrNull(json['title']) ?? '',
      coverImage: asObjectOrNull(json['cover_image'], MovieImageDto.fromJson),
      thinCoverImage: asObjectOrNull(
        json['thin_cover_image'],
        MovieImageDto.fromJson,
      ),
      releaseDate: asDateTime(json['release_date']),
      subscribedAt: asDateTime(json['subscribed_at']),
      status: MovieSubscriptionStatusX.fromWire(json['status']),
      isFresh: asBool(json['is_fresh']),
      attemptCount: asInt(json['attempt_count']),
      attemptLimit: asInt(json['attempt_limit']),
      lastSearchedAt: asDateTime(json['last_searched_at']),
      lastError: asStringOrNull(json['last_error'], trim: true),
      importStatus: asStringOrNull(json['import_status'], trim: true),
      importStatusLabel: asStringOrNull(
        json['import_status_label'],
        trim: true,
      ),
      deadDownloadTaskCount: asInt(json['dead_download_task_count']),
      mediaCount: asInt(json['media_count']),
    );
  }

  String get displayTitle => title.trim().isNotEmpty ? title : movieNumber;

  /// 已成功导入但媒体已从库中删除：状态落 importFailed，但展示层单独区分文案与颜色。
  bool get isImportedMediaRemoved =>
      status == MovieSubscriptionStatus.importFailed &&
      importStatus == 'completed';

  /// 仅处于搜索阶段且存在错误/尝试记录的状态允许手动重置回待查。
  bool get canResetSearch => status.supportsSearchReset;

  String displayStatusLabel(AppLocalizations l10n) => isImportedMediaRemoved
      ? l10n.subscriptionStatusMediaRemoved
      : status.label(l10n);
}

/// `GET /movie-subscriptions/status-counts`：各互斥状态计数。
class MovieSubscriptionStatusCountsDto {
  const MovieSubscriptionStatusCountsDto({
    this.total = 0,
    this.imported = 0,
    this.importFailed = 0,
    this.downloading = 0,
    this.pending = 0,
    this.missing = 0,
    this.exhausted = 0,
    this.failed = 0,
  });

  static const MovieSubscriptionStatusCountsDto empty =
      MovieSubscriptionStatusCountsDto();

  final int total;
  final int imported;
  final int importFailed;
  final int downloading;
  final int pending;
  final int missing;
  final int exhausted;
  final int failed;

  factory MovieSubscriptionStatusCountsDto.fromJson(Map<String, dynamic> json) {
    return MovieSubscriptionStatusCountsDto(
      total: asInt(json['total']),
      imported: asInt(json['imported']),
      importFailed: asInt(json['import_failed']),
      downloading: asInt(json['downloading']),
      pending: asInt(json['pending']),
      missing: asInt(json['missing']),
      exhausted: asInt(json['exhausted']),
      failed: asInt(json['failed']),
    );
  }

  int countOf(MovieSubscriptionStatus? status) => switch (status) {
    null => total,
    MovieSubscriptionStatus.imported => imported,
    MovieSubscriptionStatus.downloading => downloading,
    MovieSubscriptionStatus.importFailed => importFailed,
    MovieSubscriptionStatus.pending => pending,
    MovieSubscriptionStatus.missing => missing,
    MovieSubscriptionStatus.exhausted => exhausted,
    MovieSubscriptionStatus.failed => failed,
    MovieSubscriptionStatus.unknown => 0,
  };
}
