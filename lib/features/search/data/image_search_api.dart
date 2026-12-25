import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';

class ImageSearchApi {
  const ImageSearchApi({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<ImageSearchSessionDto> createSession({
    required Uint8List fileBytes,
    required String fileName,
    String? mimeType,
    int pageSize = 20,
    List<int>? movieIds,
    List<int>? excludeMovieIds,
    double? scoreThreshold,
    ImageSearchTarget target = ImageSearchTarget.thumbnail,
  }) async {
    final formData = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(
        fileBytes,
        filename: fileName,
        contentType: _mediaTypeFromMimeType(mimeType),
      ),
      ..._commonFields(
        pageSize: pageSize,
        movieIds: movieIds,
        excludeMovieIds: excludeMovieIds,
        scoreThreshold: scoreThreshold,
      ),
    });
    final response = await _apiClient.post(
      _sessionPath(target),
      data: formData,
    );
    return ImageSearchSessionDto.fromJson(response, target: target);
  }

  Future<ImageSearchSessionDto> createTextSession({
    required String text,
    int pageSize = 20,
    List<int>? movieIds,
    List<int>? excludeMovieIds,
    double? scoreThreshold,
    ImageSearchTarget target = ImageSearchTarget.thumbnail,
  }) async {
    final formData = FormData.fromMap(<String, dynamic>{
      'text': text,
      ..._commonFields(
        pageSize: pageSize,
        movieIds: movieIds,
        excludeMovieIds: excludeMovieIds,
        scoreThreshold: scoreThreshold,
      ),
    });
    final response = await _apiClient.post(
      _textSessionPath(target),
      data: formData,
    );
    return ImageSearchSessionDto.fromJson(response, target: target);
  }

  Future<ImageSearchSessionDto> getNextResults({
    required String sessionId,
    required String cursor,
    ImageSearchTarget target = ImageSearchTarget.thumbnail,
  }) async {
    final response = await _apiClient.get(
      '${_sessionPath(target)}/$sessionId/results',
      queryParameters: <String, dynamic>{'cursor': cursor},
    );
    return ImageSearchSessionDto.fromJson(response, target: target);
  }

  Future<List<ImageSearchResultItemDto>> getPlotSimilarThumbnails({
    required int mediaId,
    required int imageId,
  }) async {
    final response = await _apiClient.getList(
      '/media/$mediaId/plot-similar-thumbnails',
      queryParameters: <String, dynamic>{'image_id': imageId},
    );
    return response.map(ImageSearchResultItemDto.fromJson).toList();
  }

  Map<String, dynamic> _commonFields({
    required int pageSize,
    required List<int>? movieIds,
    required List<int>? excludeMovieIds,
    required double? scoreThreshold,
  }) {
    final include = _encodeIdList(movieIds);
    final exclude = _encodeIdList(excludeMovieIds);
    return <String, dynamic>{
      'page_size': '$pageSize',
      if (include.isNotEmpty) 'movie_ids': include,
      if (exclude.isNotEmpty) 'exclude_movie_ids': exclude,
      if (scoreThreshold != null) 'score_threshold': '$scoreThreshold',
    };
  }

  String _sessionPath(ImageSearchTarget target) => switch (target) {
    ImageSearchTarget.thumbnail => '/image-search/sessions',
    ImageSearchTarget.plot => '/image-search/plot-sessions',
    ImageSearchTarget.cover => '/image-search/cover-sessions',
  };

  String _textSessionPath(ImageSearchTarget target) => switch (target) {
    ImageSearchTarget.thumbnail => '/image-search/text-sessions',
    ImageSearchTarget.plot => '/image-search/plot-text-sessions',
    ImageSearchTarget.cover => '/image-search/cover-text-sessions',
  };

  String _encodeIdList(List<int>? ids) {
    if (ids == null || ids.isEmpty) return '';
    final seen = <int>{};
    return [
      for (final id in ids)
        if (id > 0 && seen.add(id)) id,
    ].join(',');
  }

  MediaType? _mediaTypeFromMimeType(String? mimeType) {
    final normalized = mimeType?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    final parts = normalized.split('/');
    if (parts.length != 2) return null;
    return MediaType(parts[0], parts[1]);
  }
}
