import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// Provider-owned opaque source reference selected from the browse response.
class MediaImportSource {
  const MediaImportSource({required this.sourceRef});

  final Map<String, dynamic> sourceRef;

  Map<String, dynamic> toJson() => <String, dynamic>{'source_ref': sourceRef};
}

/// How the storage provider should handle the source after a successful import.
enum SourceDisposition { keep, deleteAfterCommit, inPlace }

extension SourceDispositionX on SourceDisposition {
  String get wireValue => switch (this) {
    SourceDisposition.keep => 'keep',
    SourceDisposition.deleteAfterCommit => 'delete_after_commit',
    SourceDisposition.inPlace => 'in_place',
  };

  /// 当前语言的处置方式名。
  String labelWith({required AppLocalizations l10n}) => switch (this) {
    SourceDisposition.keep => l10n.mediaImportDispositionKeep,
    SourceDisposition.deleteAfterCommit =>
      l10n.mediaImportDispositionDeleteAfterCommit,
    SourceDisposition.inPlace => l10n.mediaImportDispositionInPlace,
  };

  /// 当前语言的处置方式说明。
  String descriptionWith({required AppLocalizations l10n}) => switch (this) {
    SourceDisposition.keep => l10n.mediaImportDispositionKeepDescription,
    SourceDisposition.deleteAfterCommit =>
      l10n.mediaImportDispositionDeleteAfterCommitDescription,
    SourceDisposition.inPlace => l10n.mediaImportDispositionInPlaceDescription,
  };
}

/// Provider-owned opaque source entry returned by `POST /import-sources/browse`.
enum ImportBrowseEntryType { file, directory }

/// A single provider source. The host never interprets [sourceRef].
class ImportBrowseEntryDto {
  const ImportBrowseEntryDto({
    required this.sourceRef,
    required this.name,
    required this.entryType,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isVideo,
  });

  final Map<String, dynamic> sourceRef;
  final String name;
  final ImportBrowseEntryType entryType;
  final int? sizeBytes;
  final DateTime? modifiedAt;
  final bool isVideo;

  bool get isDirectory => entryType == ImportBrowseEntryType.directory;

  factory ImportBrowseEntryDto.fromJson(Map<String, dynamic> json) {
    final sourceRef = asMapOrNull(json['source_ref']);
    return ImportBrowseEntryDto(
      sourceRef: sourceRef == null
          ? const <String, dynamic>{}
          : Map<String, dynamic>.unmodifiable(sourceRef),
      name: json['name'] as String? ?? '',
      entryType: json['entry_type'] == 'directory'
          ? ImportBrowseEntryType.directory
          : ImportBrowseEntryType.file,
      sizeBytes: json['size_bytes'] == null ? null : asInt(json['size_bytes']),
      modifiedAt: asDateTime(json['modified_at']),
      isVideo: json['is_video'] as bool? ?? false,
    );
  }
}

/// Response returned by `POST /import-sources/browse`.
class ImportBrowseResponseDto {
  const ImportBrowseResponseDto({
    required this.libraryId,
    required this.entries,
    required this.nextCursor,
  });

  final int libraryId;
  final List<ImportBrowseEntryDto> entries;
  final String? nextCursor;

  factory ImportBrowseResponseDto.fromJson(Map<String, dynamic> json) {
    final nextCursor = json['next_cursor'];
    return ImportBrowseResponseDto(
      libraryId: asInt(json['library_id']),
      entries: asObjectList(json['entries'], ImportBrowseEntryDto.fromJson),
      nextCursor: nextCursor is String && nextCursor.isNotEmpty
          ? nextCursor
          : null,
    );
  }
}

/// `POST /imports` 的异步受理结果。
class ImportAcceptedResponseDto {
  const ImportAcceptedResponseDto({
    required this.taskRunId,
    required this.taskKey,
    required this.state,
  });

  final int taskRunId;
  final String taskKey;
  final String state;

  factory ImportAcceptedResponseDto.fromJson(Map<String, dynamic> json) {
    return ImportAcceptedResponseDto(
      taskRunId: asInt(json['task_run_id']),
      taskKey: json['task_key'] as String? ?? '',
      state: json['state'] as String? ?? '',
    );
  }
}

/// 失败文件条目的处理状态，与后端 `failed_files[].state` 对齐。
enum ImportFailedItemState {
  /// 可再次发起人工匹配重试。
  pending,

  /// 已入队重试任务，等待执行结果。
  queued,

  /// 已通过重试导入成功。
  resolved;

  static ImportFailedItemState fromWire(String? value) {
    return switch (value) {
      'queued' => ImportFailedItemState.queued,
      'resolved' => ImportFailedItemState.resolved,
      _ => ImportFailedItemState.pending,
    };
  }
}

/// `GET /imports/{task_run_id}/failed-items` 的失败文件条目。
///
/// 只解析界面需要的字段；`source_ref`、`library_id` 等宿主内部字段由后端保留在
/// 任务 summary 中，不通过该资源接口暴露。
class ImportFailedItemDto {
  const ImportFailedItemDto({
    required this.id,
    required this.relativePath,
    required this.sizeBytes,
    required this.reason,
    required this.kind,
    required this.state,
    required this.lastRetryError,
    required this.canManualSearch,
  });

  final String id;
  final String relativePath;
  final int sizeBytes;
  final String reason;

  /// `file`（失败，可能可重试）或 `skipped`（主动跳过，仅信息展示）。
  final String kind;
  final ImportFailedItemState state;
  final String? lastRetryError;
  final bool canManualSearch;

  bool get isSkipped => kind == 'skipped';

  String get fileName => relativePath.split('/').last;

  factory ImportFailedItemDto.fromJson(Map<String, dynamic> json) {
    return ImportFailedItemDto(
      id: json['id'] as String? ?? '',
      relativePath: json['relative_path'] as String? ?? '',
      sizeBytes: asInt(json['size_bytes']),
      reason: json['reason'] as String? ?? '',
      kind: json['kind'] as String? ?? 'file',
      state: ImportFailedItemState.fromWire(json['state'] as String?),
      lastRetryError: asStringOrNull(json['last_retry_error'], trim: true),
      canManualSearch: json['can_manual_search'] == true,
    );
  }
}

/// 失败条目原因（`failed_files[].reason`）到当前语言短文案的映射。
///
/// 只覆盖导入流程当前会写入的原因；插件错误码等未知取值回退原值。
String describeImportFailureReason(String code, AppLocalizations l10n) {
  return switch (code) {
    'movie_number_not_found' => l10n.mediaImportFailureMovieNumberNotFound,
    'metadata_fetch_failed' => l10n.mediaImportFailureMetadataFetchFailed,
    'image_download_failed' => l10n.mediaImportFailureImageDownloadFailed,
    'metadata_upsert_failed' => l10n.mediaImportFailureMetadataUpsertFailed,
    'media_import_failed' => l10n.mediaImportFailureMediaImportFailed,
    'file_too_small' => l10n.mediaImportFailureFileTooSmall,
    'unsupported_format' => l10n.mediaImportFailureUnsupportedFormat,
    'already_indexed_path' => l10n.mediaImportFailureAlreadyIndexedPath,
    _ => code.isEmpty ? l10n.mediaImportFailureUnknownReason : code,
  };
}

/// 人工匹配用的元数据候选。`cover_url` 是后端已缓存的签名图片地址。
class ImportMetadataCandidateDto {
  const ImportMetadataCandidateDto({
    required this.candidateId,
    required this.sourceName,
    required this.movieNumber,
    required this.title,
    required this.coverUrl,
    required this.releaseDate,
    required this.durationMinutes,
  });

  final String candidateId;
  final String sourceName;
  final String movieNumber;
  final String title;
  final String? coverUrl;
  final String? releaseDate;
  final int durationMinutes;

  factory ImportMetadataCandidateDto.fromJson(Map<String, dynamic> json) {
    return ImportMetadataCandidateDto(
      candidateId: json['candidate_id'] as String? ?? '',
      sourceName: json['source_name'] as String? ?? '',
      movieNumber: json['movie_number'] as String? ?? '',
      title: json['title'] as String? ?? '',
      coverUrl: json['cover_url'] as String?,
      releaseDate: json['release_date'] as String?,
      durationMinutes: asInt(json['duration_minutes']),
    );
  }
}

/// `GET /imports/{task_run_id}/failed-items/{item_id}/metadata-candidates` 的响应。
class ImportMetadataSearchResponseDto {
  const ImportMetadataSearchResponseDto({
    required this.movieNumber,
    required this.candidates,
    required this.sourceErrors,
  });

  final String movieNumber;
  final List<ImportMetadataCandidateDto> candidates;
  final List<MetadataSourceErrorDto> sourceErrors;

  factory ImportMetadataSearchResponseDto.fromJson(Map<String, dynamic> json) {
    return ImportMetadataSearchResponseDto(
      movieNumber: json['movie_number'] as String? ?? '',
      candidates: asObjectList(
        json['candidates'],
        ImportMetadataCandidateDto.fromJson,
      ),
      sourceErrors: MetadataSourceErrorDto.listFromJson(json['source_errors']),
    );
  }
}
