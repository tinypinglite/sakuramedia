import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/media/data/media_tag_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

class MovieDetailDto with MovieCoverSelection {
  const MovieDetailDto({
    this.id = 0,
    this.metadataSourceName,
    required this.movieNumber,
    required this.title,
    this.seriesId,
    required this.seriesName,
    required this.makerName,
    required this.directorName,
    required this.coverImage,
    required this.releaseDate,
    required this.durationMinutes,
    this.interactionStats,
    this.statsSource,
    this.statsUpdatedAt,
    required this.heat,
    required this.isCollection,
    required this.isSubscribed,
    this.isBlacklisted = false,
    required this.canPlay,
    required this.summary,
    required this.thinCoverImage,
    required this.plotImages,
    required this.actors,
    this.isActorsManuallyManaged = false,
    required this.tags,
    required this.mediaItems,
    this.mergePlaybackCandidates = const <MovieMergePlaybackCandidateDto>[],
    required this.playlists,
    this.favoritePlaylistId,
    this.rankings = const <MovieRankingDto>[],
  });

  /// 后端返回的影片整数主键，可用于与订阅等域数据关联。
  final int id;
  final String? metadataSourceName;
  final String movieNumber;
  final String title;
  final int? seriesId;
  final String seriesName;
  final String makerName;
  final String directorName;

  @override
  final MovieImageDto? coverImage;

  final DateTime? releaseDate;
  final int durationMinutes;

  /// 插件声明的互动数快照；字段文案由绑定接口的 `stats_fields` 提供。
  final Map<String, num>? interactionStats;

  /// 互动数来源：插件 ID 或 `legacy:host`。
  final String? statsSource;
  final DateTime? statsUpdatedAt;
  final int heat;
  final bool isCollection;
  final bool isSubscribed;
  final bool isBlacklisted;
  final bool canPlay;
  final String summary;

  @override
  final MovieImageDto? thinCoverImage;

  final List<MovieImageDto> plotImages;
  final List<MovieActorDto> actors;

  /// 演员表被人工编辑后为 true：元数据刷新不会再覆盖演员关联。
  final bool isActorsManuallyManaged;

  final List<MovieTagDto> tags;
  final List<MovieMediaItemDto> mediaItems;
  final List<MovieMergePlaybackCandidateDto> mergePlaybackCandidates;
  final List<MoviePlaylistSummaryDto> playlists;

  /// 系统「收藏」播放列表 ID；后端未初始化收藏列表时为 null。
  final int? favoritePlaylistId;

  /// 影片当前在外部榜单上的上榜记录；没有上榜时为空。
  final List<MovieRankingDto> rankings;

  /// DMM 简介与翻译链路已下线，desc/desc_zh 随 API 移除（存量收拢进 [summary]），
  /// 这里保留 getter 只做 trim。
  String get preferredDescription => summary.trim();

  /// DMM 中文标题已收拢进 [title]，保留 getter 只做 trim。
  String get preferredTitle => title.trim();

  factory MovieDetailDto.fromJson(Map<String, dynamic> json) {
    return MovieDetailDto(
      id: asInt(json['id']),
      metadataSourceName:
          asMapOrNull(json['metadata_source'])?['display_name'] as String?,
      movieNumber: json['movie_number'] as String? ?? '',
      title: json['title'] as String? ?? '',
      seriesId: asIntOrNull(json['series_id']),
      seriesName: json['series_name'] as String? ?? '',
      makerName: json['maker_name'] as String? ?? '',
      directorName: json['director_name'] as String? ?? '',
      coverImage: movieImageFromJson(json['cover_image']),
      releaseDate: asDateTime(json['release_date']),
      durationMinutes: asInt(json['duration_minutes']),
      interactionStats: _interactionStatsFromJson(json['interaction_stats']),
      statsSource: json['stats_source'] as String?,
      statsUpdatedAt: asDateTime(json['stats_updated_at']),
      heat: asInt(json['heat']),
      isCollection: json['is_collection'] as bool? ?? false,
      isSubscribed: json['is_subscribed'] as bool? ?? false,
      isBlacklisted: json['is_blacklisted'] as bool? ?? false,
      canPlay: json['can_play'] as bool? ?? false,
      summary: json['summary'] as String? ?? '',
      thinCoverImage: movieImageFromJson(json['thin_cover_image']),
      plotImages: asObjectList(json['plot_images'], MovieImageDto.fromJson),
      actors: asObjectList(json['actors'], MovieActorDto.fromJson),
      isActorsManuallyManaged:
          json['is_actors_manually_managed'] as bool? ?? false,
      tags: asObjectList(json['tags'], MovieTagDto.fromJson),
      mediaItems: asObjectList(json['media_items'], MovieMediaItemDto.fromJson),
      mergePlaybackCandidates: asObjectList(
        json['merge_playback_candidates'],
        MovieMergePlaybackCandidateDto.fromJson,
      ),
      playlists: asObjectList(
        json['playlists'],
        MoviePlaylistSummaryDto.fromJson,
      ),
      favoritePlaylistId: asIntOrNull(json['favorite_playlist_id']),
      rankings: asObjectList(json['rankings'], MovieRankingDto.fromJson),
    );
  }
}

class MovieMergePlaybackCandidateDto {
  const MovieMergePlaybackCandidateDto({
    required this.libraryId,
    required this.libraryName,
    required this.providerKey,
    required this.segmentCount,
  });

  final int libraryId;
  final String libraryName;
  final String providerKey;
  final int segmentCount;

  factory MovieMergePlaybackCandidateDto.fromJson(Map<String, dynamic> json) {
    return MovieMergePlaybackCandidateDto(
      libraryId: asInt(json['library_id']),
      libraryName: json['library_name'] as String? ?? '',
      providerKey: json['provider_key'] as String? ?? '',
      segmentCount: asInt(json['segment_count']),
    );
  }
}

class MovieMergedPlaybackDto {
  const MovieMergedPlaybackDto({required this.playUrl});

  final String playUrl;

  factory MovieMergedPlaybackDto.fromJson(Map<String, dynamic> json) {
    return MovieMergedPlaybackDto(playUrl: json['play_url'] as String? ?? '');
  }
}

class MoviePlaylistSummaryDto {
  const MoviePlaylistSummaryDto({
    required this.id,
    required this.name,
    required this.kind,
    required this.isSystem,
  });

  final int id;
  final String name;
  final String kind;
  final bool isSystem;

  factory MoviePlaylistSummaryDto.fromJson(Map<String, dynamic> json) {
    return MoviePlaylistSummaryDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      kind: json['kind'] as String? ?? 'custom',
      isSystem: json['is_system'] as bool? ?? false,
    );
  }
}

/// 影片的一条上榜记录：来源 · 榜单 · 周期（日/周/月榜、TOP250 子榜或年份）。
class MovieRankingDto {
  const MovieRankingDto({
    required this.sourceKey,
    required this.sourceName,
    required this.boardKey,
    required this.boardName,
    required this.period,
    required this.rank,
  });

  final String sourceKey;
  final String sourceName;
  final String boardKey;
  final String boardName;
  final String period;
  final int rank;

  /// 榜单周期文案，按当前语言渲染。
  String periodLabel(AppLocalizations l10n) => rankingPeriodLabel(period, l10n);

  factory MovieRankingDto.fromJson(Map<String, dynamic> json) {
    return MovieRankingDto(
      sourceKey: json['source_key'] as String? ?? '',
      sourceName: json['source_name'] as String? ?? '',
      boardKey: json['board_key'] as String? ?? '',
      boardName: json['board_name'] as String? ?? '',
      period: json['period'] as String? ?? '',
      rank: asInt(json['rank']),
    );
  }
}

class MovieActorDto {
  const MovieActorDto({
    required this.id,
    required this.name,
    required this.aliasName,
    required this.gender,
    required this.isSubscribed,
    required this.profileImage,
    this.apiDisplayName,
  });

  static const int femaleGender = 1;

  final int id;
  final String name;
  final String aliasName;
  final int gender;
  final bool isSubscribed;
  final MovieImageDto? profileImage;
  final String? apiDisplayName;

  String get displayName {
    final normalized = apiDisplayName?.trim();
    if (normalized != null && normalized.isNotEmpty) {
      return normalized;
    }
    return aliasName.isEmpty ? name : aliasName;
  }

  bool get isFemale => gender == femaleGender;

  factory MovieActorDto.fromJson(Map<String, dynamic> json) {
    return MovieActorDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      aliasName: json['alias_name'] as String? ?? '',
      gender: asInt(json['gender']),
      isSubscribed: json['is_subscribed'] as bool? ?? false,
      profileImage: movieImageFromJson(json['profile_image']),
      apiDisplayName: json['display_name'] as String?,
    );
  }
}

class MovieTagDto {
  const MovieTagDto({required this.tagId, required this.name});

  final int tagId;
  final String name;

  factory MovieTagDto.fromJson(Map<String, dynamic> json) {
    return MovieTagDto(
      tagId: asInt(json['tag_id']),
      name: json['name'] as String? ?? '',
    );
  }
}

class MovieMediaItemDto {
  const MovieMediaItemDto({
    required this.mediaId,
    required this.libraryId,
    this.libraryName,
    required this.providerKey,
    required this.playUrl,
    required this.resolution,
    required this.fileName,
    required this.fileSizeBytes,
    required this.durationSeconds,
    required this.valid,
    required this.progress,
    required this.points,
    this.videoInfo,
    this.tags = const <MediaTagRefDto>[],
    this.isMediaTagsManuallyManaged = false,
  });

  final int mediaId;
  final int? libraryId;
  final String? libraryName;
  final String? providerKey;
  final String playUrl;
  final String fileName;
  final String? resolution;
  final int fileSizeBytes;
  final int durationSeconds;
  final bool valid;
  final MovieMediaProgressDto? progress;
  final List<MovieMediaPointDto> points;
  final MovieMediaVideoInfoDto? videoInfo;
  final List<MediaTagRefDto> tags;
  final bool isMediaTagsManuallyManaged;

  bool get hasPlayableUrl => playUrl.trim().isNotEmpty;

  factory MovieMediaItemDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaItemDto(
      mediaId: asInt(json['media_id'] ?? json['id']),
      libraryId: asIntOrNull(json['library_id']),
      libraryName: asStringOrNull(json['library_name'], trim: true),
      providerKey: json['provider_key'] as String?,
      playUrl: json['play_url'] as String? ?? '',
      fileName: json['file_name'] as String? ?? '',
      resolution: json['resolution'] as String?,
      fileSizeBytes: json['file_size_bytes'] as int? ?? 0,
      durationSeconds: json['duration_seconds'] as int? ?? 0,
      valid: json['valid'] as bool? ?? true,
      progress: asObjectOrNull(
        json['progress'],
        MovieMediaProgressDto.fromJson,
      ),
      points: asObjectList(json['points'], MovieMediaPointDto.fromJson),
      videoInfo: asObjectOrNull(
        json['video_info'],
        MovieMediaVideoInfoDto.fromJson,
      ),
      tags: mediaTagRefsFromJson(json['tags']),
      isMediaTagsManuallyManaged:
          json['is_media_tags_manually_managed'] as bool? ?? false,
    );
  }

  MovieMediaItemDto copyWith({
    Object? providerKey = _sentinel,
    Object? resolution = _sentinel,
    Object? progress = _sentinel,
    List<MovieMediaPointDto>? points,
  }) {
    return MovieMediaItemDto(
      mediaId: mediaId,
      libraryId: libraryId,
      libraryName: libraryName,
      providerKey: identical(providerKey, _sentinel)
          ? this.providerKey
          : providerKey as String?,
      playUrl: playUrl,
      resolution: identical(resolution, _sentinel)
          ? this.resolution
          : resolution as String?,
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
      durationSeconds: durationSeconds,
      valid: valid,
      progress: identical(progress, _sentinel)
          ? this.progress
          : progress as MovieMediaProgressDto?,
      points: points ?? this.points,
      videoInfo: videoInfo,
      tags: tags,
      isMediaTagsManuallyManaged: isMediaTagsManuallyManaged,
    );
  }
}

class MovieMediaVideoInfoDto {
  const MovieMediaVideoInfoDto({
    required this.container,
    required this.video,
    required this.audio,
    required this.subtitles,
  });

  final MovieMediaContainerInfoDto? container;
  final MovieMediaVideoStreamInfoDto? video;
  final MovieMediaAudioStreamInfoDto? audio;
  final List<MovieMediaSubtitleInfoDto> subtitles;

  factory MovieMediaVideoInfoDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaVideoInfoDto(
      container: asObjectOrNull(
        json['container'],
        MovieMediaContainerInfoDto.fromJson,
      ),
      video: asObjectOrNull(
        json['video'],
        MovieMediaVideoStreamInfoDto.fromJson,
      ),
      audio: asObjectOrNull(
        json['audio'],
        MovieMediaAudioStreamInfoDto.fromJson,
      ),
      subtitles: asObjectList(
        json['subtitles'],
        MovieMediaSubtitleInfoDto.fromJson,
      ),
    );
  }
}

class MovieMediaContainerInfoDto {
  const MovieMediaContainerInfoDto({
    required this.formatName,
    required this.durationSeconds,
    required this.bitRate,
    required this.sizeBytes,
  });

  final String formatName;
  final int? durationSeconds;
  final int? bitRate;
  final int? sizeBytes;

  factory MovieMediaContainerInfoDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaContainerInfoDto(
      formatName: json['format_name'] as String? ?? '',
      durationSeconds: asIntOrNull(json['duration_seconds']),
      bitRate: asIntOrNull(json['bit_rate']),
      sizeBytes: asIntOrNull(json['size_bytes']),
    );
  }
}

class MovieMediaVideoStreamInfoDto {
  const MovieMediaVideoStreamInfoDto({
    required this.codecName,
    required this.codecLongName,
    required this.profile,
    required this.bitRate,
    required this.width,
    required this.height,
    required this.frameRate,
    required this.pixelFormat,
  });

  final String codecName;
  final String codecLongName;
  final String? profile;
  final int? bitRate;
  final int? width;
  final int? height;
  final double? frameRate;
  final String pixelFormat;

  factory MovieMediaVideoStreamInfoDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaVideoStreamInfoDto(
      codecName: json['codec_name'] as String? ?? '',
      codecLongName: json['codec_long_name'] as String? ?? '',
      profile: json['profile'] as String?,
      bitRate: asIntOrNull(json['bit_rate']),
      width: asIntOrNull(json['width']),
      height: asIntOrNull(json['height']),
      frameRate: asDoubleOrNull(json['frame_rate']),
      pixelFormat: json['pixel_format'] as String? ?? '',
    );
  }
}

class MovieMediaAudioStreamInfoDto {
  const MovieMediaAudioStreamInfoDto({
    required this.codecName,
    required this.codecLongName,
    required this.profile,
    required this.bitRate,
    required this.sampleRate,
    required this.channels,
    required this.channelLayout,
  });

  final String codecName;
  final String codecLongName;
  final String? profile;
  final int? bitRate;
  final int? sampleRate;
  final int? channels;
  final String channelLayout;

  factory MovieMediaAudioStreamInfoDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaAudioStreamInfoDto(
      codecName: json['codec_name'] as String? ?? '',
      codecLongName: json['codec_long_name'] as String? ?? '',
      profile: json['profile'] as String?,
      bitRate: asIntOrNull(json['bit_rate']),
      sampleRate: asIntOrNull(json['sample_rate']),
      channels: asIntOrNull(json['channels']),
      channelLayout: json['channel_layout'] as String? ?? '',
    );
  }
}

class MovieMediaSubtitleInfoDto {
  const MovieMediaSubtitleInfoDto({
    required this.codecName,
    required this.codecLongName,
    required this.language,
    required this.title,
  });

  final String codecName;
  final String codecLongName;
  final String language;
  final String title;

  factory MovieMediaSubtitleInfoDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaSubtitleInfoDto(
      codecName: json['codec_name'] as String? ?? '',
      codecLongName: json['codec_long_name'] as String? ?? '',
      language: json['language'] as String? ?? '',
      title: json['title'] as String? ?? '',
    );
  }
}

class MovieMediaProgressDto {
  const MovieMediaProgressDto({
    required this.lastPositionSeconds,
    required this.lastWatchedAt,
    this.finished = false,
  });

  final int lastPositionSeconds;
  final DateTime? lastWatchedAt;

  /// 后端按统一口径判好的“已看完”，详情页标记动作和续播提示共用。
  final bool finished;

  factory MovieMediaProgressDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaProgressDto(
      lastPositionSeconds: asInt(json['last_position_seconds']),
      lastWatchedAt: asDateTime(json['last_watched_at']),
      finished: json['finished'] as bool? ?? false,
    );
  }
}

class MovieMediaPointDto {
  const MovieMediaPointDto({
    required this.pointId,
    required this.thumbnailId,
    required this.offsetSeconds,
    required this.image,
  });

  final int pointId;
  final int thumbnailId;
  final int offsetSeconds;
  final MovieImageDto? image;

  factory MovieMediaPointDto.fromJson(Map<String, dynamic> json) {
    return MovieMediaPointDto(
      pointId: asInt(json['point_id']),
      thumbnailId: asInt(json['thumbnail_id']),
      offsetSeconds: asInt(json['offset_seconds']),
      image: movieImageFromJson(json['image']),
    );
  }
}

const Object _sentinel = Object();

Map<String, num>? _interactionStatsFromJson(Object? value) {
  final map = asMapOrNull(value);
  if (map == null) {
    return null;
  }
  final result = <String, num>{};
  map.forEach((key, data) {
    if (data is num) {
      result[key.toString()] = data;
    }
  });
  return result.isEmpty ? null : Map<String, num>.unmodifiable(result);
}

class MovieMergePlaybackSelection {
  const MovieMergePlaybackSelection({required this.mediaItems});

  final List<MovieMediaItemDto> mediaItems;

  int get libraryId => mediaItems.first.libraryId!;

  List<int> get mediaIds =>
      mediaItems.map((media) => media.mediaId).toList(growable: false);
}

class MovieMergePlaybackSubmission {
  const MovieMergePlaybackSubmission.inApp({required this.selection})
    : externalUrl = null,
      playerId = null,
      title = null;

  const MovieMergePlaybackSubmission.external({
    required this.selection,
    required this.externalUrl,
    required this.playerId,
    required this.title,
  });

  final MovieMergePlaybackSelection selection;
  final String? externalUrl;
  final String? playerId;
  final String? title;

  bool get usesExternalPlayer => externalUrl != null;
}

class MovieMergePlaybackSubmitException implements Exception {
  const MovieMergePlaybackSubmitException(this.message);

  final String message;
}
