import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';

class StorageConnectionSpaceUsageDto {
  const StorageConnectionSpaceUsageDto({
    this.totalBytes,
    this.usedBytes,
    this.freeBytes,
  });

  final int? totalBytes;
  final int? usedBytes;
  final int? freeBytes;

  factory StorageConnectionSpaceUsageDto.fromJson(Map<String, dynamic> json) {
    return StorageConnectionSpaceUsageDto(
      totalBytes: asIntOrNull(json['total_bytes']),
      usedBytes: asIntOrNull(json['used_bytes']),
      freeBytes: asIntOrNull(json['free_bytes']),
    );
  }
}

class StorageProviderCatalogDto {
  const StorageProviderCatalogDto({
    required this.providerKey,
    required this.displayName,
    this.connectionConfigFields = const <ProviderConfigFieldDto>[],
    this.connectionLogin,
    this.managedLibraryConfigFields = const <ProviderConfigFieldDto>[],
    this.supportsExternalScan = false,
    this.supportsExternalScanSidecars = false,
    this.externalScanConfigFields = const <ProviderConfigFieldDto>[],
    this.supportsConnectionBrowse = false,
  });

  final String providerKey;
  final String displayName;
  final List<ProviderConfigFieldDto> connectionConfigFields;
  final ProviderLoginDto? connectionLogin;
  final List<ProviderConfigFieldDto> managedLibraryConfigFields;
  final bool supportsExternalScan;
  final bool supportsExternalScanSidecars;
  final List<ProviderConfigFieldDto> externalScanConfigFields;
  final bool supportsConnectionBrowse;

  /// 兼容现有 [MediaProviderLoginCard] 与 [ProviderLoginPage] 的适配视图。
  MediaProviderDto asLoginProviderDto() => MediaProviderDto(
    providerKey: providerKey,
    displayName: displayName,
    libraryConfigFields: connectionConfigFields,
    downloadConfigFields: null,
    libraryLogin: connectionLogin,
  );

  factory StorageProviderCatalogDto.fromJson(Map<String, dynamic> json) {
    List<ProviderConfigFieldDto> parseFields(Object? raw, String path) {
      if (raw is! List) return const <ProviderConfigFieldDto>[];
      return raw
          .whereType<Map>()
          .map(
            (e) => ProviderConfigFieldDto.fromJson(
              Map<String, dynamic>.from(e),
              path: path,
            ),
          )
          .toList();
    }

    final rawLogin = json['connection_login'];
    return StorageProviderCatalogDto(
      providerKey: json['provider_key'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      connectionConfigFields: parseFields(
        json['connection_config_fields'],
        'storage_provider.connection_config_fields',
      ),
      connectionLogin: rawLogin is Map
          ? ProviderLoginDto.fromJson(
              Map<String, dynamic>.from(rawLogin),
              path: 'storage_provider.connection_login',
            )
          : null,
      managedLibraryConfigFields: parseFields(
        json['managed_library_config_fields'],
        'storage_provider.managed_library_config_fields',
      ),
      supportsExternalScan: json['supports_external_scan'] == true,
      supportsExternalScanSidecars:
          json['supports_external_scan_sidecars'] == true,
      externalScanConfigFields: parseFields(
        json['external_scan_config_fields'],
        'storage_provider.external_scan_config_fields',
      ),
      supportsConnectionBrowse: json['supports_connection_browse'] == true,
    );
  }
}

class StorageConnectionDto {
  const StorageConnectionDto({
    required this.id,
    required this.name,
    required this.providerKey,
    this.providerDisplayName,
    this.connectionConfig = const <String, dynamic>{},
    this.accountKey,
    this.libraryCount = 0,
    this.supportsExternalScan = false,
    this.supportsExternalScanSidecars = false,
    this.supportsConnectionBrowse = false,
    this.spaceUsage,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String name;
  final String providerKey;
  final String? providerDisplayName;
  final Map<String, dynamic> connectionConfig;
  final String? accountKey;
  final int libraryCount;
  final bool supportsExternalScan;
  final bool supportsExternalScanSidecars;
  final bool supportsConnectionBrowse;
  final StorageConnectionSpaceUsageDto? spaceUsage;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory StorageConnectionDto.fromJson(Map<String, dynamic> json) {
    final rawSpace = json['space_usage'];
    return StorageConnectionDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      providerKey: json['provider_key'] as String? ?? '',
      providerDisplayName: json['provider_display_name'] as String?,
      connectionConfig: asMap(json['connection_config']),
      accountKey: json['account_key'] as String?,
      libraryCount: asInt(json['library_count']),
      supportsExternalScan: json['supports_external_scan'] == true,
      supportsExternalScanSidecars:
          json['supports_external_scan_sidecars'] == true,
      supportsConnectionBrowse: json['supports_connection_browse'] == true,
      spaceUsage: rawSpace is Map
          ? StorageConnectionSpaceUsageDto.fromJson(
              Map<String, dynamic>.from(rawSpace),
            )
          : null,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class CreateStorageConnectionPayload {
  const CreateStorageConnectionPayload({
    required this.name,
    required this.providerKey,
    this.connectionConfig = const <String, dynamic>{},
    this.authSessionId,
  });

  final String name;
  final String providerKey;
  final Map<String, dynamic> connectionConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'provider_key': providerKey,
    'connection_config': connectionConfig,
    if (authSessionId != null) 'auth_session_id': authSessionId,
  };
}

class UpdateStorageConnectionPayload {
  const UpdateStorageConnectionPayload({
    this.name,
    this.connectionConfig,
    this.authSessionId,
  });

  final String? name;
  final Map<String, dynamic>? connectionConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (name != null) 'name': name,
    if (connectionConfig != null) 'connection_config': connectionConfig,
    if (authSessionId != null) 'auth_session_id': authSessionId,
  };
}

class StorageConnectionDiagnosticCheckDto {
  const StorageConnectionDiagnosticCheckDto({
    required this.key,
    required this.status,
    required this.code,
    required this.message,
  });

  final String key;
  final String status;
  final String code;
  final String message;

  factory StorageConnectionDiagnosticCheckDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return StorageConnectionDiagnosticCheckDto(
      key: json['key'] as String? ?? '',
      status: json['status'] as String? ?? 'failed',
      code: json['code'] as String? ?? '',
      message: json['message'] as String? ?? '',
    );
  }
}

class StorageConnectionTestResultDto {
  const StorageConnectionTestResultDto({
    required this.status,
    this.checks = const <StorageConnectionDiagnosticCheckDto>[],
  });

  final String status;
  final List<StorageConnectionDiagnosticCheckDto> checks;

  bool get isOk => status == 'ok';

  factory StorageConnectionTestResultDto.fromJson(Map<String, dynamic> json) {
    final rawChecks = json['checks'];
    return StorageConnectionTestResultDto(
      status: json['status'] as String? ?? 'failed',
      checks: rawChecks is List
          ? rawChecks
                .whereType<Map>()
                .map(
                  (item) => StorageConnectionDiagnosticCheckDto.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const <StorageConnectionDiagnosticCheckDto>[],
    );
  }
}

class StorageConnectionBrowseResponseDto {
  const StorageConnectionBrowseResponseDto({
    required this.connectionId,
    required this.entries,
    this.nextCursor,
  });

  final int connectionId;
  final List<ImportBrowseEntryDto> entries;
  final String? nextCursor;

  factory StorageConnectionBrowseResponseDto.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawEntries = json['entries'];
    return StorageConnectionBrowseResponseDto(
      connectionId: asInt(json['connection_id']),
      entries: rawEntries is List
          ? rawEntries
                .whereType<Map>()
                .map(
                  (item) => ImportBrowseEntryDto.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const <ImportBrowseEntryDto>[],
      nextCursor: json['next_cursor'] as String?,
    );
  }
}

class StorageConnectionsApi {
  const StorageConnectionsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<StorageProviderCatalogDto>> getProviders() async {
    final response = await _apiClient.getList('/storage-connections/providers');
    return response.map(StorageProviderCatalogDto.fromJson).toList();
  }

  Future<List<StorageConnectionDto>> getConnections({
    bool includeSpaceUsage = true,
  }) async {
    final response = await _apiClient.getList(
      '/storage-connections',
      queryParameters: <String, dynamic>{
        if (includeSpaceUsage) 'include_space_usage': true,
      },
    );
    return response.map(StorageConnectionDto.fromJson).toList();
  }

  Future<StorageConnectionDto> createConnection(
    CreateStorageConnectionPayload payload,
  ) async {
    final response = await _apiClient.post(
      '/storage-connections',
      data: payload.toJson(),
    );
    return StorageConnectionDto.fromJson(response);
  }

  Future<StorageConnectionDto> updateConnection({
    required int connectionId,
    required UpdateStorageConnectionPayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/storage-connections/$connectionId',
      data: payload.toJson(),
    );
    return StorageConnectionDto.fromJson(response);
  }

  Future<void> deleteConnection(int connectionId) {
    return _apiClient.deleteNoContent('/storage-connections/$connectionId');
  }

  Future<StorageConnectionTestResultDto> testConnection(
    int connectionId,
  ) async {
    final response = await _apiClient.post(
      '/storage-connections/$connectionId/test',
    );
    return StorageConnectionTestResultDto.fromJson(response);
  }

  Future<StorageConnectionBrowseResponseDto> browseConnection({
    required int connectionId,
    Map<String, dynamic>? parentRef,
    String? cursor,
    int limit = 100,
  }) async {
    final response = await _apiClient.post(
      '/storage-connections/$connectionId/browse',
      data: <String, dynamic>{
        if (parentRef != null) 'parent_ref': parentRef,
        if (cursor != null) 'cursor': cursor,
        'limit': limit,
      },
    );
    return StorageConnectionBrowseResponseDto.fromJson(response);
  }
}
