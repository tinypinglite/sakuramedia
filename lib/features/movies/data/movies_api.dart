import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/network/api_sse_event.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_manual_scrape_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_rating_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

class MovieCollectionRulesDto {
  const MovieCollectionRulesDto({
    required this.durationThresholdMinutes,
    required this.numberPrefixes,
    required this.numberSuffixes,
    required this.tagNames,
    this.recalculationQueued = false,
  });

  final int? durationThresholdMinutes;
  final List<String> numberPrefixes;
  final List<String> numberSuffixes;
  final List<String> tagNames;
  final bool recalculationQueued;

  factory MovieCollectionRulesDto.fromJson(Map<String, dynamic> json) {
    return MovieCollectionRulesDto(
      durationThresholdMinutes: asIntOrNull(json['duration_threshold_minutes']),
      numberPrefixes: asStringList(json['number_prefixes'], trim: true),
      numberSuffixes: asStringList(json['number_suffixes'], trim: true),
      tagNames: asStringList(json['tag_names'], trim: true),
      recalculationQueued: asBool(json['recalculation_queued']),
    );
  }
}

class MovieCollectionPrefixPreviewDto {
  const MovieCollectionPrefixPreviewDto({
    required this.prefix,
    required this.alreadyExists,
    required this.matchedTotal,
    required this.willMarkCount,
    required this.alreadyCollectionCount,
    required this.skippedOwnedCount,
  });

  final String prefix;
  final bool alreadyExists;
  final int matchedTotal;
  final int willMarkCount;
  final int alreadyCollectionCount;
  final int skippedOwnedCount;

  factory MovieCollectionPrefixPreviewDto.fromJson(Map<String, dynamic> json) {
    return MovieCollectionPrefixPreviewDto(
      prefix: asStringOrNull(json['prefix'], trim: true) ?? '',
      alreadyExists: asBool(json['already_exists']),
      matchedTotal: asInt(json['matched_total']),
      willMarkCount: asInt(json['will_mark_count']),
      alreadyCollectionCount: asInt(json['already_collection_count']),
      skippedOwnedCount: asInt(json['skipped_owned_count']),
    );
  }
}

class MovieCollectionPrefixAddResultDto {
  const MovieCollectionPrefixAddResultDto({
    required this.prefix,
    required this.updatedCount,
    required this.updatedMovieNumbers,
  });

  final String prefix;
  final int updatedCount;
  final List<String> updatedMovieNumbers;

  factory MovieCollectionPrefixAddResultDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return MovieCollectionPrefixAddResultDto(
      prefix: asStringOrNull(json['prefix'], trim: true) ?? '',
      updatedCount: asInt(json['updated_count']),
      updatedMovieNumbers: asStringList(
        json['updated_movie_numbers'],
        trim: true,
      ),
    );
  }
}

final RegExp _numericUncensoredPattern = RegExp(r'^\d+[-_]\d+$');
final RegExp _hyphenatedCollectionPrefixPattern = RegExp(
  r'^([A-Z0-9]+(?:-(?!S?\d+[A-Z]?(?:-|$))[A-Z0-9]*[A-Z][A-Z0-9]*)*)-S?\d+[A-Z]?(?:-[A-Z0-9]+)*$',
);
final RegExp _compactCollectionPrefixPattern = RegExp(
  r'^([A-Z]{2,10})\d{2,6}[A-Z]?$',
);
final RegExp _asciiLetterPattern = RegExp(r'[A-Z]');

/// 提取可用于合集规则的厂牌前缀；FC2、纯数字无码与单字母前缀返回 null。
String? extractMovieCollectionPrefix(String movieNumber) {
  final trimmed = movieNumber.trim().toUpperCase().replaceAll(' ', '');
  if (trimmed.isEmpty ||
      _numericUncensoredPattern.hasMatch(trimmed) ||
      trimmed.startsWith('FC2')) {
    return null;
  }
  final normalized = trimmed.replaceAll('_', '-');
  final hyphenMatch = _hyphenatedCollectionPrefixPattern.firstMatch(normalized);
  if (hyphenMatch != null) {
    final prefix = hyphenMatch.group(1)!;
    return prefix.length >= 2 && _asciiLetterPattern.hasMatch(prefix)
        ? prefix
        : null;
  }
  return _compactCollectionPrefixPattern.firstMatch(normalized)?.group(1);
}

class MovieMakerOptionDto {
  const MovieMakerOptionDto({required this.name, required this.movieCount});

  final String name;
  final int movieCount;

  factory MovieMakerOptionDto.fromJson(Map<String, dynamic> json) {
    return MovieMakerOptionDto(
      name: json['name'] as String? ?? '',
      movieCount: asInt(json['movie_count']),
    );
  }
}

class MovieSeriesOptionDto {
  const MovieSeriesOptionDto({
    required this.seriesId,
    required this.name,
    required this.movieCount,
  });

  final int seriesId;
  final String name;
  final int movieCount;

  factory MovieSeriesOptionDto.fromJson(Map<String, dynamic> json) {
    return MovieSeriesOptionDto(
      seriesId: asInt(json['series_id']),
      name: json['name'] as String? ?? '',
      movieCount: asInt(json['movie_count']),
    );
  }
}

class MoviesApi {
  const MoviesApi({
    required ApiClient apiClient,
    AppLocalizations Function()? l10n,
  }) : _apiClient = apiClient,
       _l10n = l10n;

  final ApiClient _apiClient;
  final AppLocalizations Function()? _l10n;

  AppLocalizations get _localizations => _l10n?.call() ?? AppLocalizationsZh();

  Future<PaginatedResponseDto<MovieListItemDto>> getMovies({
    MovieStatusFilter? status,
    MovieWatchStatusFilter? watchStatus,
    MovieSubtitleStatusFilter? subtitleStatus,
    MovieCollectionTypeFilter? collectionType,
    MovieNumberSourceFilter? numberSource,
    String? sort,
    int? actorId,
    List<int>? years,
    List<int>? tagIds,
    TagMatchMode? tagMatch,
    List<int>? mediaTagIds,
    TagMatchMode? mediaTagMatch,
    MovieInteractionFilter? interaction,
    int? actorAgeMin,
    int? actorAgeMax,
    String? resolution,
    String? makerName,
    String? directorName,
    bool? blacklisted,
    bool? includeBlacklisted,
    bool? rated,
    int? libraryId,
    String? query,
    int page = 1,
    int pageSize = 20,
  }) async {
    final queryParameters = <String, dynamic>{
      'page': page,
      'page_size': pageSize,
    };
    if (query != null && query.isNotEmpty) {
      queryParameters['query'] = query;
    }
    if (status != null) {
      queryParameters['status'] = status.apiValue;
    }
    if (watchStatus != null && watchStatus != MovieWatchStatusFilter.all) {
      queryParameters['watch_status'] = watchStatus.apiValue;
    }
    if (subtitleStatus != null &&
        subtitleStatus != MovieSubtitleStatusFilter.all) {
      queryParameters['subtitle_status'] = subtitleStatus.apiValue;
    }
    if (collectionType != null) {
      queryParameters['collection_type'] = collectionType.apiValue;
    }
    if (numberSource != null) {
      queryParameters['number_source'] = numberSource.apiValue;
    }
    if (sort != null && sort.isNotEmpty) {
      queryParameters['sort'] = sort;
    }
    if (actorId != null) {
      queryParameters['actor_id'] = actorId;
    }
    if (years != null && years.isNotEmpty) {
      // 降序拼接，保证同一选择集合的请求 URL 稳定。
      final ordered = years.toList()..sort((a, b) => b.compareTo(a));
      queryParameters['year'] = ordered.join(',');
    }
    interaction?.addQueryParameters(queryParameters);
    if (resolution != null) {
      queryParameters['resolution'] = resolution;
    }
    final normalizedMakerName = makerName?.trim();
    if (normalizedMakerName != null && normalizedMakerName.isNotEmpty) {
      queryParameters['maker_name'] = normalizedMakerName;
    }
    final normalizedDirectorName = directorName?.trim();
    if (normalizedDirectorName != null && normalizedDirectorName.isNotEmpty) {
      queryParameters['director_name'] = normalizedDirectorName;
    }
    if (actorAgeMin != null) {
      queryParameters['actor_age_min'] = actorAgeMin;
    }
    if (actorAgeMax != null) {
      queryParameters['actor_age_max'] = actorAgeMax;
    }
    if (blacklisted != null) {
      queryParameters['blacklisted'] = blacklisted;
    }
    if (includeBlacklisted != null) {
      queryParameters['include_blacklisted'] = includeBlacklisted;
    }
    if (rated == true) {
      queryParameters['rated'] = true;
    }
    if (libraryId != null) {
      queryParameters['library_id'] = libraryId;
    }
    if (tagIds != null && tagIds.isNotEmpty) {
      queryParameters['tag_ids'] = tagIds.join(',');
      // tag_match 仅在传 tag_ids 时生效：or 命中任一标签，and 须同时命中全部。
      if (tagMatch != null) {
        queryParameters['tag_match'] = tagMatch.apiValue;
      }
    }
    if (mediaTagIds != null && mediaTagIds.isNotEmpty) {
      queryParameters['media_tag_ids'] = mediaTagIds.join(',');
      if (mediaTagMatch != null) {
        queryParameters['media_tag_match'] = mediaTagMatch.apiValue;
      }
    }

    final response = await _apiClient.get(
      '/movies',
      queryParameters: queryParameters,
    );
    return PaginatedResponseDto<MovieListItemDto>.fromJson(
      response,
      MovieListItemDto.fromJson,
    );
  }

  Future<MovieInteractionFilterOptionsDto> getInteractionFilterOptions() async {
    final response = await _apiClient.get('/movies/interaction-filter-options');
    return MovieInteractionFilterOptionsDto.fromJson(response);
  }

  Future<List<MovieMakerOptionDto>> getMovieMakers({
    String? query,
    int limit = 50,
  }) async {
    final trimmed = query?.trim();
    final response = await _apiClient.getList(
      '/movies/makers',
      queryParameters: <String, dynamic>{
        'limit': limit,
        if (trimmed != null && trimmed.isNotEmpty) 'query': trimmed,
      },
    );
    return response.map(MovieMakerOptionDto.fromJson).toList();
  }

  Future<List<MovieSeriesOptionDto>> getMovieSeries({
    String? query,
    List<int>? ids,
    int limit = 50,
  }) async {
    if (ids != null && ids.isEmpty) {
      return const <MovieSeriesOptionDto>[];
    }
    final trimmed = query?.trim();
    final response = await _apiClient.getList(
      '/movies/series',
      queryParameters: <String, dynamic>{
        if (ids == null) 'limit': limit,
        if (ids != null) 'ids': ids.join(','),
        if (trimmed != null && trimmed.isNotEmpty) 'query': trimmed,
      },
    );
    return response.map(MovieSeriesOptionDto.fromJson).toList();
  }

  Future<PaginatedResponseDto<MovieListItemDto>> getLatestMovies({
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _apiClient.get(
      '/movies/latest',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return PaginatedResponseDto<MovieListItemDto>.fromJson(
      response,
      MovieListItemDto.fromJson,
    );
  }

  Future<PaginatedResponseDto<MovieListItemDto>>
  getSubscribedActorsLatestMovies({int page = 1, int pageSize = 20}) async {
    final response = await _apiClient.get(
      '/movies/subscribed-actors/latest',
      queryParameters: <String, dynamic>{'page': page, 'page_size': pageSize},
    );
    return PaginatedResponseDto<MovieListItemDto>.fromJson(
      response,
      MovieListItemDto.fromJson,
    );
  }

  Future<PaginatedResponseDto<MovieListItemDto>> getMoviesBySeries({
    required int seriesId,
    int page = 1,
    int pageSize = 24,
  }) async {
    final response = await _apiClient.post(
      '/movies/by-series',
      data: <String, dynamic>{
        'series_id': seriesId,
        'page': page,
        'page_size': pageSize,
      },
    );
    return PaginatedResponseDto<MovieListItemDto>.fromJson(
      response,
      MovieListItemDto.fromJson,
    );
  }

  Future<MovieDetailDto> getMovieDetail({required String movieNumber}) async {
    final response = await _apiClient.get('/movies/$movieNumber');
    return MovieDetailDto.fromJson(response);
  }

  Future<MovieDetailDto> refreshMovieMetadata({
    required String movieNumber,
  }) async {
    final response = await _apiClient.post(
      '/movies/$movieNumber/metadata-refresh',
      receiveTimeout: const Duration(minutes: 2),
    );
    return MovieDetailDto.fromJson(response);
  }

  Future<List<MovieManualScrapeSourceDto>> getManualScrapeSources({
    required String movieNumber,
  }) async {
    final response = await _apiClient.getList(
      '/movies/$movieNumber/manual-scrape/sources',
    );
    return response.map(MovieManualScrapeSourceDto.fromJson).toList();
  }

  Future<MovieManualScrapePreviewDto> previewManualScrape({
    required String movieNumber,
    required String pluginId,
    String? queryMovieNumber,
  }) async {
    final normalizedQuery = queryMovieNumber?.trim();
    final response = await _apiClient.post(
      '/movies/$movieNumber/manual-scrape/preview',
      data: <String, dynamic>{
        'plugin_id': pluginId,
        if (normalizedQuery != null && normalizedQuery.isNotEmpty)
          'query_movie_number': normalizedQuery,
      },
      receiveTimeout: const Duration(minutes: 2),
    );
    return MovieManualScrapePreviewDto.fromJson(response);
  }

  Future<MovieDetailDto> applyManualScrape({
    required String movieNumber,
    required String previewId,
    required List<MovieManualScrapeField> fields,
  }) async {
    final response = await _apiClient.post(
      '/movies/$movieNumber/manual-scrape/apply',
      data: <String, dynamic>{
        'preview_id': previewId,
        'fields': fields.map((field) => field.wireValue).toList(),
      },
      receiveTimeout: const Duration(minutes: 2),
    );
    return MovieDetailDto.fromJson(response);
  }

  Future<void> discardManualScrapePreview({
    required String movieNumber,
    required String previewId,
  }) {
    return _apiClient.deleteNoContent(
      '/movies/$movieNumber/manual-scrape/previews/$previewId',
    );
  }

  Future<MovieTranslateResultDto> translateMovie({
    required String movieNumber,
    bool force = true,
    bool backfillSummary = true,
  }) async {
    final response = await _apiClient.post(
      '/movies/$movieNumber/translate',
      data: <String, dynamic>{
        'force': force,
        'backfill_summary': backfillSummary,
      },
      receiveTimeout: const Duration(minutes: 2),
    );
    return MovieTranslateResultDto.fromJson(response);
  }

  /// 幂等加入演员；首次编辑后影片演员表转为人工管理。
  Future<void> addMovieActor({
    required String movieNumber,
    required int actorId,
  }) {
    return _apiClient.putNoContent('/movies/$movieNumber/actors/$actorId');
  }

  /// 幂等移除演员；只解除关联，不删除女优资料。
  Future<void> removeMovieActor({
    required String movieNumber,
    required int actorId,
  }) {
    return _apiClient.deleteNoContent('/movies/$movieNumber/actors/$actorId');
  }

  Future<MovieMergedPlaybackDto> getMergedPlayback({
    required String movieNumber,
    required int libraryId,
    List<int>? mediaIds,
  }) async {
    final response = await _apiClient.get(
      '/movies/$movieNumber/merged-playback',
      queryParameters: <String, dynamic>{
        'library_id': libraryId,
        if (mediaIds != null) 'media_ids': mediaIds.join(','),
      },
    );
    return MovieMergedPlaybackDto.fromJson(response);
  }

  Future<List<RatingDimensionDto>> getRatingDimensions() async {
    final response = await _apiClient.getList('/movie-rating-dimensions');
    return response.map(RatingDimensionDto.fromJson).toList();
  }

  Future<RatingDimensionDto> createRatingDimension({
    required String name,
    int maxValue = 5,
  }) async {
    final response = await _apiClient.post(
      '/movie-rating-dimensions',
      data: <String, dynamic>{'name': name.trim(), 'max_value': maxValue},
    );
    return RatingDimensionDto.fromJson(response);
  }

  Future<RatingDimensionDto> updateRatingDimension({
    required int dimensionId,
    required String name,
    int? maxValue,
    double? weight,
  }) async {
    final response = await _apiClient.put(
      '/movie-rating-dimensions/$dimensionId',
      data: <String, dynamic>{
        'name': name.trim(),
        'max_value': ?maxValue,
        'weight': ?weight,
      },
    );
    return RatingDimensionDto.fromJson(response);
  }

  Future<void> deleteRatingDimension(int dimensionId) {
    return _apiClient.deleteNoContent('/movie-rating-dimensions/$dimensionId');
  }

  Future<MovieRatingDto> getMovieRating({required String movieNumber}) async {
    final response = await _apiClient.get('/movies/$movieNumber/rating');
    return MovieRatingDto.fromJson(response);
  }

  Future<MovieRatingDto> saveMovieRating({
    required String movieNumber,
    required Map<int, int> values,
  }) async {
    final response = await _apiClient.put(
      '/movies/$movieNumber/rating',
      data: <String, dynamic>{
        'values': values.map((key, value) => MapEntry(key.toString(), value)),
      },
    );
    return MovieRatingDto.fromJson(response);
  }

  Future<void> deleteMovieRating(String movieNumber) {
    return _apiClient.deleteNoContent('/movies/$movieNumber/rating');
  }

  Future<List<MovieListItemDto>> getSimilarMovies({
    required String movieNumber,
    int limit = 15,
  }) async {
    final response = await _apiClient.getList(
      '/movies/$movieNumber/similar',
      queryParameters: <String, dynamic>{'limit': limit},
    );
    return response.map(MovieListItemDto.fromJson).toList();
  }

  Future<List<MovieReviewDto>> getMovieReviews({
    required String movieNumber,
    int page = 1,
    int pageSize = 20,
    MovieReviewSort sort = MovieReviewSort.recently,
  }) async {
    final response = await _apiClient.getList(
      '/movies/$movieNumber/reviews',
      queryParameters: <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        'sort': sort.apiValue,
      },
    );
    return response.map(MovieReviewDto.fromJson).toList();
  }

  Future<MovieSubtitleListDto> getMovieSubtitles({
    required String movieNumber,
  }) async {
    final response = await _apiClient.get('/movies/$movieNumber/subtitles');
    return MovieSubtitleListDto.fromJson(response);
  }

  Future<void> deleteMovieSubtitle({
    required String movieNumber,
    required int subtitleId,
  }) {
    return _apiClient.deleteNoContent(
      '/movies/$movieNumber/subtitles/$subtitleId',
    );
  }

  Future<ParsedMovieNumberDto> parseMovieNumber({required String query}) async {
    final response = await _apiClient.post(
      '/movies/search/parse-number',
      data: <String, dynamic>{'query': query.trim()},
    );
    return ParsedMovieNumberDto.fromJson(response);
  }

  Future<MovieCollectionStatusDto> getMovieCollectionStatus({
    required String movieNumber,
  }) async {
    final response = await _apiClient.get(
      '/movies/$movieNumber/collection-status',
    );
    return MovieCollectionStatusDto.fromJson(response);
  }

  Future<UpdateMovieCollectionTypeResultDto> updateMovieCollectionType({
    required List<String> movieNumbers,
    required MovieCollectionType collectionType,
  }) async {
    final response = await _apiClient.patch(
      '/movies/collection-type',
      data: <String, dynamic>{
        'movie_numbers': movieNumbers,
        'collection_type': collectionType.apiValue,
      },
    );
    return UpdateMovieCollectionTypeResultDto.fromJson(response);
  }

  Future<MovieCollectionRulesDto> getMovieCollectionRules() async {
    final response = await _apiClient.get('/movies/collection-rules');
    return MovieCollectionRulesDto.fromJson(response);
  }

  Future<MovieCollectionRulesDto> updateMovieCollectionRules(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiClient.put(
      '/movies/collection-rules',
      data: data,
    );
    return MovieCollectionRulesDto.fromJson(response);
  }

  Future<MovieCollectionPrefixPreviewDto> previewMovieCollectionPrefix(
    String prefix,
  ) async {
    final response = await _apiClient.post(
      '/movies/collection-rules/prefixes/preview',
      data: <String, dynamic>{'prefix': prefix},
    );
    return MovieCollectionPrefixPreviewDto.fromJson(response);
  }

  Future<MovieCollectionPrefixAddResultDto> addMovieCollectionPrefix(
    String prefix,
  ) async {
    final response = await _apiClient.post(
      '/movies/collection-rules/prefixes',
      data: <String, dynamic>{'prefix': prefix},
    );
    return MovieCollectionPrefixAddResultDto.fromJson(response);
  }

  Stream<MovieSearchStreamUpdate> searchOnlineMoviesStream({
    required String movieNumber,
  }) {
    return _apiClient
        .postSse(
          '/movies/metadata-imports',
          data: <String, dynamic>{'movie_number': movieNumber},
        )
        .map(_mapMovieSearchStreamEvent);
  }

  Future<void> subscribeMovie({required String movieNumber}) {
    return _apiClient.putNoContent('/movies/$movieNumber/subscription');
  }

  Future<void> unsubscribeMovie({
    required String movieNumber,
    bool deleteMedia = false,
  }) {
    return _apiClient.deleteNoContent(
      '/movies/$movieNumber/subscription',
      queryParameters: <String, dynamic>{'delete_media': deleteMedia},
    );
  }

  /// 手动标记已看/未看；`state` 只接受 [MovieWatchStatusFilter.watched] 与
  /// [MovieWatchStatusFilter.unwatched]。
  Future<void> setMovieWatchState({
    required String movieNumber,
    required MovieWatchStatusFilter state,
  }) async {
    await _apiClient.put(
      '/movies/$movieNumber/watch-state',
      data: <String, dynamic>{'state': state.apiValue},
    );
  }

  Future<void> setMoviesBlacklisted({
    required List<String> movieNumbers,
    required bool isBlacklisted,
  }) {
    const path = '/movies/blacklist';
    final data = <String, dynamic>{'movie_numbers': movieNumbers};
    return isBlacklisted
        ? _apiClient.putNoContent(path, data: data)
        : _apiClient.deleteNoContent(path, data: data);
  }

  Future<MovieSubscriptionBatchResultDto> batchSubscribeMovies({
    required List<String> movieNumbers,
  }) async {
    final response = await _apiClient.post(
      '/movies/subscriptions',
      data: <String, dynamic>{'movie_numbers': movieNumbers},
    );
    return MovieSubscriptionBatchResultDto.fromJson(response);
  }

  Future<MovieSubscriptionBatchResultDto> batchUnsubscribeMovies({
    required List<String> movieNumbers,
  }) async {
    final response = await _apiClient.post(
      '/movies/unsubscriptions',
      data: <String, dynamic>{'movie_numbers': movieNumbers},
    );
    return MovieSubscriptionBatchResultDto.fromJson(response);
  }

  MovieSearchStreamUpdate _mapMovieSearchStreamEvent(ApiSseEvent event) {
    final payload = event.jsonData;

    switch (event.event) {
      case 'search_started':
        return MovieSearchStreamUpdate(
          stage: 'search_started',
          message: _localizations.sseMovieSearchingExternal,
        );
      case 'movie_found':
        return MovieSearchStreamUpdate(
          stage: 'movie_found',
          message: _localizations.sseMovieCandidatesFetched,
          total: payload['total'] as int?,
          sourceErrors: MetadataSourceErrorDto.listFromJson(
            payload['source_errors'],
          ),
        );
      case 'upsert_started':
        return MovieSearchStreamUpdate(
          stage: 'upsert_started',
          message: _localizations.sseMovieImportingOnline,
          total: payload['total'] as int?,
        );
      case 'upsert_finished':
        return MovieSearchStreamUpdate(
          stage: 'upsert_finished',
          message: _localizations.sseMovieOnlineImportFinished,
          stats: CatalogSearchStreamStats.fromLooseJson(payload),
        );
      case 'completed':
        final reason = payload['reason'] as String?;
        return MovieSearchStreamUpdate(
          stage: 'completed',
          message: _localizations.sseMovieOnlineSearchFinished,
          results: asObjectList(payload['movies'], MovieListItemDto.fromJson),
          success: payload['success'] as bool? ?? false,
          reason: reason,
          stats: payload.containsKey('stats') || payload.containsKey('total')
              ? CatalogSearchStreamStats.fromLooseJson(payload)
              : null,
          sourceErrors: MetadataSourceErrorDto.listFromJson(
            payload['source_errors'],
          ),
        );
      default:
        return MovieSearchStreamUpdate(
          stage: event.event,
          message: _localizations.sseMovieSyncingOnlineResults,
        );
    }
  }
}

class MovieSearchStreamUpdate {
  const MovieSearchStreamUpdate({
    required this.stage,
    required this.message,
    this.current,
    this.total,
    this.results = const <MovieListItemDto>[],
    this.success,
    this.reason,
    this.stats,
    this.sourceErrors = const <MetadataSourceErrorDto>[],
  });

  final String stage;
  final String message;
  final int? current;
  final int? total;
  final List<MovieListItemDto> results;
  final bool? success;
  final String? reason;
  final CatalogSearchStreamStats? stats;
  final List<MetadataSourceErrorDto> sourceErrors;

  bool get isComplete => stage == 'completed';
}

class CatalogSearchStreamStats {
  const CatalogSearchStreamStats({
    required this.total,
    required this.createdCount,
    required this.alreadyExistsCount,
    required this.failedCount,
  });

  final int total;
  final int createdCount;
  final int alreadyExistsCount;
  final int failedCount;

  factory CatalogSearchStreamStats.fromJson(Map<String, dynamic> json) {
    return CatalogSearchStreamStats(
      total: json['total'] as int? ?? 0,
      createdCount: json['created_count'] as int? ?? 0,
      alreadyExistsCount: json['already_exists_count'] as int? ?? 0,
      failedCount: json['failed_count'] as int? ?? 0,
    );
  }

  factory CatalogSearchStreamStats.fromLooseJson(Map<String, dynamic> json) {
    if (json.containsKey('stats') && json['stats'] is Map) {
      return CatalogSearchStreamStats.fromJson(
        (json['stats'] as Map).map(
          (dynamic key, dynamic value) => MapEntry(key.toString(), value),
        ),
      );
    }
    return CatalogSearchStreamStats.fromJson(json);
  }
}

class MovieTranslateResultDto {
  const MovieTranslateResultDto({
    required this.movieNumber,
    required this.title,
    required this.summary,
    required this.titleTranslated,
    required this.summaryTranslated,
    required this.summaryBackfilled,
    required this.titleStatus,
    required this.summaryStatus,
    this.errorMessage,
  });

  final String movieNumber;
  final String title;
  final String summary;
  final bool titleTranslated;
  final bool summaryTranslated;
  final bool summaryBackfilled;
  final String titleStatus;
  final String summaryStatus;
  final String? errorMessage;

  factory MovieTranslateResultDto.fromJson(Map<String, dynamic> json) {
    return MovieTranslateResultDto(
      movieNumber: asStringOrNull(json['movie_number'], trim: true) ?? '',
      title: asStringOrNull(json['title']) ?? '',
      summary: asStringOrNull(json['summary']) ?? '',
      titleTranslated: asBool(json['title_translated']),
      summaryTranslated: asBool(json['summary_translated']),
      summaryBackfilled: asBool(json['summary_backfilled']),
      titleStatus: asStringOrNull(json['title_status'], trim: true) ?? '',
      summaryStatus: asStringOrNull(json['summary_status'], trim: true) ?? '',
      errorMessage: asStringOrNull(json['error_message'], trim: true),
    );
  }
}
