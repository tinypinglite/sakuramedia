import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

/// 非 JAV 视频条目接口（`/videos`）。
class VideosApi {
  const VideosApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<PaginatedResponseDto<VideoItemListItemDto>> getVideos({
    String? query,
    String? sort,
    bool uncollected = false,
    int? libraryId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final trimmedQuery = query?.trim();
    final response = await _apiClient.get(
      '/videos',
      queryParameters: <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        if (trimmedQuery != null && trimmedQuery.isNotEmpty)
          'query': trimmedQuery,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
        if (uncollected) 'uncollected': true,
        if (libraryId != null) 'library_id': libraryId,
      },
    );
    return PaginatedResponseDto<VideoItemListItemDto>.fromJson(
      response,
      VideoItemListItemDto.fromJson,
    );
  }

  Future<VideoItemDetailDto> getVideoDetail({required int videoId}) async {
    final response = await _apiClient.get('/videos/$videoId');
    return VideoItemDetailDto.fromJson(response);
  }

  Future<VideoItemDetailDto> setVideoCover({
    required int videoId,
    required int thumbnailId,
  }) async {
    final response = await _apiClient.patch(
      '/videos/$videoId',
      data: <String, dynamic>{'cover_thumbnail_id': thumbnailId},
    );
    return VideoItemDetailDto.fromJson(response);
  }

  Future<void> deleteVideo(int videoId) {
    return _apiClient.deleteNoContent('/videos/$videoId');
  }
}
