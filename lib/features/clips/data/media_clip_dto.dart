import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 视频切片资源（后端 `MediaClipResource`）。
///
/// 切片是用户在某个媒体上圈选缩略图区间后切出的独立 mp4：
/// - `mediaId`：来源媒体；来源被删除后为 `null`，切片仍可播放。
/// - `streamUrl`：内联签名串流地址（相对路径），播放前用 `resolveMediaUrl` 拼 baseUrl。
class MediaClipDto {
  const MediaClipDto({
    required this.clipId,
    required this.mediaId,
    required this.movieNumber,
    required this.startOffsetSeconds,
    required this.endOffsetSeconds,
    required this.title,
    required this.durationSeconds,
    required this.fileSizeBytes,
    required this.coverImage,
    required this.streamUrl,
    required this.createdAt,
    this.previewFrames = const <MovieImageDto>[],
    this.collections = const <ClipCollectionSummaryDto>[],
  });

  final int clipId;
  final int? mediaId;
  final String? movieNumber;
  final int startOffsetSeconds;
  final int endOffsetSeconds;
  final String title;
  final int durationSeconds;
  final int fileSizeBytes;
  final MovieImageDto? coverImage;
  final String streamUrl;
  final DateTime? createdAt;

  /// 区间内的逐帧缩略图，仅切片详情接口返回，用于悬停轮播预览；列表接口为空。
  final List<MovieImageDto> previewFrames;

  /// 该切片所属的合集摘要，仅切片详情接口返回；列表接口为空。
  final List<ClipCollectionSummaryDto> collections;

  factory MediaClipDto.fromJson(Map<String, dynamic> json) {
    final rawNumber = asStringOrNull(json['movie_number']);
    return MediaClipDto(
      clipId: asInt(json['clip_id']),
      mediaId: asIntOrNull(json['media_id']),
      movieNumber: rawNumber != null && rawNumber.isNotEmpty ? rawNumber : null,
      startOffsetSeconds: asInt(json['start_offset_seconds']),
      endOffsetSeconds: asInt(json['end_offset_seconds']),
      title: json['title'] as String? ?? '',
      durationSeconds: asInt(json['duration_seconds']),
      fileSizeBytes: asInt(json['file_size_bytes']),
      coverImage: asObjectOrNull(json['cover_image'], MovieImageDto.fromJson),
      streamUrl: json['stream_url'] as String? ?? '',
      createdAt: asDateTime(json['created_at']),
      previewFrames: asObjectList(
        json['preview_frames'],
        MovieImageDto.fromJson,
      ),
      collections: asObjectList(
        json['collections'],
        ClipCollectionSummaryDto.fromJson,
      ),
    );
  }
}

/// 切片所属合集的轻量摘要（后端 `ClipCollectionSummary`），用于「加入合集」选择器回显。
class ClipCollectionSummaryDto {
  const ClipCollectionSummaryDto({required this.id, required this.name});

  final int id;
  final String name;

  factory ClipCollectionSummaryDto.fromJson(Map<String, dynamic> json) {
    return ClipCollectionSummaryDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
    );
  }
}

/// 切片关键帧缩略图（后端 `MediaClipThumbnailResource`，`GET /media-clips/{id}/thumbnails`）。
///
/// [offsetSeconds] 是**切片自身时间轴**的相对秒数（= 源缩略图 offset − 切片 start_offset），
/// 与切片从 0 起播的播放进度同基准，可直接用于进度定位 / 高亮。
class MediaClipThumbnailDto {
  const MediaClipThumbnailDto({
    required this.clipId,
    required this.thumbnailId,
    required this.offsetSeconds,
    required this.image,
  });

  final int clipId;
  final int thumbnailId;
  final int offsetSeconds;
  final MovieImageDto image;

  factory MediaClipThumbnailDto.fromJson(Map<String, dynamic> json) {
    return MediaClipThumbnailDto(
      clipId: asInt(json['clip_id']),
      thumbnailId: asInt(json['thumbnail_id']),
      offsetSeconds: asInt(json['offset_seconds']),
      image: asObject(json['image'], MovieImageDto.fromJson),
    );
  }
}

/// 切片在列表 / 卡片 / 操作面板等处的统一展示文案，集中维护避免各页面重复拼接。
extension MediaClipDisplay on MediaClipDto {
  /// 标题去空白后的展示值，为空时回退占位「未命名切片」。
  String displayTitle(AppLocalizations l10n) {
    final trimmed = title.trim();
    return trimmed.isEmpty ? l10n.clipCollectionUntitledClip : trimmed;
  }

  /// 番号展示值，缺失时回退「无番号」。
  String displayNumber(AppLocalizations l10n) {
    final number = movieNumber;
    return number != null && number.isNotEmpty
        ? number
        : l10n.clipCollectionNoMovieNumber;
  }

  /// 「番号 · 时长 · 大小」信息行；文件大小未知（为 0）时省略大小段。
  String metaLine(AppLocalizations l10n) => <String>[
    displayNumber(l10n),
    formatMediaTimecode(durationSeconds),
    if (fileSizeBytes > 0) formatFileSize(fileSizeBytes),
  ].join(' · ');
}
