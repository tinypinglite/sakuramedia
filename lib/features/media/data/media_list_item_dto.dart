import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/media/data/media_tag_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';

/// 媒体列表展示所需的技术信息子集。
///
/// 后端 `video_info` 还包含音频、字幕等完整探测结果；列表只解析编码、
/// 码率和帧率，避免把详情域 DTO 带入列表数据层。
class MediaTechnicalInfoDto {
  const MediaTechnicalInfoDto({
    this.codecName,
    this.videoBitRate,
    this.containerBitRate,
    this.frameRate,
  });

  final String? codecName;
  final int? videoBitRate;
  final int? containerBitRate;
  final double? frameRate;

  factory MediaTechnicalInfoDto.fromVideoInfoJson(Map<String, dynamic> json) {
    final video = asMapOrNull(json['video']);
    final container = asMapOrNull(json['container']);
    return MediaTechnicalInfoDto(
      codecName: asStringOrNull(video?['codec_name'], trim: true),
      videoBitRate: asIntOrNull(video?['bit_rate']),
      containerBitRate: asIntOrNull(container?['bit_rate']),
      frameRate: asDoubleOrNull(video?['frame_rate']),
    );
  }
}

/// `GET /media` 归属划分：`jav` 关联影片番号；`video` 关联 videos 域视频；`unmatched` 未匹配外部文件。
enum MediaListItemKind { jav, video, unmatched, unknown }

extension MediaListItemKindX on MediaListItemKind {
  /// 归属标签文案（语言包）。
  String labelWith({required AppLocalizations l10n}) => switch (this) {
    MediaListItemKind.jav => l10n.mediaListKindJav,
    // PornBox 是产品名，中英文一致。
    MediaListItemKind.video => 'PornBox',
    MediaListItemKind.unmatched => l10n.mediaManagementKindUnmatched,
    MediaListItemKind.unknown => l10n.mediaListKindUnknown,
  };

  static MediaListItemKind fromWire(dynamic value) => switch (value) {
    'jav' => MediaListItemKind.jav,
    'video' => MediaListItemKind.video,
    'unmatched' => MediaListItemKind.unmatched,
    _ => MediaListItemKind.unknown,
  };
}

class MediaListItemDto with MovieCoverSelection {
  const MediaListItemDto({
    required this.id,
    required this.kind,
    this.movieNumber,
    this.videoItemId,
    this.title,
    this.coverImage,
    this.thinCoverImage,
    this.libraryId,
    this.libraryName,
    this.libraryMode = 'managed',
    this.relativePath,
    this.matchStatus = 'matched',
    required this.fileName,
    required this.fileSizeBytes,
    required this.durationSeconds,
    this.resolution,
    this.technicalInfo,
    required this.valid,
    this.heat,
    required this.createdAt,
    required this.updatedAt,
    this.thumbnailGenerationState = MediaThumbnailGenerationState.unknown,
    this.thumbnailLastErrorCode,
    this.collections = const <VideoCollectionRef>[],
    this.tags = const <MediaTagRefDto>[],
    this.isMediaTagsManuallyManaged = false,
  });

  final int id;
  final MediaListItemKind kind;
  final String? movieNumber;
  final int? videoItemId;
  final String? title;
  @override
  final MovieImageDto? coverImage;
  @override
  final MovieImageDto? thinCoverImage;
  final int? libraryId;
  final String? libraryName;
  final String libraryMode;
  final String? relativePath;
  final String matchStatus;
  final String fileName;
  final int fileSizeBytes;
  final int durationSeconds;
  final String? resolution;
  final MediaTechnicalInfoDto? technicalInfo;
  final bool valid;
  final int? heat;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final MediaThumbnailGenerationState thumbnailGenerationState;
  final String? thumbnailLastErrorCode;
  final List<VideoCollectionRef> collections;
  final List<MediaTagRefDto> tags;
  final bool isMediaTagsManuallyManaged;

  bool get isJav => kind == MediaListItemKind.jav;
  bool get isVideo => kind == MediaListItemKind.video;
  bool get isExternalScan => libraryMode == 'external_scan';

  /// 仅当归属为 JAV 且番号非空时返回去首尾空白的番号，否则返回 `null`。
  String? get javMovieNumber {
    if (!isJav) return null;
    final number = movieNumber?.trim();
    return (number == null || number.isEmpty) ? null : number;
  }

  /// 展示用主标题：优先番号（JAV），否则视频原始标题，最后兜底为「未命名媒体」。
  String displayHeading(AppLocalizations l10n) {
    final number = movieNumber?.trim();
    if (number != null && number.isNotEmpty) {
      return number;
    }
    final rawTitle = title?.trim();
    if (rawTitle != null && rawTitle.isNotEmpty) {
      return rawTitle;
    }
    return l10n.mediaListUnnamedMedia;
  }

  /// 展示用副标题：JAV 用影片标题，视频域不额外显示副标题。
  String? get displaySubtitle {
    final rawTitle = title?.trim();
    if (rawTitle != null && rawTitle.isNotEmpty && isJav) {
      return rawTitle;
    }
    return null;
  }

  MediaListItemDto copyWithTags({
    required List<MediaTagRefDto> tags,
    required bool isMediaTagsManuallyManaged,
  }) {
    return MediaListItemDto(
      id: id,
      kind: kind,
      movieNumber: movieNumber,
      videoItemId: videoItemId,
      title: title,
      coverImage: coverImage,
      thinCoverImage: thinCoverImage,
      libraryId: libraryId,
      libraryName: libraryName,
      libraryMode: libraryMode,
      relativePath: relativePath,
      matchStatus: matchStatus,
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
      durationSeconds: durationSeconds,
      resolution: resolution,
      technicalInfo: technicalInfo,
      valid: valid,
      heat: heat,
      createdAt: createdAt,
      updatedAt: updatedAt,
      thumbnailGenerationState: thumbnailGenerationState,
      thumbnailLastErrorCode: thumbnailLastErrorCode,
      collections: collections,
      tags: tags,
      isMediaTagsManuallyManaged: isMediaTagsManuallyManaged,
    );
  }

  factory MediaListItemDto.fromJson(Map<String, dynamic> json) {
    return MediaListItemDto(
      id: asInt(json['id']),
      kind: MediaListItemKindX.fromWire(json['kind']),
      movieNumber: asStringOrNull(json['movie_number'], trim: true),
      videoItemId: asIntOrNull(json['video_item_id']),
      title: asStringOrNull(json['title'], trim: true),
      coverImage: asObjectOrNull(json['cover_image'], MovieImageDto.fromJson),
      thinCoverImage: asObjectOrNull(
        json['thin_cover_image'],
        MovieImageDto.fromJson,
      ),
      libraryId: asIntOrNull(json['library_id']),
      libraryName: asStringOrNull(json['library_name'], trim: true),
      libraryMode: json['library_mode'] as String? ?? 'managed',
      relativePath: asStringOrNull(json['relative_path'], trim: true),
      matchStatus: json['match_status'] as String? ?? 'matched',
      fileName: json['file_name'] as String? ?? '',
      fileSizeBytes: asInt(json['file_size_bytes']),
      durationSeconds: asInt(json['duration_seconds']),
      resolution: asStringOrNull(json['resolution'], trim: true),
      technicalInfo: asObjectOrNull(
        json['video_info'],
        MediaTechnicalInfoDto.fromVideoInfoJson,
      ),
      valid: json['valid'] as bool? ?? false,
      heat: asIntOrNull(json['heat']),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
      thumbnailGenerationState: MediaThumbnailGenerationStateX.fromWire(
        json['thumbnail_generation_state'],
      ),
      thumbnailLastErrorCode: asStringOrNull(
        json['thumbnail_last_error_code'],
        trim: true,
      ),
      collections: videoCollectionRefsFromJson(json['collections']),
      tags: mediaTagRefsFromJson(json['tags']),
      isMediaTagsManuallyManaged:
          json['is_media_tags_manually_managed'] as bool? ?? false,
    );
  }
}

/// `GET /media/duplicates` 返回的一个重复文件组。
///
/// 后端以文件 hash 分组，但当前契约不返回 hash 原值；前端只展示组内媒体，
/// 避免把技术指纹当成普通管理信息。
class DuplicateMediaGroupDto {
  const DuplicateMediaGroupDto({
    required this.kind,
    required this.mediaCount,
    required this.mediaItems,
  });

  final MediaListItemKind kind;
  final int mediaCount;
  final List<MediaListItemDto> mediaItems;

  DuplicateMediaGroupDto copyWith({
    int? mediaCount,
    List<MediaListItemDto>? mediaItems,
  }) {
    return DuplicateMediaGroupDto(
      kind: kind,
      mediaCount: mediaCount ?? this.mediaCount,
      mediaItems: mediaItems ?? this.mediaItems,
    );
  }

  factory DuplicateMediaGroupDto.fromJson(Map<String, dynamic> json) {
    final mediaItems = asObjectList(
      json['media_items'],
      MediaListItemDto.fromJson,
    );
    return DuplicateMediaGroupDto(
      kind: MediaListItemKindX.fromWire(json['kind']),
      mediaCount: (json['media_count'] as num?)?.toInt() ?? mediaItems.length,
      mediaItems: mediaItems,
    );
  }
}

class MultiVersionMovieDto {
  const MultiVersionMovieDto({
    required this.movieNumber,
    required this.mediaCount,
    required this.mediaItems,
    this.isProcessed = false,
  });

  final String movieNumber;
  final int mediaCount;
  final List<MediaListItemDto> mediaItems;
  final bool isProcessed;

  MultiVersionMovieDto copyWith({
    int? mediaCount,
    List<MediaListItemDto>? mediaItems,
    bool? isProcessed,
  }) => MultiVersionMovieDto(
    movieNumber: movieNumber,
    mediaCount: mediaCount ?? this.mediaCount,
    mediaItems: mediaItems ?? this.mediaItems,
    isProcessed: isProcessed ?? this.isProcessed,
  );

  factory MultiVersionMovieDto.fromJson(Map<String, dynamic> json) =>
      MultiVersionMovieDto(
        movieNumber: json['movie_number'] as String,
        mediaCount: asInt(json['media_count']),
        mediaItems: asObjectList(
          json['media_items'],
          MediaListItemDto.fromJson,
        ),
        isProcessed: json['is_processed'] as bool? ?? false,
      );
}

class InvalidMediaDto {
  const InvalidMediaDto({
    required this.id,
    this.movieNumber,
    this.videoItemId,
    required this.movieTitle,
    required this.coverImage,
    required this.thinCoverImage,
    required this.fileName,
    required this.libraryId,
    required this.libraryName,
    required this.fileSizeBytes,
    required this.updatedAt,
    this.invalidReason,
  });

  final int id;
  final String? movieNumber;
  final int? videoItemId;
  final String? movieTitle;
  final MovieImageDto? coverImage;
  final MovieImageDto? thinCoverImage;
  final String fileName;
  final int? libraryId;
  final String? libraryName;
  final int fileSizeBytes;
  final DateTime? updatedAt;
  final String? invalidReason;

  String? displayInvalidReason(AppLocalizations l10n) {
    return invalidReason == 'file_missing'
        ? l10n.mediaListInvalidReasonFileMissing
        : null;
  }

  /// 展示用标题；未命名时回退语言包里的「未命名媒体」。
  String displayTitle(AppLocalizations l10n) {
    final title = movieTitle?.trim();
    if (title != null && title.isNotEmpty) {
      return title;
    }
    return l10n.mediaListUnnamedMedia;
  }

  String? get preferredCoverUrl {
    final thinUrl = thinCoverImage?.origin.trim();
    if (thinUrl != null && thinUrl.isNotEmpty) {
      return thinUrl;
    }
    final coverUrl = coverImage?.origin.trim();
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return coverUrl;
    }
    return null;
  }

  bool get usesThinCover {
    final thinUrl = thinCoverImage?.origin.trim();
    return thinUrl != null && thinUrl.isNotEmpty;
  }

  factory InvalidMediaDto.fromJson(Map<String, dynamic> json) {
    return InvalidMediaDto(
      id: asInt(json['id']),
      movieNumber: asStringOrNull(json['movie_number'], trim: true),
      videoItemId: asIntOrNull(json['video_item_id']),
      movieTitle: asStringOrNull(json['movie_title'], trim: true),
      coverImage: asObjectOrNull(json['cover_image'], MovieImageDto.fromJson),
      thinCoverImage: asObjectOrNull(
        json['thin_cover_image'],
        MovieImageDto.fromJson,
      ),
      fileName: json['file_name'] as String? ?? '',
      libraryId: asIntOrNull(json['library_id']),
      libraryName: asStringOrNull(json['library_name'], trim: true),
      fileSizeBytes: asInt(json['file_size_bytes']),
      updatedAt: asDateTime(json['updated_at']),
      invalidReason: asStringOrNull(json['invalid_reason'], trim: true),
    );
  }
}
