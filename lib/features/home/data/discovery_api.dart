import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';

class DiscoveryApi {
  const DiscoveryApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<PaginatedResponseDto<DailyRecommendationMovieDto>>
  getDailyRecommendations({int page = 1, int pageSize = 20}) async {
    final response = await _apiClient.get(
      '/daily-recommendations',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return PaginatedResponseDto<DailyRecommendationMovieDto>.fromJson(
      response,
      DailyRecommendationMovieDto.fromJson,
    );
  }

  Future<MomentRecommendationPageDto> getMomentRecommendations({
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _apiClient.get(
      '/moment-recommendations',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return MomentRecommendationPageDto.fromJson(response);
  }

  Future<PaginatedResponseDto<HotActressReleaseMovieDto>>
  getHotActressReleases({int page = 1, int pageSize = 20}) async {
    final response = await _apiClient.get(
      '/hot-actress-releases',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return PaginatedResponseDto<HotActressReleaseMovieDto>.fromJson(
      response,
      HotActressReleaseMovieDto.fromJson,
    );
  }

  Future<TasteProfileDto> getTasteProfile() async {
    final response = await _apiClient.get('/taste-profile');
    return TasteProfileDto.fromJson(response);
  }

  Future<RoamResponseDto> roamDiscovery({
    RoamScope scope = RoamScope.all,
    int limit = 24,
    int? seed,
    List<int> excludeMovieIds = const <int>[],
  }) async {
    final response = await _apiClient.post(
      '/discovery/roam',
      data: <String, dynamic>{
        'scope': scope.apiValue,
        'limit': limit,
        'seed': ?seed,
        'exclude_movie_ids': excludeMovieIds,
      },
    );
    return RoamResponseDto.fromJson(response);
  }
}
