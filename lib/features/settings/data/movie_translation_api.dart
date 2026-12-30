import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

enum MovieTranslationApiType {
  chatCompletions('chat_completions'),
  responses('responses');

  const MovieTranslationApiType(this.apiValue);

  final String apiValue;

  static MovieTranslationApiType fromApiValue(String? raw) {
    for (final value in values) {
      if (value.apiValue == raw) return value;
    }
    return MovieTranslationApiType.chatCompletions;
  }
}

enum MovieTranslationReasoningEffort {
  none('none'),
  low('low'),
  medium('medium'),
  high('high'),
  max('max'),
  auto('auto');

  const MovieTranslationReasoningEffort(this.apiValue);

  final String apiValue;

  static MovieTranslationReasoningEffort fromApiValue(String? raw) {
    for (final value in values) {
      if (value.apiValue == raw) return value;
    }
    return MovieTranslationReasoningEffort.none;
  }
}

enum MovieTranslationTargetLanguage {
  zhCN('zh-CN'),
  en('en');

  const MovieTranslationTargetLanguage(this.apiValue);

  final String apiValue;

  static MovieTranslationTargetLanguage fromApiValue(String? raw) {
    for (final value in values) {
      if (value.apiValue == raw) return value;
    }
    return MovieTranslationTargetLanguage.zhCN;
  }
}

class MovieTranslationApi {
  const MovieTranslationApi({required this.apiClient});

  static const _testTimeout = Duration(minutes: 2);

  final ApiClient apiClient;

  Future<MovieTranslationSettingsDto> getSettings() async {
    final response = await apiClient.get('/system/movie-translation/settings');
    return MovieTranslationSettingsDto.fromJson(response);
  }

  Future<MovieTranslationSettingsDto> updateSettings(
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.put(
      '/system/movie-translation/settings',
      data: payload,
    );
    return MovieTranslationSettingsDto.fromJson(response);
  }

  Future<MovieTranslationTestResultDto> testConnection([
    Map<String, dynamic>? payload,
  ]) async {
    final response = await apiClient.post(
      '/system/movie-translation/test',
      data: payload,
      receiveTimeout: _testTimeout,
    );
    return MovieTranslationTestResultDto.fromJson(response);
  }

  Future<int> resetTranslations() async {
    final response = await apiClient.post('/system/movie-translation/reset');
    return asInt(response['reset_count']);
  }
}

class MovieTranslationSettingsDto {
  const MovieTranslationSettingsDto({
    this.enabled = false,
    this.hasApiKey = false,
    this.baseUrl = 'https://api.deepseek.com',
    this.model = 'deepseek-flash',
    this.apiType = MovieTranslationApiType.chatCompletions,
    this.reasoningEffort = MovieTranslationReasoningEffort.none,
    this.timeoutSeconds = 60.0,
    this.minReleaseYear,
    this.targetLanguage = MovieTranslationTargetLanguage.zhCN,
    this.updatedAt,
  });

  final bool enabled;
  final bool hasApiKey;
  final String baseUrl;
  final String model;
  final MovieTranslationApiType apiType;
  final MovieTranslationReasoningEffort reasoningEffort;
  final double timeoutSeconds;
  final int? minReleaseYear;
  final MovieTranslationTargetLanguage targetLanguage;
  final DateTime? updatedAt;

  factory MovieTranslationSettingsDto.fromJson(Map<String, dynamic> json) {
    return MovieTranslationSettingsDto(
      enabled: asBool(json['enabled']),
      hasApiKey: asBool(json['has_api_key']),
      baseUrl: asStringOrNull(json['base_url'], trim: true) ?? '',
      model: asStringOrNull(json['model'], trim: true) ?? '',
      apiType: MovieTranslationApiType.fromApiValue(
        asStringOrNull(json['api_type'], trim: true),
      ),
      reasoningEffort: MovieTranslationReasoningEffort.fromApiValue(
        asStringOrNull(json['reasoning_effort'], trim: true),
      ),
      timeoutSeconds: asDoubleOrNull(json['timeout_seconds']) ?? 60.0,
      minReleaseYear: asIntOrNull(json['min_release_year']),
      targetLanguage: MovieTranslationTargetLanguage.fromApiValue(
        asStringOrNull(json['target_language'], trim: true),
      ),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class MovieTranslationTestResultDto {
  const MovieTranslationTestResultDto({
    required this.ok,
    required this.durationMs,
    this.sampleOutput,
    this.errorCode,
    this.errorMessage,
  });

  final bool ok;
  final int durationMs;
  final String? sampleOutput;
  final String? errorCode;
  final String? errorMessage;

  factory MovieTranslationTestResultDto.fromJson(Map<String, dynamic> json) {
    return MovieTranslationTestResultDto(
      ok: asBool(json['ok']),
      durationMs: asInt(json['duration_ms']),
      sampleOutput: asStringOrNull(json['sample_output'], trim: true),
      errorCode: asStringOrNull(json['error_code'], trim: true),
      errorMessage: asStringOrNull(json['error_message'], trim: true),
    );
  }
}
