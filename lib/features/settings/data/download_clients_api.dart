import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

const Set<String> _defaultSupportedSourceKinds = <String>{'magnet', 'torrent'};

/// A configured download client bound to a media library.
///
/// The client implementation is owned by the library provider. The resource
/// only carries the library relation and opaque provider configuration; the
/// provider key is resolved from the referenced media library when needed.
class DownloadClientDto {
  const DownloadClientDto({
    required this.id,
    required this.name,
    required this.libraryId,
    this.providerConfig = const <String, dynamic>{},
    this.supportedSourceKinds = _defaultSupportedSourceKinds,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final int libraryId;
  final Map<String, dynamic> providerConfig;
  final Set<String> supportedSourceKinds;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory DownloadClientDto.fromJson(Map<String, dynamic> json) {
    return DownloadClientDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      libraryId: asInt(json['library_id']),
      providerConfig: json['provider_config'] == null
          ? const <String, dynamic>{}
          : Map<String, dynamic>.unmodifiable(asMap(json['provider_config'])),
      supportedSourceKinds: _sourceKindsFromJson(
        json['supported_source_kinds'],
      ),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class CreateDownloadClientPayload {
  const CreateDownloadClientPayload({
    required this.name,
    required this.libraryId,
    this.providerConfig = const <String, dynamic>{},
  });

  final String name;
  final int libraryId;
  final Map<String, dynamic> providerConfig;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'library_id': libraryId,
      'provider_config': providerConfig,
    };
  }
}

class UpdateDownloadClientPayload {
  const UpdateDownloadClientPayload({
    this.name,
    this.libraryId,
    this.providerConfig,
  });

  final String? name;
  final int? libraryId;
  final Map<String, dynamic>? providerConfig;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (libraryId != null) 'library_id': libraryId,
      if (providerConfig != null) 'provider_config': providerConfig,
    };
  }
}

class DownloadClientTestPayload {
  const DownloadClientTestPayload({
    required this.libraryId,
    required this.providerConfig,
    this.clientId,
  });

  final int libraryId;
  final Map<String, dynamic> providerConfig;
  final int? clientId;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'library_id': libraryId,
      'provider_config': providerConfig,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class DownloadClientDiagnosticCheckDto {
  const DownloadClientDiagnosticCheckDto({
    required this.key,
    required this.status,
    required this.code,
    required this.message,
    this.details,
  });

  final String key;
  final String status;
  final String code;
  final String message;
  final Map<String, dynamic>? details;

  factory DownloadClientDiagnosticCheckDto.fromJson(Map<String, dynamic> json) {
    return DownloadClientDiagnosticCheckDto(
      key: json['key'] as String? ?? '',
      status: json['status'] as String? ?? '',
      code: json['code'] as String? ?? '',
      message: json['message'] as String? ?? '',
      details: asMapOrNull(json['details']),
    );
  }
}

class DownloadClientDiagnosticReportDto {
  const DownloadClientDiagnosticReportDto({
    required this.status,
    required this.checks,
    required this.checkedAt,
    required this.elapsedMs,
  });

  final String status;
  final List<DownloadClientDiagnosticCheckDto> checks;
  final DateTime? checkedAt;
  final int elapsedMs;

  factory DownloadClientDiagnosticReportDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return DownloadClientDiagnosticReportDto(
      status: json['status'] as String? ?? '',
      checks: asObjectList(
        json['checks'],
        DownloadClientDiagnosticCheckDto.fromJson,
      ),
      checkedAt: asDateTime(json['checked_at']),
      elapsedMs: asInt(json['elapsed_ms']),
    );
  }
}

class DownloadClientsApi {
  const DownloadClientsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<DownloadClientDto>> getClients() async {
    final response = await _apiClient.getList('/download-clients');
    return response.map(DownloadClientDto.fromJson).toList(growable: false);
  }

  Future<DownloadClientDto> createClient(
    CreateDownloadClientPayload payload,
  ) async {
    final response = await _apiClient.post(
      '/download-clients',
      data: payload.toJson(),
    );
    return DownloadClientDto.fromJson(response);
  }

  Future<DownloadClientDto> updateClient({
    required int clientId,
    required UpdateDownloadClientPayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/download-clients/$clientId',
      data: payload.toJson(),
    );
    return DownloadClientDto.fromJson(response);
  }

  Future<DownloadClientDiagnosticReportDto> testClient(
    DownloadClientTestPayload payload,
  ) async {
    final response = await _apiClient.post(
      '/download-clients/test',
      data: payload.toJson(),
    );
    return DownloadClientDiagnosticReportDto.fromJson(response);
  }

  Future<void> deleteClient(int clientId) {
    return _apiClient.deleteNoContent('/download-clients/$clientId');
  }
}

Set<String> _sourceKindsFromJson(Object? value) {
  if (value is! List) {
    return _defaultSupportedSourceKinds;
  }
  return Set<String>.unmodifiable(
    value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty),
  );
}
