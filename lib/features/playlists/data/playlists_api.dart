import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';

class PlaylistsApi {
  const PlaylistsApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<PlaylistDto>> getPlaylists({bool includeSystem = true}) async {
    final response = await _apiClient.getList(
      '/playlists',
      queryParameters: <String, dynamic>{'include_system': includeSystem},
    );
    return response.map(PlaylistDto.fromJson).toList();
  }

  Future<PlaylistDto> createPlaylist({
    required String name,
    String? description,
    String kind = PlaylistKind.custom,
    Map<String, dynamic>? smartFilter,
  }) async {
    final response = await _apiClient.post(
      '/playlists',
      data: <String, dynamic>{
        'name': name.trim(),
        'kind': kind,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (smartFilter != null) 'filter': smartFilter,
      },
    );
    return PlaylistDto.fromJson(response);
  }

  Future<PlaylistDto> getPlaylistDetail({required int playlistId}) async {
    final response = await _apiClient.get('/playlists/$playlistId');
    return PlaylistDto.fromJson(response);
  }

  Future<PlaylistDto> updatePlaylist({
    required int playlistId,
    required UpdatePlaylistPayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/playlists/$playlistId',
      data: payload.toJson(),
    );
    return PlaylistDto.fromJson(response);
  }

  Future<void> deletePlaylist(int playlistId) {
    return _apiClient.deleteNoContent('/playlists/$playlistId');
  }

  Future<PaginatedResponseDto<MovieListItemDto>> getPlaylistMovies({
    required int playlistId,
    int page = 1,
    int pageSize = 20,
    String? sort,
    List<String>? statuses,
    String? statusMatch,
    List<String>? watchStatuses,
    String? watchMatch,
    String? subtitleStatus,
    List<int>? years,
    List<String>? resolutions,
    List<int>? tagIds,
    String? tagMatch,
    List<int>? mediaTagIds,
    String? mediaTagMatch,
  }) async {
    final response = await _apiClient.get(
      '/playlists/$playlistId/movies',
      queryParameters: <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        if (sort != null) 'sort': sort,
        if (statuses != null) 'statuses': statuses.join(','),
        if (statusMatch != null) 'status_match': statusMatch,
        if (watchStatuses != null) 'watch_statuses': watchStatuses.join(','),
        if (watchMatch != null) 'watch_match': watchMatch,
        if (subtitleStatus != null) 'subtitle_status': subtitleStatus,
        if (years != null) 'year': years.join(','),
        if (resolutions != null) 'resolutions': resolutions.join(','),
        if (tagIds != null) 'tag_ids': tagIds.join(','),
        if (tagMatch != null) 'tag_match': tagMatch,
        if (mediaTagIds != null) 'media_tag_ids': mediaTagIds.join(','),
        if (mediaTagMatch != null) 'media_tag_match': mediaTagMatch,
      },
    );
    return PaginatedResponseDto<MovieListItemDto>.fromJson(
      response,
      MovieListItemDto.fromJson,
    );
  }

  Future<void> addMovieToPlaylist({
    required int playlistId,
    required String movieNumber,
  }) {
    return _apiClient.putNoContent(
      '/playlists/$playlistId/movies/$movieNumber',
    );
  }

  Future<PlaylistMovieBatchAddResultDto> addMoviesToPlaylist({
    required int playlistId,
    required List<String> movieNumbers,
  }) async {
    final response = await _apiClient.post(
      '/playlists/$playlistId/movies',
      data: <String, dynamic>{'movie_numbers': movieNumbers},
    );
    return PlaylistMovieBatchAddResultDto.fromJson(response);
  }

  Future<void> removeMovieFromPlaylist({
    required int playlistId,
    required String movieNumber,
  }) {
    return _apiClient.deleteNoContent(
      '/playlists/$playlistId/movies/$movieNumber',
    );
  }
}
