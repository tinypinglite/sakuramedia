import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';

abstract interface class SubscriptionMovieListItem<T> {
  String get movieNumber;
  bool get isSubscribed;

  T copyWithSubscriptionStatus(bool isSubscribed);
}

class MovieImageDto {
  const MovieImageDto({required this.id, required this.origin});

  final int id;
  final String origin;

  factory MovieImageDto.fromJson(Map<String, dynamic> json) {
    return MovieImageDto(
      id: asInt(json['id']),
      origin: json['origin'] as String? ?? '',
    );
  }
}

/// 解析图片对象；容忍 `Map` 与 `Map<String, dynamic>`，非对象返回 null。
MovieImageDto? movieImageFromJson(dynamic value) =>
    asObjectOrNull(value, MovieImageDto.fromJson);

/// 影片级观看进度摘要（后端取最近观看的那条媒体进度）。
class MovieWatchProgressDto {
  const MovieWatchProgressDto({
    required this.mediaId,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.lastWatchedAt,
    required this.finished,
  });

  final int mediaId;
  final int positionSeconds;
  final int durationSeconds;
  final DateTime? lastWatchedAt;

  /// 影片级已看：任一媒体看完即 true，与后端 watch_status 筛选同一口径。
  final bool finished;

  /// 0~1 的播放比例；时长未知时返回 0。
  double get ratio {
    if (durationSeconds <= 0) {
      return 0;
    }
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  factory MovieWatchProgressDto.fromJson(Map<String, dynamic> json) {
    return MovieWatchProgressDto(
      mediaId: asInt(json['media_id']),
      positionSeconds: asInt(json['position_seconds']),
      durationSeconds: asInt(json['duration_seconds']),
      lastWatchedAt: asDateTime(json['last_watched_at']),
      finished: asBool(json['finished']),
    );
  }
}

/// 「主封面 + 窄封面」两图选择逻辑：列表行卡在桌面用宽图、移动用窄图；
/// 用图与框方向一致才裁切（`cover`），回退到另一方向的图时居中留边（`contain`）。
mixin MovieCoverSelection {
  MovieImageDto? get coverImage;
  MovieImageDto? get thinCoverImage;

  bool get usesThinCover {
    final thinUrl = thinCoverImage?.origin.trim();
    return thinUrl != null && thinUrl.isNotEmpty;
  }

  bool get hasWideCover {
    final coverUrl = coverImage?.origin.trim();
    return coverUrl != null && coverUrl.isNotEmpty;
  }

  /// 窄图优先（移动端行卡用），缺失时退回宽图。
  String? get preferredCoverUrl {
    final thinUrl = thinCoverImage?.origin.trim();
    if (thinUrl != null && thinUrl.isNotEmpty) {
      return thinUrl;
    }
    final coverUrl = coverImage?.origin.trim();
    return coverUrl != null && coverUrl.isNotEmpty ? coverUrl : null;
  }

  /// 宽图优先（桌面行卡用），缺失时退回窄图。
  String? get wideCoverUrl {
    final coverUrl = coverImage?.origin.trim();
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return coverUrl;
    }
    final thinUrl = thinCoverImage?.origin.trim();
    return thinUrl != null && thinUrl.isNotEmpty ? thinUrl : null;
  }
}

class MovieListItemDto
    with MovieCoverSelection
    implements SubscriptionMovieListItem<MovieListItemDto> {
  const MovieListItemDto({
    this.id = 0,
    required this.movieNumber,
    required this.title,
    this.seriesId,
    this.seriesName = '',
    required this.coverImage,
    this.thinCoverImage,
    required this.releaseDate,
    required this.durationMinutes,
    required this.heat,
    this.coverAppealScore,
    this.mediaAppealScore,
    required this.isSubscribed,
    this.isBlacklisted = false,
    required this.canPlay,
    this.similarityScore,
    this.maxMediaWidth = 0,
    this.myScore,
    this.myRatingValues = const <int, int>{},
    this.watchProgress,
  });

  final int id;

  @override
  final String movieNumber;
  final String title;
  final int? seriesId;
  final String seriesName;
  @override
  final MovieImageDto? coverImage;
  @override
  final MovieImageDto? thinCoverImage;
  final DateTime? releaseDate;
  final int durationMinutes;
  final int heat;

  /// 封面剧照视觉吸引力分（0~100）；未打分为 `null`。
  final double? coverAppealScore;

  /// 正片画面视觉吸引力分（0~100）；未打分或无有效缩略图为 `null`。
  final double? mediaAppealScore;
  @override
  final bool isSubscribed;
  final bool isBlacklisted;
  final bool canPlay;
  final double? similarityScore;
  final int maxMediaWidth;

  /// 个人评分总分（1-5）；未评分为 `null`。
  final double? myScore;

  /// 维度 id -> 分值；已评分列表中由后端附带，用于展示维度摘要。
  final Map<int, int> myRatingValues;

  /// 最近观看进度；没有播放记录时为 null。
  final MovieWatchProgressDto? watchProgress;

  bool get hasVisualAppealScore =>
      coverAppealScore != null || mediaAppealScore != null;

  MovieListItemDto copyWith({
    String? movieNumber,
    String? title,
    int? seriesId,
    String? seriesName,
    MovieImageDto? coverImage,
    MovieImageDto? thinCoverImage,
    DateTime? releaseDate,
    int? durationMinutes,
    int? heat,
    double? coverAppealScore,
    double? mediaAppealScore,
    bool? isSubscribed,
    bool? isBlacklisted,
    bool? canPlay,
    double? similarityScore,
    double? myScore,
    Map<int, int>? myRatingValues,
    MovieWatchProgressDto? watchProgress,
  }) {
    return MovieListItemDto(
      id: id,
      maxMediaWidth: maxMediaWidth,
      movieNumber: movieNumber ?? this.movieNumber,
      title: title ?? this.title,
      seriesId: seriesId ?? this.seriesId,
      seriesName: seriesName ?? this.seriesName,
      coverImage: coverImage ?? this.coverImage,
      thinCoverImage: thinCoverImage ?? this.thinCoverImage,
      releaseDate: releaseDate ?? this.releaseDate,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      heat: heat ?? this.heat,
      coverAppealScore: coverAppealScore ?? this.coverAppealScore,
      mediaAppealScore: mediaAppealScore ?? this.mediaAppealScore,
      isSubscribed: isSubscribed ?? this.isSubscribed,
      isBlacklisted: isBlacklisted ?? this.isBlacklisted,
      canPlay: canPlay ?? this.canPlay,
      similarityScore: similarityScore ?? this.similarityScore,
      myScore: myScore ?? this.myScore,
      myRatingValues: myRatingValues ?? this.myRatingValues,
      watchProgress: watchProgress ?? this.watchProgress,
    );
  }

  @override
  MovieListItemDto copyWithSubscriptionStatus(bool isSubscribed) => copyWith(
    isSubscribed: isSubscribed,
    isBlacklisted: isSubscribed ? false : null,
  );

  factory MovieListItemDto.fromJson(Map<String, dynamic> json) {
    return MovieListItemDto(
      id: asInt(json['id']),
      maxMediaWidth: _maxMediaWidthFromJson(json['media_items']),
      movieNumber: json['movie_number'] as String? ?? '',
      title: json['title'] as String? ?? '',
      seriesId: asIntOrNull(json['series_id']),
      seriesName: json['series_name'] as String? ?? '',
      coverImage: movieImageFromJson(json['cover_image']),
      thinCoverImage: movieImageFromJson(json['thin_cover_image']),
      releaseDate: asDateTime(json['release_date']),
      durationMinutes: asInt(json['duration_minutes']),
      heat: asInt(json['heat']),
      coverAppealScore: asDoubleOrNull(json['cover_appeal_score']),
      mediaAppealScore: asDoubleOrNull(json['media_appeal_score']),
      isSubscribed: asBool(json['is_subscribed']),
      isBlacklisted: asBool(json['is_blacklisted']),
      canPlay: asBool(json['can_play']),
      similarityScore: asDoubleOrNull(json['similarity_score']),
      myScore: asDoubleOrNull(json['my_score']),
      myRatingValues: _ratingValuesFromJson(json['my_rating_values']),
      watchProgress: asObjectOrNull(
        json['watch_progress'],
        MovieWatchProgressDto.fromJson,
      ),
    );
  }

  static Map<int, int> _ratingValuesFromJson(dynamic value) {
    if (value is! Map) {
      return const <int, int>{};
    }
    final result = <int, int>{};
    value.forEach((dynamic key, dynamic data) {
      final dimensionId = int.tryParse(key.toString());
      final score = asIntOrNull(data);
      if (dimensionId != null && score != null) {
        result[dimensionId] = score;
      }
    });
    return result;
  }
}

// 与后端播放列表分辨率筛选一致，按有效媒体的宽度划分 4K/8K 清晰度。
int _maxMediaWidthFromJson(dynamic value) {
  if (value is! List) return 0;
  var maxWidth = 0;
  for (final media in value) {
    if (media is! Map || media['valid'] == false) continue;
    final resolution = media['resolution'];
    if (resolution is! String) continue;
    final match = RegExp(r'^(\d+)x(\d+)$').firstMatch(resolution);
    if (match == null) continue;
    final width = int.tryParse(match[1]!);
    final height = int.tryParse(match[2]!);
    if (width != null &&
        width > 0 &&
        height != null &&
        height > 0 &&
        width > maxWidth) {
      maxWidth = width;
    }
  }
  return maxWidth;
}

enum MovieCollectionType { collection, single }

extension MovieCollectionTypeApiValue on MovieCollectionType {
  String get apiValue => switch (this) {
    MovieCollectionType.collection => 'collection',
    MovieCollectionType.single => 'single',
  };
}

class MovieCollectionStatusDto {
  const MovieCollectionStatusDto({
    required this.movieNumber,
    required this.isCollection,
  });

  final String movieNumber;
  final bool isCollection;

  factory MovieCollectionStatusDto.fromJson(Map<String, dynamic> json) {
    return MovieCollectionStatusDto(
      movieNumber: json['movie_number'] as String? ?? '',
      isCollection: asBool(json['is_collection']),
    );
  }
}

class UpdateMovieCollectionTypeResultDto {
  const UpdateMovieCollectionTypeResultDto({
    required this.requestedCount,
    required this.updatedCount,
  });

  final int requestedCount;
  final int updatedCount;

  factory UpdateMovieCollectionTypeResultDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return UpdateMovieCollectionTypeResultDto(
      requestedCount: asInt(json['requested_count']),
      updatedCount: asInt(json['updated_count']),
    );
  }
}

/// 后端批量订阅/取消订阅端点的 `skipped` 原因码。
enum MovieSubscriptionSkipReason {
  movieNotFound,
  hasMedia,
  unknown;

  static MovieSubscriptionSkipReason fromWire(String? raw) => switch (raw) {
    'movie_not_found' => MovieSubscriptionSkipReason.movieNotFound,
    'has_media' => MovieSubscriptionSkipReason.hasMedia,
    _ => MovieSubscriptionSkipReason.unknown,
  };
}

class MovieSubscriptionSkippedItemDto {
  const MovieSubscriptionSkippedItemDto({
    required this.movieNumber,
    required this.reason,
    required this.rawReason,
  });

  final String movieNumber;
  final MovieSubscriptionSkipReason reason;
  final String rawReason;

  factory MovieSubscriptionSkippedItemDto.fromJson(Map<String, dynamic> json) {
    final rawReason = asStringOrNull(json['reason']) ?? '';
    return MovieSubscriptionSkippedItemDto(
      movieNumber: asStringOrNull(json['movie_number']) ?? '',
      reason: MovieSubscriptionSkipReason.fromWire(rawReason),
      rawReason: rawReason,
    );
  }
}

class MovieSubscriptionBatchResultDto {
  const MovieSubscriptionBatchResultDto({
    required this.requestedCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.skipped,
  });

  final int requestedCount;
  final int updatedCount;
  final int skippedCount;
  final List<MovieSubscriptionSkippedItemDto> skipped;

  List<String> movieNumbersSkippedBecause(MovieSubscriptionSkipReason reason) =>
      [
        for (final item in skipped)
          if (item.reason == reason && item.movieNumber.isNotEmpty)
            item.movieNumber,
      ];

  factory MovieSubscriptionBatchResultDto.fromJson(Map<String, dynamic> json) {
    return MovieSubscriptionBatchResultDto(
      requestedCount: asInt(json['requested_count']),
      updatedCount: asInt(json['updated_count']),
      skippedCount: asInt(json['skipped_count']),
      skipped: asObjectList(
        json['skipped'],
        MovieSubscriptionSkippedItemDto.fromJson,
      ),
    );
  }
}

class ParsedMovieNumberDto {
  const ParsedMovieNumberDto({
    required this.query,
    required this.parsed,
    required this.movieNumber,
    required this.reason,
  });

  final String query;
  final bool parsed;
  final String? movieNumber;
  final String? reason;

  factory ParsedMovieNumberDto.fromJson(Map<String, dynamic> json) {
    return ParsedMovieNumberDto(
      query: json['query'] as String? ?? '',
      parsed: asBool(json['parsed']),
      movieNumber: json['movie_number'] as String?,
      reason: json['reason'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ParsedMovieNumberDto &&
        other.query == query &&
        other.parsed == parsed &&
        other.movieNumber == movieNumber &&
        other.reason == reason;
  }

  @override
  int get hashCode => Object.hash(query, parsed, movieNumber, reason);
}

class MovieInteractionDistributionDto {
  const MovieInteractionDistributionDto({this.p999, this.max});

  final num? p999;
  final num? max;

  factory MovieInteractionDistributionDto.fromJson(Object? value) {
    final json = asMapOrNull(value);
    if (json == null) {
      return const MovieInteractionDistributionDto();
    }
    return MovieInteractionDistributionDto(
      p999: json['p999'] as num?,
      max: json['max'] as num?,
    );
  }
}

class MovieInteractionFilterOptionsDto {
  const MovieInteractionFilterOptionsDto({
    required this.movieCount,
    required this.heat,
    this.heatVersion,
  });

  final int movieCount;
  final MovieInteractionDistributionDto heat;
  final String? heatVersion;

  factory MovieInteractionFilterOptionsDto.fromJson(Map<String, dynamic> json) {
    return MovieInteractionFilterOptionsDto(
      movieCount: asInt(json['movie_count']),
      heat: MovieInteractionDistributionDto.fromJson(json['heat']),
      heatVersion: json['heat_version'] as String?,
    );
  }

  /// 热度滑块上限：优先 P99.9，缺失时退回 MAX。
  num? sliderMaxFor(MovieInteractionMetric metric) {
    final distribution = switch (metric) {
      MovieInteractionMetric.heat => heat,
    };
    final candidate = _positive(distribution.p999) ?? distribution.max;
    return _positive(candidate);
  }

  static num? _positive(num? value) =>
      value != null && value > 0 ? value : null;
}

/// 本地影片列表返回的是模糊搜索结果，必须再按番号做精确匹配。
///
/// 规则镜像后端 `MovieService._number_search_target`：
/// - 普通番号去掉 `-` / `_` 后比较，并折叠 `FC2PPV` → `FC2`；
/// - 纯数字番号保留分隔符，`123456-789` 与 `123456_789` 是不同影片。
bool isExactMovieNumberMatch({
  required String storedMovieNumber,
  required String query,
}) {
  final normalizedQuery = query.trim().toUpperCase();
  if (normalizedQuery.isEmpty) return false;
  final stored = storedMovieNumber.trim().toUpperCase();

  if (RegExp(r'^\d+[-_]\d+$').hasMatch(normalizedQuery)) {
    return stored == normalizedQuery;
  }

  String fold(String value) =>
      value.replaceAll('-', '').replaceAll('_', '').replaceAll('FC2PPV', 'FC2');

  final key = fold(normalizedQuery);
  return key.isNotEmpty && fold(stored) == key;
}
