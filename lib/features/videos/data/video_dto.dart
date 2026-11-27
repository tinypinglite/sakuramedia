import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 视频标题兜底：数据层只保留后端原始标题，空标题在展示层回落到语言包。
String videoDisplayTitle(String rawTitle, AppLocalizations l10n) {
  final trimmed = rawTitle.trim();
  return trimmed.isEmpty ? l10n.videoUnnamedTitle : trimmed;
}

/// 瀑布流封面缺省宽高比（16:9）。
const double kVideoFallbackCoverAspect = 16 / 9;

/// 解析复用影片图片结构的封面字段。
MovieImageDto? videoImageFromJson(dynamic value) =>
    asObjectOrNull(value, MovieImageDto.fromJson);

/// 视频归属合集的精简引用（后端 `VideoCollectionRef`）。
class VideoCollectionRef {
  const VideoCollectionRef({required this.id, required this.name});

  final int id;
  final String name;

  factory VideoCollectionRef.fromJson(Map<String, dynamic> json) {
    return VideoCollectionRef(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
    );
  }
}

/// 解析后端 `collections` 字段：非 List / 空列表 → `const []`；元素非 Map 或 id ≤ 0 时跳过。
List<VideoCollectionRef> videoCollectionRefsFromJson(dynamic value) {
  if (value is! List || value.isEmpty) {
    return const <VideoCollectionRef>[];
  }
  final result = <VideoCollectionRef>[];
  for (final entry in value) {
    final map = asMapOrNull(entry);
    if (map == null) {
      continue;
    }
    final ref = VideoCollectionRef.fromJson(map);
    if (ref.id > 0) {
      result.add(ref);
    }
  }
  return result;
}

/// 非 JAV 视频条目的列表项资源（`VideoItemListItemResource`）。
class VideoItemListItemDto {
  const VideoItemListItemDto({
    required this.id,
    required this.title,
    this.summary = '',
    this.coverImage,
    this.releaseDate,
    this.durationSeconds = 0,
    this.fileSizeBytes = 0,
    this.coverWidth,
    this.coverHeight,
    required this.mediaCount,
    required this.canPlay,
    this.collections = const <VideoCollectionRef>[],
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String summary;
  final MovieImageDto? coverImage;
  final DateTime? releaseDate;

  /// 时长（秒）/文件大小（字节）：取条目第一条媒体，无媒体时为 0。
  final int durationSeconds;
  final int fileSizeBytes;

  /// 封面像素宽高（第一条媒体探测分辨率）；缺失时瀑布流回退 16:9。
  final int? coverWidth;
  final int? coverHeight;
  final int mediaCount;
  final bool canPlay;

  /// 该视频归属的全部合集（0..N），后端按合集名升序返回。
  final List<VideoCollectionRef> collections;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 列表项标题：只做 trim；空标题兜底见 [displayTitle]。
  String get preferredTitle => title.trim();

  /// 封面真实宽高比；探测缺失时回退 16:9。
  double get coverAspectRatio {
    final width = coverWidth;
    final height = coverHeight;
    if (width != null && height != null && width > 0 && height > 0) {
      return width / height;
    }
    return kVideoFallbackCoverAspect;
  }

  factory VideoItemListItemDto.fromJson(Map<String, dynamic> json) {
    return VideoItemListItemDto(
      id: asInt(json['id']),
      title: json['title'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      coverImage: videoImageFromJson(json['cover_image']),
      releaseDate: asDateTime(json['release_date']),
      durationSeconds: asInt(json['duration_seconds']),
      fileSizeBytes: asInt(json['file_size_bytes']),
      coverWidth: asIntOrNull(json['cover_width']),
      coverHeight: asIntOrNull(json['cover_height']),
      mediaCount: asInt(json['media_count']),
      canPlay: json['can_play'] as bool? ?? false,
      collections: videoCollectionRefsFromJson(json['collections']),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

extension VideoItemListItemTitleX on VideoItemListItemDto {
  String displayTitle(AppLocalizations l10n) => videoDisplayTitle(title, l10n);
}

/// 非 JAV 视频条目的详情资源（`VideoItemDetailResource`）。
///
/// 在列表项字段之上追加 [mediaItems]，直接复用 [MovieMediaItemDto]。
class VideoItemDetailDto {
  const VideoItemDetailDto({
    required this.id,
    required this.title,
    this.summary = '',
    this.coverImage,
    this.releaseDate,
    this.durationSeconds = 0,
    this.fileSizeBytes = 0,
    this.coverWidth,
    this.coverHeight,
    required this.mediaCount,
    required this.canPlay,
    this.collections = const <VideoCollectionRef>[],
    this.createdAt,
    this.updatedAt,
    this.mediaItems = const <MovieMediaItemDto>[],
  });

  final int id;
  final String title;
  final String summary;
  final MovieImageDto? coverImage;
  final DateTime? releaseDate;
  final int durationSeconds;
  final int fileSizeBytes;
  final int? coverWidth;
  final int? coverHeight;
  final int mediaCount;
  final bool canPlay;
  final List<VideoCollectionRef> collections;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<MovieMediaItemDto> mediaItems;

  String get preferredTitle => title.trim();

  VideoItemListItemDto toListItem() {
    return VideoItemListItemDto(
      id: id,
      title: title,
      summary: summary,
      coverImage: coverImage,
      releaseDate: releaseDate,
      durationSeconds: durationSeconds,
      fileSizeBytes: fileSizeBytes,
      coverWidth: coverWidth,
      coverHeight: coverHeight,
      mediaCount: mediaCount,
      canPlay: canPlay,
      collections: collections,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory VideoItemDetailDto.fromJson(Map<String, dynamic> json) {
    final summary = VideoItemListItemDto.fromJson(json);
    return VideoItemDetailDto(
      id: summary.id,
      title: summary.title,
      summary: summary.summary,
      coverImage: summary.coverImage,
      releaseDate: summary.releaseDate,
      durationSeconds: summary.durationSeconds,
      fileSizeBytes: summary.fileSizeBytes,
      coverWidth: summary.coverWidth,
      coverHeight: summary.coverHeight,
      mediaCount: summary.mediaCount,
      canPlay: summary.canPlay,
      collections: summary.collections,
      createdAt: summary.createdAt,
      updatedAt: summary.updatedAt,
      mediaItems: asObjectList(json['media_items'], MovieMediaItemDto.fromJson),
    );
  }
}

extension VideoItemDetailTitleX on VideoItemDetailDto {
  String displayTitle(AppLocalizations l10n) => videoDisplayTitle(title, l10n);
}

/// 视频合集资源（`VideoCollectionResource`）。
class VideoCollectionDto {
  const VideoCollectionDto({
    required this.id,
    required this.name,
    this.description = '',
    this.itemCount = 0,
    this.coverImage,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String name;
  final String description;
  final int itemCount;
  final MovieImageDto? coverImage;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory VideoCollectionDto.fromJson(Map<String, dynamic> json) {
    return VideoCollectionDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      itemCount: asInt(json['item_count']),
      coverImage: videoImageFromJson(json['cover_image']),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

/// 视频合集成员项（`VideoCollectionItemResource`）：含排序位 [position] 与内嵌视频概要。
class VideoCollectionItemDto {
  const VideoCollectionItemDto({
    required this.position,
    required this.video,
    this.playUrl,
    this.firstMediaId,
    this.playProviderKey,
  });

  final int position;
  final VideoItemListItemDto video;

  /// 连播页所需「首个媒体」签名播放地址，仅 `include_play_url=true` 时内联。
  final String? playUrl;

  /// 「首个媒体」（Media.id 升序）的 id，供关键帧面板拉缩略图。
  final int? firstMediaId;

  /// 与 [playUrl] 同源的首个媒体 provider，用于选择播放请求头。
  final String? playProviderKey;

  factory VideoCollectionItemDto.fromJson(Map<String, dynamic> json) {
    return VideoCollectionItemDto(
      position: asInt(json['position']),
      video: VideoItemListItemDto.fromJson(asMap(json['video'])),
      playUrl: asStringOrNull(json['play_url']),
      firstMediaId: asIntOrNull(json['first_media_id']),
      playProviderKey: asStringOrNull(json['play_provider_key']),
    );
  }
}

/// `PATCH /video-collections/{id}` 的局部更新载荷；字段为 `null` 即不下发。
class VideoCollectionUpdatePayload {
  const VideoCollectionUpdatePayload({this.name, this.description});

  final String? name;
  final String? description;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name!.trim(),
      if (description != null) 'description': description,
    };
  }
}
