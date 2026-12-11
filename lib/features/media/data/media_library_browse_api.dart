import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';

String? _coverOrigin(Object? raw) {
  if (raw is Map && raw['origin'] is String) {
    final value = (raw['origin'] as String).trim();
    return value.isEmpty ? null : value;
  }
  return null;
}

class LibraryFolderBreadcrumbDto {
  const LibraryFolderBreadcrumbDto({required this.name, required this.path});

  final String name;
  final String path;

  factory LibraryFolderBreadcrumbDto.fromJson(Map<String, dynamic> json) {
    return LibraryFolderBreadcrumbDto(
      name: json['name'] as String? ?? '',
      path: json['path'] as String? ?? '',
    );
  }
}

class LibraryFolderMetaDto {
  const LibraryFolderMetaDto({
    required this.folderPath,
    this.displayName,
    this.coverMediaId,
    this.coverImageUrl,
  });

  final String folderPath;
  final String? displayName;
  final int? coverMediaId;
  final String? coverImageUrl;

  factory LibraryFolderMetaDto.fromJson(Map<String, dynamic> json) {
    return LibraryFolderMetaDto(
      folderPath: json['folder_path'] as String? ?? '',
      displayName: json['display_name'] as String?,
      coverMediaId: asIntOrNull(json['cover_media_id']),
      coverImageUrl: _coverOrigin(json['cover_image']),
    );
  }
}

class LibrarySubfolderCardDto {
  const LibrarySubfolderCardDto({
    required this.name,
    this.displayName,
    required this.path,
    this.itemCount = 0,
    this.childFolderCount = 0,
    this.totalDurationSeconds = 0,
    this.coverImageUrl,
    this.coverMediaId,
  });

  final String name;
  final String? displayName;
  final String path;
  final int itemCount;
  final int childFolderCount;
  final int totalDurationSeconds;
  final String? coverImageUrl;
  final int? coverMediaId;

  String get effectiveName =>
      (displayName != null && displayName!.trim().isNotEmpty)
      ? displayName!.trim()
      : name;

  factory LibrarySubfolderCardDto.fromJson(Map<String, dynamic> json) {
    return LibrarySubfolderCardDto(
      name: json['name'] as String? ?? '',
      displayName: json['display_name'] as String?,
      path: json['path'] as String? ?? '',
      itemCount: asInt(json['item_count']),
      childFolderCount: asInt(json['child_folder_count']),
      totalDurationSeconds: asInt(json['total_duration_seconds']),
      coverImageUrl: _coverOrigin(json['cover_image']),
      coverMediaId: asIntOrNull(json['cover_media_id']),
    );
  }
}

class LibraryFolderMediaItemDto {
  const LibraryFolderMediaItemDto({
    required this.mediaId,
    required this.kind,
    this.movieNumber,
    this.videoItemId,
    required this.title,
    required this.fileName,
    required this.relativePath,
    required this.folderPath,
    this.durationSeconds = 0,
    this.fileSizeBytes = 0,
    this.resolution,
    this.valid = true,
    this.matchStatus = 'matched',
    this.matchErrorReason,
    this.parsedMovieNumber,
    this.coverImageUrl,
    this.thinCoverImageUrl,
    this.playUrl,
    this.playProviderKey,
    this.createdAt,
  });

  final int mediaId;
  final String kind;
  final String? movieNumber;
  final int? videoItemId;
  final String title;
  final String fileName;
  final String relativePath;
  final String folderPath;
  final int durationSeconds;
  final int fileSizeBytes;
  final String? resolution;
  final bool valid;
  final String matchStatus;
  final String? matchErrorReason;
  final String? parsedMovieNumber;
  final String? coverImageUrl;
  final String? thinCoverImageUrl;
  final String? playUrl;
  final String? playProviderKey;
  final DateTime? createdAt;

  factory LibraryFolderMediaItemDto.fromJson(Map<String, dynamic> json) {
    return LibraryFolderMediaItemDto(
      mediaId: asInt(json['media_id']),
      kind: json['kind'] as String? ?? 'video',
      movieNumber: json['movie_number'] as String?,
      videoItemId: asIntOrNull(json['video_item_id']),
      title: json['title'] as String? ?? '',
      fileName: json['file_name'] as String? ?? '',
      relativePath: json['relative_path'] as String? ?? '',
      folderPath: json['folder_path'] as String? ?? '',
      durationSeconds: asInt(json['duration_seconds']),
      fileSizeBytes: asInt(json['file_size_bytes']),
      resolution: json['resolution'] as String?,
      valid: json['valid'] != false,
      matchStatus: json['match_status'] as String? ?? 'matched',
      matchErrorReason: json['match_error_reason'] as String?,
      parsedMovieNumber: json['parsed_movie_number'] as String?,
      coverImageUrl: _coverOrigin(json['cover_image']),
      thinCoverImageUrl: _coverOrigin(json['thin_cover_image']),
      playUrl: json['play_url'] as String?,
      playProviderKey: json['play_provider_key'] as String?,
      createdAt: asDateTime(json['created_at']),
    );
  }
}

class LibraryFolderBrowseDto {
  const LibraryFolderBrowseDto({
    required this.libraryId,
    required this.libraryName,
    required this.libraryMode,
    this.contentKind,
    required this.currentPath,
    this.breadcrumbs = const <LibraryFolderBreadcrumbDto>[],
    this.folderMeta,
    this.totalDescendantItems = 0,
    this.directItemCount = 0,
    this.subfolders = const <LibrarySubfolderCardDto>[],
    required this.items,
  });

  final int libraryId;
  final String libraryName;
  final String libraryMode;
  final String? contentKind;
  final String currentPath;
  final List<LibraryFolderBreadcrumbDto> breadcrumbs;
  final LibraryFolderMetaDto? folderMeta;
  final int totalDescendantItems;
  final int directItemCount;
  final List<LibrarySubfolderCardDto> subfolders;
  final PaginatedResponseDto<LibraryFolderMediaItemDto> items;

  /// 子目录全部为叶子节点时启用类 LMM 分季筛选条。
  bool get isLeafSeasonLevel =>
      currentPath.isNotEmpty &&
      subfolders.isNotEmpty &&
      subfolders.every((s) => s.childFolderCount == 0);

  factory LibraryFolderBrowseDto.fromJson(Map<String, dynamic> json) {
    final rawBreadcrumbs = json['breadcrumbs'];
    final rawSubfolders = json['subfolders'];
    final rawMeta = json['folder_meta'];
    final rawItems = asMap(json['items']);
    return LibraryFolderBrowseDto(
      libraryId: asInt(json['library_id']),
      libraryName: json['library_name'] as String? ?? '',
      libraryMode: json['library_mode'] as String? ?? 'external_scan',
      contentKind: json['content_kind'] as String?,
      currentPath: json['current_path'] as String? ?? '',
      breadcrumbs: rawBreadcrumbs is List
          ? rawBreadcrumbs
                .whereType<Map>()
                .map(
                  (e) => LibraryFolderBreadcrumbDto.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const <LibraryFolderBreadcrumbDto>[],
      folderMeta: rawMeta is Map
          ? LibraryFolderMetaDto.fromJson(Map<String, dynamic>.from(rawMeta))
          : null,
      totalDescendantItems: asInt(json['total_descendant_items']),
      directItemCount: asInt(json['direct_item_count']),
      subfolders: rawSubfolders is List
          ? rawSubfolders
                .whereType<Map>()
                .map(
                  (e) => LibrarySubfolderCardDto.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const <LibrarySubfolderCardDto>[],
      items: PaginatedResponseDto<LibraryFolderMediaItemDto>.fromJson(
        rawItems,
        LibraryFolderMediaItemDto.fromJson,
      ),
    );
  }
}

class UnmatchedMediaDto {
  const UnmatchedMediaDto({
    required this.mediaId,
    required this.libraryId,
    required this.fileName,
    required this.relativePath,
    required this.folderPath,
    this.fileSizeBytes = 0,
    this.durationSeconds = 0,
    this.resolution,
    this.valid = true,
    this.matchStatus = 'unmatched',
    this.matchErrorReason,
    this.matchErrorDetail,
    this.parsedMovieNumber,
    this.previewImageUrl,
    this.playUrl,
    this.playProviderKey,
    this.createdAt,
    this.updatedAt,
  });

  final int mediaId;
  final int libraryId;
  final String fileName;
  final String relativePath;
  final String folderPath;
  final int fileSizeBytes;
  final int durationSeconds;
  final String? resolution;
  final bool valid;
  final String matchStatus;
  final String? matchErrorReason;
  final String? matchErrorDetail;
  final String? parsedMovieNumber;
  final String? previewImageUrl;
  final String? playUrl;
  final String? playProviderKey;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UnmatchedMediaDto.fromJson(Map<String, dynamic> json) {
    return UnmatchedMediaDto(
      mediaId: asInt(json['media_id']),
      libraryId: asInt(json['library_id']),
      fileName: json['file_name'] as String? ?? '',
      relativePath: json['relative_path'] as String? ?? '',
      folderPath: json['folder_path'] as String? ?? '',
      fileSizeBytes: asInt(json['file_size_bytes']),
      durationSeconds: asInt(json['duration_seconds']),
      resolution: json['resolution'] as String?,
      valid: json['valid'] != false,
      matchStatus: json['match_status'] as String? ?? 'unmatched',
      matchErrorReason: json['match_error_reason'] as String?,
      matchErrorDetail: json['match_error_detail'] as String?,
      parsedMovieNumber: json['parsed_movie_number'] as String?,
      previewImageUrl: _coverOrigin(json['preview_image']),
      playUrl: json['play_url'] as String?,
      playProviderKey: json['play_provider_key'] as String?,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class UnmatchedMatchResultDto {
  const UnmatchedMatchResultDto({
    required this.mediaId,
    required this.movieId,
    required this.movieNumber,
  });

  final int mediaId;
  final int movieId;
  final String movieNumber;

  factory UnmatchedMatchResultDto.fromJson(Map<String, dynamic> json) {
    return UnmatchedMatchResultDto(
      mediaId: asInt(json['media_id']),
      movieId: asInt(json['movie_id']),
      movieNumber: json['movie_number'] as String? ?? '',
    );
  }
}

class MediaLibraryBrowseApi {
  const MediaLibraryBrowseApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<LibraryFolderBrowseDto> browseFolders({
    required int libraryId,
    String path = '',
    bool? includeDescendantItems,
    String? subfolder,
    String? query,
    String? sort,
    int page = 1,
    int pageSize = 40,
  }) async {
    final response = await _apiClient.get(
      '/media-libraries/$libraryId/folders',
      queryParameters: <String, dynamic>{
        if (path.isNotEmpty) 'path': path,
        if (includeDescendantItems != null)
          'include_descendant_items': includeDescendantItems,
        if (subfolder != null && subfolder.isNotEmpty) 'subfolder': subfolder,
        if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        if (sort != null && sort.isNotEmpty) 'sort': sort,
        'page': page,
        'page_size': pageSize,
      },
    );
    return LibraryFolderBrowseDto.fromJson(response);
  }

  Future<LibraryFolderMetaDto> upsertFolderMeta({
    required int libraryId,
    required String folderPath,
    String? displayName,
    int? coverMediaId,
  }) async {
    final response = await _apiClient.put(
      '/media-libraries/$libraryId/folder-meta',
      data: <String, dynamic>{
        'folder_path': folderPath,
        if (displayName != null) 'display_name': displayName,
        if (coverMediaId != null) 'cover_media_id': coverMediaId,
      },
    );
    return LibraryFolderMetaDto.fromJson(response);
  }

  Future<void> deleteFolderMeta({
    required int libraryId,
    required String folderPath,
  }) {
    return _apiClient.deleteNoContent(
      '/media-libraries/$libraryId/folder-meta',
      queryParameters: <String, dynamic>{'path': folderPath},
    );
  }

  Future<PaginatedResponseDto<UnmatchedMediaDto>> getUnmatched({
    required int libraryId,
    String status = 'unmatched',
    String? reason,
    String? search,
    bool validOnly = true,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _apiClient.get(
      '/media-libraries/$libraryId/unmatched',
      queryParameters: <String, dynamic>{
        'status': status,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'valid_only': validOnly,
        'page': page,
        'page_size': pageSize,
      },
    );
    return PaginatedResponseDto<UnmatchedMediaDto>.fromJson(
      response,
      UnmatchedMediaDto.fromJson,
    );
  }

  Future<ImportMetadataSearchResponseDto> searchUnmatchedMetadata({
    required int libraryId,
    required int mediaId,
    required String movieNumber,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/$libraryId/unmatched/$mediaId/metadata-search',
      data: <String, dynamic>{'movie_number': movieNumber},
    );
    return ImportMetadataSearchResponseDto.fromJson(response);
  }

  Future<UnmatchedMatchResultDto> matchUnmatched({
    required int libraryId,
    required int mediaId,
    String? candidateId,
    String? movieNumber,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/$libraryId/unmatched/$mediaId/match',
      data: <String, dynamic>{
        if (candidateId != null) 'candidate_id': candidateId,
        if (movieNumber != null) 'movie_number': movieNumber,
      },
    );
    return UnmatchedMatchResultDto.fromJson(response);
  }

  Future<UnmatchedMatchResultDto> createMovieForUnmatched({
    required int libraryId,
    required int mediaId,
    required String movieNumber,
    required String title,
    String summary = '',
    String? releaseDate,
    String? makerName,
    List<String> actorNames = const <String>[],
    List<String> tagNames = const <String>[],
    bool usePreviewAsCover = true,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/$libraryId/unmatched/$mediaId/create-movie',
      data: <String, dynamic>{
        'movie_number': movieNumber,
        'title': title,
        'summary': summary,
        if (releaseDate != null && releaseDate.trim().isNotEmpty)
          'release_date': releaseDate.trim(),
        if (makerName != null && makerName.trim().isNotEmpty)
          'maker_name': makerName.trim(),
        'actor_names': actorNames,
        'tag_names': tagNames,
        'use_preview_as_cover': usePreviewAsCover,
      },
    );
    return UnmatchedMatchResultDto.fromJson(response);
  }

  Future<MediaLibraryScanAcceptedDto> retryUnmatched({
    required int libraryId,
    List<int>? mediaIds,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/$libraryId/unmatched/retry',
      data: <String, dynamic>{if (mediaIds != null) 'media_ids': mediaIds},
    );
    return MediaLibraryScanAcceptedDto.fromJson(response);
  }

  Future<int> updateUnmatchedStatus({
    required int libraryId,
    required List<int> mediaIds,
    required String matchStatus,
  }) async {
    final response = await _apiClient.patch(
      '/media-libraries/$libraryId/unmatched/status',
      data: <String, dynamic>{
        'media_ids': mediaIds,
        'match_status': matchStatus,
      },
    );
    return asInt(response['updated_count']);
  }
}
