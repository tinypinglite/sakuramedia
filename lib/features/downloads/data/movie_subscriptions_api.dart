import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';

/// 影片订阅管理只读与搜索重置接口（订阅写入走 `MoviesApi`）。
class MovieSubscriptionsApi {
  const MovieSubscriptionsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<PaginatedResponseDto<MovieSubscriptionListItemDto>> getSubscriptions({
    int page = 1,
    int pageSize = 20,
    MovieSubscriptionStatus? status,
    MovieSubscriptionSort? sort,
    String? search,
  }) async {
    final statusValue = status?.apiValue;
    final trimmedSearch = search?.trim();
    final response = await _apiClient.get(
      '/movie-subscriptions',
      queryParameters: <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        'status': ?statusValue,
        if (sort != null) 'sort': sort.apiValue,
        if (trimmedSearch != null && trimmedSearch.isNotEmpty)
          'search': trimmedSearch,
      },
    );
    return PaginatedResponseDto<MovieSubscriptionListItemDto>.fromJson(
      response,
      MovieSubscriptionListItemDto.fromJson,
    );
  }

  Future<MovieSubscriptionStatusCountsDto> getStatusCounts() async {
    final response = await _apiClient.get('/movie-subscriptions/status-counts');
    return MovieSubscriptionStatusCountsDto.fromJson(response);
  }

  Future<MovieSubscriptionSearchResetResponseDto> resetSearches({
    List<int>? movieIds,
    MovieSubscriptionStatus? status,
  }) async {
    final statusValue = status?.apiValue;
    final data = <String, dynamic>{
      'movie_ids': ?movieIds,
      'status': ?statusValue,
    };
    final response = await _apiClient.post(
      '/movie-subscriptions/search/reset',
      data: data.isEmpty ? null : data,
    );
    return MovieSubscriptionSearchResetResponseDto.fromJson(response);
  }
}

class MovieSubscriptionSearchResetResponseDto {
  const MovieSubscriptionSearchResetResponseDto({required this.resetCount});

  final int resetCount;

  factory MovieSubscriptionSearchResetResponseDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return MovieSubscriptionSearchResetResponseDto(
      resetCount: asInt(json['reset_count']),
    );
  }
}
