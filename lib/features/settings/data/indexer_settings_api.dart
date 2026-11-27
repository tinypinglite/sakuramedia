import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

class IndexerBoundClientDto {
  const IndexerBoundClientDto({required this.id, required this.name});

  final int id;
  final String name;

  factory IndexerBoundClientDto.fromJson(Map<String, dynamic> json) {
    return IndexerBoundClientDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
    );
  }
}

class IndexerEntryDto {
  const IndexerEntryDto({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.apiKey,
    required this.downloadClients,
  });

  final int id;
  final String name;
  final String url;
  final String kind;

  /// 每个索引器独立的 Torznab 鉴权 key；为空表示请求不携带 apikey。
  final String? apiKey;
  final List<IndexerBoundClientDto> downloadClients;

  bool get hasApiKey => apiKey?.trim().isNotEmpty ?? false;

  List<int> get downloadClientIds =>
      downloadClients.map((client) => client.id).toList(growable: false);

  String get downloadClientNames =>
      downloadClients.map((client) => client.name).join('、');

  factory IndexerEntryDto.fromJson(Map<String, dynamic> json) {
    return IndexerEntryDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      url: json['url'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      apiKey: json['api_key'] as String?,
      downloadClients: asObjectList(
        json['download_clients'],
        IndexerBoundClientDto.fromJson,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    final key = apiKey?.trim() ?? '';
    return <String, dynamic>{
      'name': name,
      'url': url,
      'kind': kind,
      'api_key': key.isEmpty ? null : key,
      'download_client_ids': downloadClientIds,
    };
  }
}

class IndexerSettingsDto {
  const IndexerSettingsDto({required this.indexers});

  final List<IndexerEntryDto> indexers;

  factory IndexerSettingsDto.fromJson(Map<String, dynamic> json) {
    return IndexerSettingsDto(
      indexers: asObjectList(json['indexers'], IndexerEntryDto.fromJson),
    );
  }
}

class UpdateIndexerSettingsPayload {
  const UpdateIndexerSettingsPayload({required this.indexers});

  final List<IndexerEntryDto> indexers;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'indexers': indexers.map((entry) => entry.toJson()).toList(),
    };
  }
}

class IndexerConnectionTestErrorDto {
  const IndexerConnectionTestErrorDto({
    required this.type,
    required this.message,
  });

  final String type;
  final String message;

  factory IndexerConnectionTestErrorDto.fromJson(Map<String, dynamic> json) {
    return IndexerConnectionTestErrorDto(
      type: json['type'] as String? ?? '',
      message: json['message'] as String? ?? '',
    );
  }
}

class IndexerConnectionTestResultDto {
  const IndexerConnectionTestResultDto({
    required this.healthy,
    required this.checkedAt,
    required this.query,
    required this.indexersChecked,
    required this.resultCount,
    required this.elapsedMs,
    required this.error,
  });

  final bool healthy;
  final DateTime? checkedAt;
  final String query;
  final int indexersChecked;
  final int resultCount;
  final int elapsedMs;
  final IndexerConnectionTestErrorDto? error;

  factory IndexerConnectionTestResultDto.fromJson(Map<String, dynamic> json) {
    return IndexerConnectionTestResultDto(
      healthy: json['healthy'] as bool? ?? false,
      checkedAt: asDateTime(json['checked_at']),
      query: json['query'] as String? ?? '',
      indexersChecked: asInt(json['indexers_checked']),
      resultCount: asInt(json['result_count']),
      elapsedMs: asInt(json['elapsed_ms']),
      error: asObjectOrNull(
        json['error'],
        IndexerConnectionTestErrorDto.fromJson,
      ),
    );
  }
}

class IndexerSettingsApi {
  const IndexerSettingsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<IndexerSettingsDto> getSettings() async {
    final response = await _apiClient.get('/indexer-settings');
    return IndexerSettingsDto.fromJson(response);
  }

  Future<IndexerSettingsDto> updateSettings(
    UpdateIndexerSettingsPayload payload,
  ) async {
    final response = await _apiClient.patch(
      '/indexer-settings',
      data: payload.toJson(),
    );
    return IndexerSettingsDto.fromJson(response);
  }

  Future<IndexerConnectionTestResultDto> testConnection() async {
    final response = await _apiClient.post('/indexer-settings/test');
    return IndexerConnectionTestResultDto.fromJson(response);
  }
}
