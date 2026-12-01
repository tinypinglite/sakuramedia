import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/fetch_all_pages.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/shared/data/collection_update_payload.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';

/// 视频合集接口（`/video-collections`）。合集列表为非分页 `List`；成员端点分页拉取。
class VideoCollectionsApi {
  const VideoCollectionsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<VideoCollectionDto>> getCollections() async {
    final response = await _apiClient.getList('/video-collections');
    return response.map(VideoCollectionDto.fromJson).toList();
  }

  Future<VideoCollectionDto> createCollection({
    required String name,
    String description = '',
  }) async {
    final response = await _apiClient.post(
      '/video-collections',
      data: <String, dynamic>{'name': name.trim(), 'description': description},
    );
    return VideoCollectionDto.fromJson(response);
  }

  Future<VideoCollectionDto> getCollection({required int collectionId}) async {
    final response = await _apiClient.get('/video-collections/$collectionId');
    return VideoCollectionDto.fromJson(response);
  }

  Future<VideoCollectionDto> updateCollection({
    required int collectionId,
    required CollectionUpdatePayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/video-collections/$collectionId',
      data: payload.toJson(),
    );
    return VideoCollectionDto.fromJson(response);
  }

  Future<void> deleteCollection(int collectionId) {
    return _apiClient.deleteNoContent('/video-collections/$collectionId');
  }

  /// 分页拉取合集成员。[sort] 为 `null` 时按手动顺序（`position:asc`）返回；
  /// [includePlayUrl] 为 true 时内联首个媒体签名播放地址供连播页复用。
  Future<PaginatedResponseDto<VideoCollectionItemDto>> getCollectionItems({
    required int collectionId,
    String? sort,
    int page = 1,
    int pageSize = 100,
    bool includePlayUrl = false,
  }) async {
    final response = await _apiClient.get(
      '/video-collections/$collectionId/videos',
      queryParameters: <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
        if (includePlayUrl) 'include_play_url': true,
      },
    );
    return PaginatedResponseDto<VideoCollectionItemDto>.fromJson(
      response,
      VideoCollectionItemDto.fromJson,
    );
  }

  /// 并发翻页拉取合集全部成员，并按 `video.id` 去重。
  Future<List<VideoCollectionItemDto>> getAllCollectionItems({
    required int collectionId,
    String? sort,
    bool includePlayUrl = false,
    int pageSize = 100,
    int concurrency = 6,
  }) {
    return fetchAllPagesConcurrently<
      VideoCollectionItemDto,
      VideoCollectionItemDto
    >(
      fetchPage: (page) => getCollectionItems(
        collectionId: collectionId,
        sort: sort,
        page: page,
        pageSize: pageSize,
        includePlayUrl: includePlayUrl,
      ),
      extractItems: (response) => response.items,
      pageSize: pageSize,
      concurrency: concurrency,
      keyOf: (item) => item.video.id,
    );
  }

  Future<void> addVideoToCollection({
    required int collectionId,
    required int videoItemId,
  }) {
    return _apiClient.putNoContent(
      '/video-collections/$collectionId/videos/$videoItemId',
    );
  }

  Future<void> removeVideoFromCollection({
    required int collectionId,
    required int videoItemId,
  }) {
    return _apiClient.deleteNoContent(
      '/video-collections/$collectionId/videos/$videoItemId',
    );
  }
}
