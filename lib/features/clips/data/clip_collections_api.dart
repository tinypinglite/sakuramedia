import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/fetch_all_pages.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/shared/data/collection_update_payload.dart';

/// 切片合集接口：合集增删改查与成员管理。
class ClipCollectionsApi {
  const ClipCollectionsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// 列出全部合集（按更新时间倒序，后端已排序）。
  Future<List<ClipCollectionDto>> getCollections() async {
    final response = await _apiClient.getList('/clip-collections');
    return response.map(ClipCollectionDto.fromJson).toList();
  }

  Future<ClipCollectionDto> createCollection({
    required String name,
    String? description,
  }) async {
    final trimmedDescription = description?.trim();
    final response = await _apiClient.post(
      '/clip-collections',
      data: <String, dynamic>{
        'name': name.trim(),
        if (trimmedDescription != null && trimmedDescription.isNotEmpty)
          'description': trimmedDescription,
      },
    );
    return ClipCollectionDto.fromJson(response);
  }

  Future<ClipCollectionDto> getCollectionDetail({
    required int collectionId,
  }) async {
    final response = await _apiClient.get('/clip-collections/$collectionId');
    return ClipCollectionDto.fromJson(response);
  }

  Future<ClipCollectionDto> updateCollection({
    required int collectionId,
    required CollectionUpdatePayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/clip-collections/$collectionId',
      data: payload.toJson(),
    );
    return ClipCollectionDto.fromJson(response);
  }

  Future<void> deleteCollection({required int collectionId}) {
    return _apiClient.deleteNoContent('/clip-collections/$collectionId');
  }

  /// 合集内切片（按 `position` 升序，分页）。
  Future<PaginatedResponseDto<ClipCollectionClipItemDto>> getCollectionClips({
    required int collectionId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _apiClient.get(
      '/clip-collections/$collectionId/clips',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return PaginatedResponseDto<ClipCollectionClipItemDto>.fromJson(
      response,
      ClipCollectionClipItemDto.fromJson,
    );
  }

  /// 并发翻页拉取合集全部切片，按 `clipId` 去重以防翻页期间增删导致重复。
  Future<List<MediaClipDto>> getAllCollectionClips({
    required int collectionId,
    int pageSize = 50,
    int concurrency = 6,
  }) {
    return fetchAllPagesConcurrently<MediaClipDto, ClipCollectionClipItemDto>(
      fetchPage: (page) => getCollectionClips(
        collectionId: collectionId,
        page: page,
        pageSize: pageSize,
      ),
      extractItems: (response) => response.items.map((item) => item.clip),
      pageSize: pageSize,
      concurrency: concurrency,
      keyOf: (clip) => clip.clipId,
    );
  }

  /// 把切片追加到合集末尾（后端幂等，已存在则无副作用）。
  Future<void> addClipToCollection({
    required int collectionId,
    required int clipId,
  }) {
    return _apiClient.putNoContent(
      '/clip-collections/$collectionId/clips/$clipId',
    );
  }

  Future<void> removeClipFromCollection({
    required int collectionId,
    required int clipId,
  }) {
    return _apiClient.deleteNoContent(
      '/clip-collections/$collectionId/clips/$clipId',
    );
  }
}
