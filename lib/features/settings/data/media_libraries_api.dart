import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

/// 媒体库实例。
///
/// Provider 的实现和配置对前端保持不透明；可编辑字段由 Provider 目录
/// (`GET /media-libraries/providers`) 驱动。
class MediaLibraryDto {
  const MediaLibraryDto({
    required this.id,
    required this.name,
    required this.providerKey,
    this.providerConfig = const <String, dynamic>{},
    this.supportsInPlaceImport = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String providerKey;
  final Map<String, dynamic> providerConfig;
  final bool supportsInPlaceImport;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MediaLibraryDto.fromJson(Map<String, dynamic> json) {
    final config = asMap(json['provider_config']);
    final providerKey = json['provider_key'];
    if (providerKey is! String || providerKey.trim().isEmpty) {
      throw const FormatException(
        'media_library.provider_key must be a non-empty string',
      );
    }
    return MediaLibraryDto(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      providerKey: providerKey,
      providerConfig: Map<String, dynamic>.unmodifiable(config),
      supportsInPlaceImport: json['supports_in_place_import'] == true,
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

class CreateMediaLibraryPayload {
  const CreateMediaLibraryPayload({
    required this.name,
    required this.providerKey,
    this.providerConfig = const <String, dynamic>{},
    this.authSessionId,
  });

  final String name;
  final String providerKey;
  final Map<String, dynamic> providerConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'provider_key': providerKey,
      'provider_config': providerConfig,
      if (authSessionId != null) 'auth_session_id': authSessionId,
    };
  }
}

class UpdateMediaLibraryPayload {
  const UpdateMediaLibraryPayload({
    this.name,
    this.providerConfig,
    this.authSessionId,
  });

  final String? name;
  final Map<String, dynamic>? providerConfig;
  final String? authSessionId;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (providerConfig != null) 'provider_config': providerConfig,
      if (authSessionId != null) 'auth_session_id': authSessionId,
    };
  }
}

class MediaLibrariesApi {
  const MediaLibrariesApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<MediaLibraryDto>> getLibraries() async {
    final response = await _apiClient.getList('/media-libraries');
    return response.map(MediaLibraryDto.fromJson).toList(growable: false);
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

  Future<void> deleteLibrary(int libraryId) {
    return _apiClient.deleteNoContent('/media-libraries/$libraryId');
  }
}
