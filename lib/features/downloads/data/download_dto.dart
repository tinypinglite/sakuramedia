import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart'
    show MovieImageDto;

/// 候选资源允许选择的下载器概要。
class DownloadCandidateClientDto {
  const DownloadCandidateClientDto({required this.id, required this.name});

  final int id;
  final String name;

  factory DownloadCandidateClientDto.fromJson(Map<String, dynamic> json) {
    return DownloadCandidateClientDto(
      id: asInt(json['id']),
      name: asStringOrNull(json['name']) ?? '',
    );
  }
}

class DownloadSelectionRejectionDto {
  const DownloadSelectionRejectionDto({
    required this.code,
    required this.message,
    this.groupLabel,
    this.term,
    this.field,
    this.limit,
    this.actual,
  });

  final String code;
  final String message;
  final String? groupLabel;
  final String? term;
  final String? field;
  final int? limit;
  final Object? actual;

  factory DownloadSelectionRejectionDto.fromJson(Map<String, dynamic> json) {
    return DownloadSelectionRejectionDto(
      code: asStringOrNull(json['code']) ?? '',
      message: asStringOrNull(json['message']) ?? '',
      groupLabel: asStringOrNull(json['group_label']),
      term: asStringOrNull(json['term']),
      field: asStringOrNull(json['field']),
      limit: asIntOrNull(json['limit']),
      actual: json['actual'],
    );
  }
}

class DownloadCandidateSelectionEvaluationDto {
  const DownloadCandidateSelectionEvaluationDto({
    required this.eligible,
    this.rejectionReasons = const <DownloadSelectionRejectionDto>[],
    this.matchedRequiredGroupLabels = const <String>[],
    this.matchedPreferredGroupLabel,
    this.preferenceRank,
    this.selectionRank,
    this.withinAttemptLimit = false,
  });

  final bool eligible;
  final List<DownloadSelectionRejectionDto> rejectionReasons;
  final List<String> matchedRequiredGroupLabels;
  final String? matchedPreferredGroupLabel;
  final int? preferenceRank;
  final int? selectionRank;
  final bool withinAttemptLimit;

  factory DownloadCandidateSelectionEvaluationDto.fromJson(
    Map<String, dynamic> json,
  ) {
    return DownloadCandidateSelectionEvaluationDto(
      eligible: asBool(json['eligible']),
      rejectionReasons: asObjectList(
        json['rejection_reasons'],
        DownloadSelectionRejectionDto.fromJson,
      ),
      matchedRequiredGroupLabels: asStringList(
        json['matched_required_group_labels'],
      ),
      matchedPreferredGroupLabel: asStringOrNull(
        json['matched_preferred_group_label'],
      ),
      preferenceRank: asIntOrNull(json['preference_rank']),
      selectionRank: asIntOrNull(json['selection_rank']),
      withinAttemptLimit: asBool(json['within_attempt_limit']),
    );
  }
}

class DownloadCandidateDto {
  const DownloadCandidateDto({
    required this.sourceUri,
    this.sourceKind,
    this.hasCompatibleClient = true,
    required this.indexerName,
    required this.indexerKind,
    required this.resolvedClientId,
    required this.resolvedClientName,
    this.downloadClients = const <DownloadCandidateClientDto>[],
    required this.movieNumber,
    required this.title,
    this.releaseTitle = '',
    this.description = '',
    this.publishedAt,
    required this.sizeBytes,
    required this.seeders,
    this.selectionEvaluation,
  });

  final String sourceUri;
  final DownloadSourceKind? sourceKind;
  final bool hasCompatibleClient;
  final String indexerName;
  final String indexerKind;
  final int resolvedClientId;
  final String resolvedClientName;
  final List<DownloadCandidateClientDto> downloadClients;
  final String movieNumber;
  final String title;
  final String releaseTitle;
  final String description;
  final DateTime? publishedAt;
  final int sizeBytes;
  final int seeders;
  final DownloadCandidateSelectionEvaluationDto? selectionEvaluation;

  /// 后端通常返回候选可选下载器列表；列表为空时仍保留后端解析出的默认下载器。
  List<DownloadCandidateClientDto> get selectableDownloadClients {
    if (downloadClients.isNotEmpty) return downloadClients;
    return <DownloadCandidateClientDto>[
      DownloadCandidateClientDto(
        id: resolvedClientId,
        name: resolvedClientName,
      ),
    ];
  }

  bool get hasDownloadSource => sourceUri.trim().isNotEmpty;

  bool get canSubmit => hasDownloadSource && hasCompatibleClient;

  /// 仅 BT/PT 协议展示做种数；旧后端未下发 `source_kind` 时按 BT 兼容展示。
  bool get showsSeeders => sourceKind?.hasSeeders ?? true;

  String get submitKey =>
      '$indexerName|$indexerKind|$resolvedClientId|${sourceKind?.apiValue ?? ''}|$sourceUri|$title|$sizeBytes';

  factory DownloadCandidateDto.fromJson(Map<String, dynamic> json) {
    final resolvedClientId = asInt(json['resolved_client_id']);
    final resolvedClientName =
        asStringOrNull(json['resolved_client_name']) ?? '';
    final parsedClients = asObjectList(
      json['download_clients'],
      DownloadCandidateClientDto.fromJson,
    );
    return DownloadCandidateDto(
      sourceUri: asStringOrNull(json['source_uri']) ?? '',
      sourceKind: DownloadSourceKind.fromWire(
        asStringOrNull(json['source_kind']),
      ),
      hasCompatibleClient: asBoolOrNull(json['has_compatible_client']) ?? true,
      indexerName: asStringOrNull(json['indexer_name']) ?? '',
      indexerKind: asStringOrNull(json['indexer_kind']) ?? '',
      resolvedClientId: resolvedClientId,
      resolvedClientName: resolvedClientName,
      downloadClients: parsedClients.isNotEmpty
          ? parsedClients
          : <DownloadCandidateClientDto>[
              DownloadCandidateClientDto(
                id: resolvedClientId,
                name: resolvedClientName,
              ),
            ],
      movieNumber: asStringOrNull(json['movie_number']) ?? '',
      title: asStringOrNull(json['title']) ?? '',
      releaseTitle: asStringOrNull(json['release_title']) ?? '',
      description: asStringOrNull(json['description']) ?? '',
      publishedAt: asDateTime(json['published_at']),
      sizeBytes: asInt(json['size_bytes']),
      seeders: asInt(json['seeders']),
      selectionEvaluation: asObjectOrNull(
        json['selection_evaluation'],
        DownloadCandidateSelectionEvaluationDto.fromJson,
      ),
    );
  }

  Map<String, dynamic> toCreatePayloadJson() {
    return <String, dynamic>{
      'source_uri': sourceUri,
      'indexer_name': indexerName,
      'title': title,
      'release_title': releaseTitle,
      'description': description,
      'size_bytes': sizeBytes,
      'seeders': seeders,
    };
  }
}

/// 手动下载的资源类型，对应后端 `media_kind`。
enum ManualDownloadMediaKind {
  jav,
  video;

  String get apiValue => name;
}

class DownloadTaskDto {
  const DownloadTaskDto({
    required this.id,
    required this.clientId,
    required this.movieNumber,
    required this.name,
    required this.remoteId,
    required this.state,
    required this.progress,
    required this.importStatus,
    required this.importStatusLabel,
    required this.createdAt,
    required this.updatedAt,
    this.movieTitle,
    this.movieCover,
    this.movieThinCover,
    this.displayName,
    this.blacklistable = false,
  });

  final int id;
  final int clientId;
  final String? movieNumber;
  final String name;
  final String remoteId;
  final String state;
  final double progress;
  final String importStatus;
  final String importStatusLabel;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? movieTitle;
  final MovieImageDto? movieCover;
  final MovieImageDto? movieThinCover;
  final String? displayName;
  final bool blacklistable;

  factory DownloadTaskDto.fromJson(Map<String, dynamic> json) {
    final importStatus = asStringOrNull(json['import_status']) ?? '';
    return DownloadTaskDto(
      id: asInt(json['id']),
      clientId: asInt(json['client_id']),
      movieNumber: asStringOrNull(json['movie_number']),
      name: asStringOrNull(json['name']) ?? '',
      remoteId: asStringOrNull(json['remote_id']) ?? '',
      state: asStringOrNull(json['state']) ?? '',
      progress: asDoubleOrNull(json['progress']) ?? 0,
      importStatus: importStatus,
      importStatusLabel: asStringOrNull(json['import_status_label']) ?? '',
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
      movieTitle: asStringOrNull(json['movie_title']),
      movieCover: asObjectOrNull(json['movie_cover'], MovieImageDto.fromJson),
      movieThinCover: asObjectOrNull(
        json['movie_thin_cover'],
        MovieImageDto.fromJson,
      ),
      displayName: asStringOrNull(json['display_name']),
      blacklistable:
          json['blacklistable'] as bool? ??
          (importStatus == 'failed' || importStatus == 'skipped'),
    );
  }

  /// 导入已跑完但没成功的任务才可重新导入；pending / running 在途、
  /// completed 已入库，都不需要。
  bool get canRetriggerImport =>
      importStatus == 'failed' || importStatus == 'skipped';
}

/// `POST /download-tasks/imports` 的批量重新导入受理结果。
class DownloadTaskBatchImportResultDto {
  const DownloadTaskBatchImportResultDto({
    required this.acceptedCount,
    required this.skippedTaskIds,
  });

  final int acceptedCount;
  final List<int> skippedTaskIds;

  factory DownloadTaskBatchImportResultDto.fromJson(Map<String, dynamic> json) {
    final rawSkipped = json['skipped_task_ids'];
    return DownloadTaskBatchImportResultDto(
      acceptedCount: asInt(json['accepted_count']),
      skippedTaskIds: rawSkipped is List
          ? rawSkipped.map(asInt).toList()
          : const <int>[],
    );
  }
}

class DownloadRequestResponseDto {
  const DownloadRequestResponseDto({required this.task, required this.created});

  final DownloadTaskDto task;
  final bool created;

  factory DownloadRequestResponseDto.fromJson(Map<String, dynamic> json) {
    return DownloadRequestResponseDto(
      task: DownloadTaskDto.fromJson(asMap(json['task'])),
      created: asBool(json['created']),
    );
  }
}

/// `GET /download-tasks/{task_id}/files` 返回的单个任务文件。
class DownloadTaskFileDto {
  const DownloadTaskFileDto({
    required this.name,
    required this.relativePath,
    required this.sizeBytes,
    required this.isVideo,
  });

  final String name;
  final String relativePath;
  final int sizeBytes;
  final bool isVideo;

  factory DownloadTaskFileDto.fromJson(Map<String, dynamic> json) {
    return DownloadTaskFileDto(
      name: asStringOrNull(json['name']) ?? '',
      relativePath: asStringOrNull(json['relative_path']) ?? '',
      sizeBytes: asInt(json['size_bytes']),
      isVideo: asBool(json['is_video']),
    );
  }
}

/// 下载来源协议（同时用于手动提交、评论识别与候选资源展示）。
enum DownloadSourceKind {
  magnet,
  ed2k,
  http,
  torrent;

  String get apiValue => name;

  bool get hasSeeders =>
      this == DownloadSourceKind.magnet || this == DownloadSourceKind.torrent;

  static DownloadSourceKind? fromWire(String? value) => switch (value) {
    'magnet' => DownloadSourceKind.magnet,
    'ed2k' => DownloadSourceKind.ed2k,
    'http' => DownloadSourceKind.http,
    'torrent' => DownloadSourceKind.torrent,
    _ => null,
  };
}

class DownloadSourceLink {
  const DownloadSourceLink({required this.kind, required this.uri});

  final DownloadSourceKind kind;
  final String uri;
}

/// 从评论或任意文本中提取 magnet 和 eD2k 文件链接；HTTP 不参与自动识别。
List<DownloadSourceLink> extractDownloadLinks(String text) {
  if (text.isEmpty) return const <DownloadSourceLink>[];

  final normalized = _decodeHtmlEntities(text);
  final matches =
      <({int start, String resourceKey, DownloadSourceLink link})>[];

  for (final match in _magnetPattern.allMatches(normalized)) {
    if (_isPartOfLongerWord(normalized, match.start)) continue;
    final candidate = _trimTrailingPunctuation(match.group(0)!);
    final btih = _btihPattern.firstMatch(candidate);
    if (btih == null) continue;

    final infoHash = btih.group(1)!.toUpperCase();
    final hashEnd = btih.end;
    var uriEnd = candidate.length;
    if (hashEnd < candidate.length) {
      final next = candidate[hashEnd];
      if (_isAsciiAlphanumeric(next)) continue;
      if (next != '&' && next != '?') uriEnd = hashEnd;
    }

    final uri = _trimTrailingPunctuation(candidate.substring(0, uriEnd));
    matches.add((
      start: match.start,
      resourceKey: 'bt:$infoHash',
      link: DownloadSourceLink(kind: DownloadSourceKind.magnet, uri: uri),
    ));
  }

  for (final match in _ed2kFilePattern.allMatches(normalized)) {
    if (_isPartOfLongerWord(normalized, match.start)) continue;
    matches.add((
      start: match.start,
      resourceKey: 'ed2k:${match.group(3)!.toUpperCase()}:${match.group(2)!}',
      link: DownloadSourceLink(
        kind: DownloadSourceKind.ed2k,
        uri: match.group(0)!,
      ),
    ));
  }

  matches.sort((left, right) => left.start.compareTo(right.start));
  final links = <DownloadSourceLink>[];
  final seenKeys = <String>{};
  for (final match in matches) {
    if (seenKeys.add(match.resourceKey)) links.add(match.link);
  }
  return links;
}

/// 自动识别并校验一条可提交的下载链接。
DownloadSourceLink? parseDetectedDownloadSourceLink(String value) {
  final text = value.trim();
  if (text.isEmpty) return null;
  final lower = text.toLowerCase();

  if (lower.startsWith('magnet:')) {
    if (_btihPattern.firstMatch(text) == null) return null;
    return DownloadSourceLink(kind: DownloadSourceKind.magnet, uri: text);
  }

  if (lower.startsWith('ed2k:')) {
    final match = _ed2kFilePattern.firstMatch(text);
    if (match == null || match.start != 0 || match.end != text.length) {
      return null;
    }
    return DownloadSourceLink(kind: DownloadSourceKind.ed2k, uri: text);
  }

  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    final parsed = Uri.tryParse(text);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty) {
      return null;
    }
    return DownloadSourceLink(kind: DownloadSourceKind.http, uri: text);
  }

  return null;
}

final RegExp _magnetPattern = RegExp(
  "magnet:\\?[^\\s<>\"'`]+",
  caseSensitive: false,
);

final RegExp _btihPattern = RegExp(
  r'[?&]xt=urn:btih:([0-9a-fA-F]{40}|[A-Za-z2-7]{32})',
  caseSensitive: false,
);

final RegExp _ed2kFilePattern = RegExp(
  r'ed2k://\|file\|([^|\r\n]*)\|(\d+)\|([0-9a-fA-F]{32})'
  r'(?:\|(?:p=[0-9a-fA-F:]+|h=[A-Za-z0-9]+|s=[^|\s]+|sources,[^|\s]+))*\|/',
  caseSensitive: false,
);

bool _isPartOfLongerWord(String text, int start) =>
    start > 0 && _isAsciiAlphanumericCode(text.codeUnitAt(start - 1));

bool _isAsciiAlphanumeric(String char) =>
    char.isNotEmpty && _isAsciiAlphanumericCode(char.codeUnitAt(0));

bool _isAsciiAlphanumericCode(int code) =>
    (code >= 0x30 && code <= 0x39) ||
    (code >= 0x41 && code <= 0x5a) ||
    (code >= 0x61 && code <= 0x7a);

String _decodeHtmlEntities(String text) {
  if (!text.contains('&')) return text;
  return text
      .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
      .replaceAll(RegExp(r'&#0*38;'), '&')
      .replaceAll(RegExp(r'&#x0*26;', caseSensitive: false), '&');
}

const String _trailingPunctuation = '.,;:!?&)]}，。；：！？、）】》」』”’';

String _trimTrailingPunctuation(String value) {
  var end = value.length;
  while (end > 0 && _trailingPunctuation.contains(value[end - 1])) {
    end--;
  }
  return value.substring(0, end);
}
