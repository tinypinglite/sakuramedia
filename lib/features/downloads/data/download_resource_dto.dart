import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart'
    show MovieImageDto;

/// 可复用资源库的 4 类协议分类，对应后端 `protocol`。
enum DownloadResourceProtocol {
  ed2k('ed2k', 'ed2k'),
  magnet('magnet', 'magnet'),
  torrentMagnet('torrent_magnet', 'magnet'),
  http('http', 'http');

  const DownloadResourceProtocol(this.apiValue, this.requiredSourceKind);

  final String apiValue;
  final String requiredSourceKind;

  static DownloadResourceProtocol fromWire(String? value) => switch (value) {
    'ed2k' => DownloadResourceProtocol.ed2k,
    'magnet' => DownloadResourceProtocol.magnet,
    'torrent_magnet' => DownloadResourceProtocol.torrentMagnet,
    'http' => DownloadResourceProtocol.http,
    _ => DownloadResourceProtocol.magnet,
  };
}

/// 资源在系统中的当前拥有状态（口径 B：JAV 按番号，普通视频按关联媒体）。
enum DownloadResourceAvailability {
  missing('missing'),
  available('available'),
  downloading('downloading');

  const DownloadResourceAvailability(this.apiValue);

  final String apiValue;

  static DownloadResourceAvailability fromWire(String? value) =>
      switch (value) {
        'available' => DownloadResourceAvailability.available,
        'downloading' => DownloadResourceAvailability.downloading,
        _ => DownloadResourceAvailability.missing,
      };
}

class DownloadResourceProtocolCountsDto {
  const DownloadResourceProtocolCountsDto({
    this.ed2k = 0,
    this.magnet = 0,
    this.torrentMagnet = 0,
    this.http = 0,
  });

  final int ed2k;
  final int magnet;
  final int torrentMagnet;
  final int http;

  int countFor(DownloadResourceProtocol protocol) => switch (protocol) {
    DownloadResourceProtocol.ed2k => ed2k,
    DownloadResourceProtocol.magnet => magnet,
    DownloadResourceProtocol.torrentMagnet => torrentMagnet,
    DownloadResourceProtocol.http => http,
  };

  int get total => ed2k + magnet + torrentMagnet + http;

  factory DownloadResourceProtocolCountsDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return DownloadResourceProtocolCountsDto(
      ed2k: asInt(json['ed2k']),
      magnet: asInt(json['magnet']),
      torrentMagnet: asInt(json['torrent_magnet']),
      http: asInt(json['http']),
    );
  }
}

class DownloadResourceItemDto {
  const DownloadResourceItemDto({
    required this.recordId,
    required this.resourceKey,
    required this.mediaKind,
    this.movieNumber,
    this.movieTitle,
    this.movieCover,
    this.movieThinCover,
    required this.title,
    this.releaseTitle,
    required this.protocol,
    required this.sourceUri,
    required this.redownloadUri,
    required this.redownloadSourceKind,
    this.infoHash,
    this.indexerNames = const <String>[],
    this.clientIds = const <int>[],
    required this.latestClientId,
    this.latestClientName,
    this.latestLibraryName,
    required this.latestState,
    this.latestErrorCode,
    required this.availability,
    this.availableLibraryNames = const <String>[],
    this.isBlacklisted = false,
    required this.lastSubmittedAt,
  });

  final int recordId;
  final String resourceKey;
  final String mediaKind;
  final String? movieNumber;
  final String? movieTitle;
  final MovieImageDto? movieCover;
  final MovieImageDto? movieThinCover;
  final String title;
  final String? releaseTitle;
  final DownloadResourceProtocol protocol;
  final String sourceUri;
  final String redownloadUri;
  final String redownloadSourceKind;
  final String? infoHash;
  final List<String> indexerNames;
  final List<int> clientIds;
  final int latestClientId;
  final String? latestClientName;
  final String? latestLibraryName;
  final String latestState;
  final String? latestErrorCode;
  final DownloadResourceAvailability availability;
  final List<String> availableLibraryNames;
  final bool isBlacklisted;
  final DateTime? lastSubmittedAt;

  bool get isJav => mediaKind == 'jav' && (movieNumber ?? '').isNotEmpty;

  String get displayTitle {
    final release = releaseTitle?.trim() ?? '';
    if (release.isNotEmpty) return release;
    final raw = title.trim();
    if (raw.isNotEmpty) return raw;
    return movieTitle?.trim() ?? movieNumber ?? resourceKey;
  }

  factory DownloadResourceItemDto.fromJson(Map<String, dynamic> json) {
    return DownloadResourceItemDto(
      recordId: asInt(json['record_id']),
      resourceKey: asStringOrNull(json['resource_key']) ?? '',
      mediaKind: asStringOrNull(json['media_kind']) ?? 'jav',
      movieNumber: asStringOrNull(json['movie_number'], trim: true),
      movieTitle: asStringOrNull(json['movie_title'], trim: true),
      movieCover: asObjectOrNull(json['movie_cover'], MovieImageDto.fromJson),
      movieThinCover: asObjectOrNull(
        json['movie_thin_cover'],
        MovieImageDto.fromJson,
      ),
      title: asStringOrNull(json['title']) ?? '',
      releaseTitle: asStringOrNull(json['release_title'], trim: true),
      protocol: DownloadResourceProtocol.fromWire(
        asStringOrNull(json['protocol']),
      ),
      sourceUri: asStringOrNull(json['source_uri']) ?? '',
      redownloadUri: asStringOrNull(json['redownload_uri']) ?? '',
      redownloadSourceKind:
          asStringOrNull(json['redownload_source_kind']) ?? 'magnet',
      infoHash: asStringOrNull(json['info_hash'], trim: true),
      indexerNames: asStringList(json['indexer_names']),
      clientIds: asIntList(json['client_ids']),
      latestClientId: asInt(json['latest_client_id']),
      latestClientName: asStringOrNull(json['latest_client_name'], trim: true),
      latestLibraryName: asStringOrNull(
        json['latest_library_name'],
        trim: true,
      ),
      latestState: asStringOrNull(json['latest_state']) ?? 'submitted',
      latestErrorCode: asStringOrNull(json['latest_error_code'], trim: true),
      availability: DownloadResourceAvailability.fromWire(
        asStringOrNull(json['availability']),
      ),
      availableLibraryNames: asStringList(json['available_library_names']),
      isBlacklisted: asBool(json['is_blacklisted']),
      lastSubmittedAt: asDateTime(json['last_submitted_at']),
    );
  }
}

class DownloadResourcePageDto {
  const DownloadResourcePageDto({
    required this.page,
    required this.protocolCounts,
    required this.availableIndexers,
    required this.hasDeletedClients,
  });

  final PaginatedResponseDto<DownloadResourceItemDto> page;
  final DownloadResourceProtocolCountsDto protocolCounts;
  final List<String> availableIndexers;
  final bool hasDeletedClients;

  factory DownloadResourcePageDto.fromJson(Map<String, dynamic> json) {
    return DownloadResourcePageDto(
      page: PaginatedResponseDto<DownloadResourceItemDto>.fromJson(
        json,
        DownloadResourceItemDto.fromJson,
      ),
      protocolCounts:
          asObjectOrNull(
            json['protocol_counts'],
            DownloadResourceProtocolCountsDto.fromJson,
          ) ??
          const DownloadResourceProtocolCountsDto(),
      availableIndexers: asStringList(json['available_indexers']),
      hasDeletedClients: asBool(json['has_deleted_clients']),
    );
  }
}

class DownloadResourceBatchRedownloadResultDto {
  const DownloadResourceBatchRedownloadResultDto({
    required this.taskRunId,
    required this.taskKey,
    required this.state,
  });

  final int taskRunId;
  final String taskKey;
  final String state;

  factory DownloadResourceBatchRedownloadResultDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return DownloadResourceBatchRedownloadResultDto(
      taskRunId: asInt(json['task_run_id']),
      taskKey: asStringOrNull(json['task_key']) ?? '',
      state: asStringOrNull(json['state']) ?? '',
    );
  }
}
