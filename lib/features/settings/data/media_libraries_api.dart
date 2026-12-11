import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

/// 媒体库实例（托管式 managed / 外部扫描式 external_scan）。
class MediaLibraryDto {
  const MediaLibraryDto({
    required this.id,
    required this.name,
    this.connectionId = 0,
    this.connectionName = '',
    required this.providerKey,
    this.libraryMode = 'managed',
    this.contentKind,
    this.libraryConfig = const <String, dynamic>{},
    this.providerConfig = const <String, dynamic>{},
    this.scanSettings = const <String, dynamic>{},
    this.defaultViewMode = 'auto',
    this.lastScanAt,
    this.lastScanSummary,
    this.isScanning = false,
    this.activeScanTaskRunId,
    this.supportsInPlaceImport = false,
    this.itemCount,
    this.validMediaCount,
    this.invalidMediaCount,
    this.unmatchedCount,
    this.previewCovers = const <String>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final int connectionId;
  final String connectionName;
  final String providerKey;
  final String libraryMode;
  final String? contentKind;
  final Map<String, dynamic> libraryConfig;
  final Map<String, dynamic> providerConfig;
  final Map<String, dynamic> scanSettings;
  final String defaultViewMode;
  final DateTime? lastScanAt;
  final Map<String, dynamic>? lastScanSummary;
  final bool isScanning;
  final int? activeScanTaskRunId;
  final bool supportsInPlaceImport;
  final int? itemCount;
  final int? validMediaCount;
  final int? invalidMediaCount;
  final int? unmatchedCount;
  final List<String> previewCovers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isManaged => libraryMode == 'managed';
  bool get isExternalScan => libraryMode == 'external_scan';
  bool get isJavScan => isExternalScan && contentKind == 'jav';
  bool get isVideoScan => isExternalScan && contentKind == 'video';

  factory MediaLibraryDto.fromJson(Map<String, dynamic> json) {
    final config = asMap(json['provider_config']);
    final libConfig = json['library_config'] is Map
        ? asMap(json['library_config'])
        : config;
    final providerKey = json['provider_key'];
    if (providerKey is! String || providerKey.trim().isEmpty) {
      throw const FormatException(
        'media_library.provider_key must be a non-empty string',
      );
    }
    final rawCovers = json['preview_covers'];
    final covers = <String>[];
    if (rawCovers is List) {
      for (final item in rawCovers) {
        if (item is Map && item['origin'] is String) {
          final origin = (item['origin'] as String).trim();
          if (origin.isNotEmpty) covers.add(origin);
        }
      }
    }
    final rawSummary = json['last_scan_summary'];
    return MediaLibraryDto(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      connectionId: asInt(json['connection_id']),
      connectionName: json['connection_name'] as String? ?? '',
      providerKey: providerKey,
      libraryMode: json['library_mode'] as String? ?? 'managed',
      contentKind: json['content_kind'] as String?,
      libraryConfig: libConfig,
      providerConfig: config,
      scanSettings: asMap(json['scan_settings']),
      defaultViewMode: json['default_view_mode'] as String? ?? 'auto',
      lastScanAt: asDateTime(json['last_scan_at']),
      lastScanSummary: rawSummary is Map
          ? Map<String, dynamic>.from(rawSummary)
          : null,
      isScanning: json['is_scanning'] == true,
      activeScanTaskRunId: asIntOrNull(json['active_scan_task_run_id']),
      supportsInPlaceImport: json['supports_in_place_import'] == true,
      itemCount: asIntOrNull(json['item_count']),
      validMediaCount: asIntOrNull(json['valid_media_count']),
      invalidMediaCount: asIntOrNull(json['invalid_media_count']),
      unmatchedCount: asIntOrNull(json['unmatched_count']),
      previewCovers: covers,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class CreateMediaLibraryPayload {
  const CreateMediaLibraryPayload({
    required this.name,
    this.connectionId,
    this.libraryMode = 'managed',
    this.contentKind,
    this.libraryConfig,
    this.scanSettings,
    this.defaultViewMode = 'auto',
    this.providerKey,
    this.providerConfig = const <String, dynamic>{},
    this.authSessionId,
  });

  final String name;
  final int? connectionId;
  final String libraryMode;
  final String? contentKind;
  final Map<String, dynamic>? libraryConfig;
  final Map<String, dynamic>? scanSettings;
  final String defaultViewMode;
  final String? providerKey;
  final Map<String, dynamic> providerConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() {
    if (connectionId != null) {
      return <String, dynamic>{
        'name': name,
        'connection_id': connectionId,
        'library_mode': libraryMode,
        if (contentKind != null) 'content_kind': contentKind,
        if (libraryConfig != null) 'library_config': libraryConfig,
        if (scanSettings != null) 'scan_settings': scanSettings,
        'default_view_mode': defaultViewMode,
      };
    }
    return <String, dynamic>{
      'name': name,
      if (providerKey != null) 'provider_key': providerKey,
      'provider_config': providerConfig,
      if (authSessionId != null) 'auth_session_id': authSessionId,
    };
  }
}

class UpdateMediaLibraryPayload {
  const UpdateMediaLibraryPayload({
    this.name,
    this.libraryConfig,
    this.scanSettings,
    this.defaultViewMode,
    this.providerConfig,
    this.authSessionId,
  });

  final String? name;
  final Map<String, dynamic>? libraryConfig;
  final Map<String, dynamic>? scanSettings;
  final String? defaultViewMode;
  final Map<String, dynamic>? providerConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (libraryConfig != null) 'library_config': libraryConfig,
      if (scanSettings != null) 'scan_settings': scanSettings,
      if (defaultViewMode != null) 'default_view_mode': defaultViewMode,
      if (providerConfig != null) 'provider_config': providerConfig,
      if (authSessionId != null) 'auth_session_id': authSessionId,
    };
  }
}

class MediaLibraryScanAcceptedDto {
  const MediaLibraryScanAcceptedDto({
    required this.taskRunId,
    required this.taskKey,
    required this.state,
  });

  final int taskRunId;
  final String taskKey;
  final String state;

  factory MediaLibraryScanAcceptedDto.fromJson(Map<String, dynamic> json) {
    return MediaLibraryScanAcceptedDto(
      taskRunId: asInt(json['task_run_id']),
      taskKey: json['task_key'] as String? ?? '',
      state: json['state'] as String? ?? 'pending',
    );
  }
}

class MediaLibrariesApi {
  const MediaLibrariesApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<MediaLibraryDto>> getLibraries({
    String? mode,
    String? contentKind,
    bool includeStats = false,
  }) async {
    final response = await _apiClient.getList(
      '/media-libraries',
      queryParameters: <String, dynamic>{
        if (mode != null && mode.isNotEmpty) 'mode': mode,
        if (contentKind != null && contentKind.isNotEmpty)
          'content_kind': contentKind,
        if (includeStats) 'include_stats': true,
      },
    );
    return response.map(MediaLibraryDto.fromJson).toList();
  }

  Future<MediaLibraryDto> getLibrary(
    int libraryId, {
    bool includeStats = true,
  }) async {
    final response = await _apiClient.get(
      '/media-libraries/$libraryId',
      queryParameters: <String, dynamic>{'include_stats': includeStats},
    );
    return MediaLibraryDto.fromJson(response);
  }

  Future<MediaLibraryDto> createLibrary(
    CreateMediaLibraryPayload payload,
  ) async {
    final response = await _apiClient.post(
      '/media-libraries',
      data: payload.toJson(),
    );
    return MediaLibraryDto.fromJson(response);
  }

  Future<MediaLibraryDto> updateLibrary({
    required int libraryId,
    required UpdateMediaLibraryPayload payload,
  }) async {
    final response = await _apiClient.patch(
      '/media-libraries/$libraryId',
      data: payload.toJson(),
    );
    return MediaLibraryDto.fromJson(response);
  }

  Future<void> deleteLibrary(int libraryId, {bool purgeIndex = false}) {
    return _apiClient.deleteNoContent(
      '/media-libraries/$libraryId',
      queryParameters: <String, dynamic>{if (purgeIndex) 'purge_index': true},
    );
  }

  Future<MediaLibraryScanAcceptedDto> triggerScan(
    int libraryId, {
    bool allowEmptyRoot = false,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/$libraryId/scan',
      data: <String, dynamic>{'allow_empty_root': allowEmptyRoot},
    );
    return MediaLibraryScanAcceptedDto.fromJson(response);
  }
}
