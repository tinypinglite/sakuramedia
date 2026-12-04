import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// Provider-owned opaque source reference selected from the browse response.
class MediaImportSource {
  const MediaImportSource({required this.sourceRef, this.label});

  final Map<String, dynamic> sourceRef;
  final String? label;

  Map<String, dynamic> toJson() {
    final trimmedLabel = label?.trim();
    return <String, dynamic>{
      'source_ref': sourceRef,
      if (trimmedLabel != null && trimmedLabel.isNotEmpty)
        'source_label': trimmedLabel,
    };
  }
}

/// How the storage provider should handle the source after a successful import.
enum SourceDisposition { keep, deleteAfterCommit, inPlace }

extension SourceDispositionX on SourceDisposition {
  static SourceDisposition fromWire(String? value) => switch (value) {
    'delete_after_commit' => SourceDisposition.deleteAfterCommit,
    'in_place' => SourceDisposition.inPlace,
    _ => SourceDisposition.keep,
  };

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
      sourceRef: sourceRef ?? const <String, dynamic>{},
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

/// `GET /imports` 返回的手动资源导入任务记录。
class ImportTaskRunDto {
  const ImportTaskRunDto({
    required this.id,
    required this.taskName,
    required this.mediaKind,
    required this.libraryId,
    required this.libraryName,
    required this.sourceLabel,
    required this.sourceDisposition,
    required this.state,
    required this.progressCurrent,
    required this.progressTotal,
    required this.progressText,
    required this.resultText,
    required this.importedCount,
    required this.skippedCount,
    required this.failedCount,
    required this.unresolvedFailedFileCount,
    required this.skippedFileCount,
    required this.hasWarning,
    required this.errorMessage,
    required this.startedAt,
    required this.finishedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String taskName;
  final String mediaKind;
  final int? libraryId;
  final String? libraryName;
  final String? sourceLabel;
  final SourceDisposition sourceDisposition;
  final String state;
  final int? progressCurrent;
  final int? progressTotal;
  final String? progressText;
  final String? resultText;
  final int importedCount;
  final int skippedCount;
  final int failedCount;
  final int unresolvedFailedFileCount;
  final int skippedFileCount;
  final bool hasWarning;
  final String? errorMessage;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isActive => state == 'pending' || state == 'running';

  bool get isJav => mediaKind == 'jav';

  bool get hasDeterminateProgress =>
      progressCurrent != null && progressTotal != null && progressTotal! > 0;

  double? get progressValue => hasDeterminateProgress
      ? (progressCurrent! / progressTotal!).clamp(0.0, 1.0)
      : null;

  bool get canViewFailedOrSkippedFiles =>
      !isActive && (unresolvedFailedFileCount > 0 || skippedFileCount > 0);

  DateTime? get primaryTimestamp => finishedAt ?? startedAt ?? createdAt;

  String resultSummaryLabel(AppLocalizations l10n) {
    final parts = <String>[
      if (importedCount > 0) l10n.mediaImportSummaryImported(importedCount),
      if (skippedCount > 0) l10n.mediaImportSummarySkipped(skippedCount),
      if (failedCount > 0) l10n.mediaImportSummaryFailed(failedCount),
    ];
    return parts.isEmpty ? l10n.mediaImportSummaryEmpty : parts.join(' · ');
  }

  factory ImportTaskRunDto.fromJson(Map<String, dynamic> json) {
    return ImportTaskRunDto(
      id: asInt(json['id']),
      taskName: json['task_name'] as String? ?? '',
      mediaKind: json['media_kind'] as String? ?? 'jav',
      libraryId: asIntOrNull(json['library_id']),
      libraryName: asStringOrNull(json['library_name'], trim: true),
      sourceLabel: asStringOrNull(json['source_label'], trim: true),
      sourceDisposition: SourceDispositionX.fromWire(
        json['source_disposition'] as String?,
      ),
      state: json['state'] as String? ?? '',
      progressCurrent: asIntOrNull(json['progress_current']),
      progressTotal: asIntOrNull(json['progress_total']),
      progressText: asStringOrNull(json['progress_text'], trim: true),
      resultText: asStringOrNull(json['result_text'], trim: true),
      importedCount: asInt(json['imported_count']),
      skippedCount: asInt(json['skipped_count']),
      failedCount: asInt(json['failed_count']),
      unresolvedFailedFileCount: asInt(json['unresolved_failed_file_count']),
      skippedFileCount: asInt(json['skipped_file_count']),
      hasWarning: asBool(json['has_warning']),
      errorMessage: asStringOrNull(json['error_message'], trim: true),
      startedAt: asDateTime(json['started_at']),
      finishedAt: asDateTime(json['finished_at']),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }

  /// 值相等：3 秒轮询刷新快照时用于跳过无变化重建。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ImportTaskRunDto &&
        other.id == id &&
        other.taskName == taskName &&
        other.mediaKind == mediaKind &&
        other.libraryId == libraryId &&
        other.libraryName == libraryName &&
        other.sourceLabel == sourceLabel &&
        other.sourceDisposition == sourceDisposition &&
        other.state == state &&
        other.progressCurrent == progressCurrent &&
        other.progressTotal == progressTotal &&
        other.progressText == progressText &&
        other.resultText == resultText &&
        other.importedCount == importedCount &&
        other.skippedCount == skippedCount &&
        other.failedCount == failedCount &&
        other.unresolvedFailedFileCount == unresolvedFailedFileCount &&
        other.skippedFileCount == skippedFileCount &&
        other.hasWarning == hasWarning &&
        other.errorMessage == errorMessage &&
        other.startedAt == startedAt &&
        other.finishedAt == finishedAt &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    taskName,
    mediaKind,
    libraryId,
    libraryName,
    sourceLabel,
    sourceDisposition,
    state,
    progressCurrent,
    progressTotal,
    progressText,
    resultText,
    importedCount,
    skippedCount,
    failedCount,
    unresolvedFailedFileCount,
    skippedFileCount,
    hasWarning,
    errorMessage,
    startedAt,
    finishedAt,
    createdAt,
    updatedAt,
  ]);
}
